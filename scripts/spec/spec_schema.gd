extends RefCounted
## The spec's JSON schema, built from the catalogue so every asset ID is an enum of real ones.
## It's sent to Ollama as the reply's `format`, which constrains the model to it, and the same
## schema is checked again on our side (SchemaCheck) whatever the backend.
##
## Two shapes (anyOf), one per kind: an arrival has a place and a twist, a journey its route. At a
## place (M10), a third: a visit to one of its things, or to a new one ("to").
##
## The model writes the properties in the order they're given here, so the order is the order it
## thinks in: what kind of narration this is, then the time and weather, then the player's details
## (narration_echo) before anything's built, then the place's type before its features, and the
## twist and substitutions last. (Send it with JSON.stringify's sort_keys off: Godot sorts keys by
## default, which put "features" before "type" in M0.)

const Catalogue = preload("res://scripts/spec/catalogue.gd")

const TIME_OF_DAY := ["day", "dusk", "night"]
const WEATHER := ["clear", "cloudy", "rain", "storm", "fog"]
const TRAVEL_MODE := ["road", "river", "rail", "sea"]
const SEGMENT_FEATURE := ["straight", "bend", "fork", "turn", "hill_crest", "uphill", "downhill", "valley", "crossroads", "bridge", "tunnel",
	"fog_bank", "open_water"]
## Which way a bend, fork or turn goes: "either" when the narration doesn't say.
const SIDE := ["left", "right", "either"]
const SCENERY := ["woods", "meadow", "fields", "river_bank", "hills", "moor", "village_edge", "open_water"]
const RELATION := ["faces", "beside", "near", "behind", "across", "along", "on"]
## Things every place has, which a relation can point at as well as the spec's own features.
const LANDMARKS := ["road", "river", "path", "square", "water"]


## here: the traveller's at a place, so a visit is offered too.
static func build(catalogue: Dictionary, here := false) -> Dictionary:
	var assets := Catalogue.ids(catalogue)
	var place_types: Array = catalogue.get("place_types", [])
	var substitutions := {
		"type": "array",
		"items": {
			"type": "object",
			"properties": {
				"asked": {"type": "string", "minLength": 1},
				"used": {"type": "string", "enum": assets},
			},
			"required": ["asked", "used"],
			"additionalProperties": false,
		},
	}
	var echo := {"type": "array", "items": {"type": "string", "minLength": 1}, "minItems": 1}
	var ends := {"type": "string", "minLength": 1}
	var meant := {"type": "string", "minLength": 1}
	var arrive := {
		"meant": meant,
		"ends": ends,
		"kind": {"type": "string", "enum": ["arrive"]},
		"time_of_day": _change(TIME_OF_DAY),
		"weather": _change(WEATHER),
		"narration_echo": echo,
		"place": _place(assets, place_types),
		"twist": {"type": "string", "minLength": 1},
		"substitutions": substitutions,
	}
	var travel := {
		"meant": meant,
		"ends": ends,
		"kind": {"type": "string", "enum": ["travel"]},
		"time_of_day": _change(TIME_OF_DAY),
		"weather": _change(WEATHER),
		"narration_echo": echo,
		"travel": _travel(assets),
		"substitutions": substitutions,
	}
	if not here:
		return {"anyOf": [_object(arrive), _object(travel)]}
	var visit := {
		"meant": meant,
		"ends": ends,
		"kind": {"type": "string", "enum": ["visit"]},
		"time_of_day": _change(TIME_OF_DAY),
		"weather": _change(WEATHER),
		"narration_echo": echo,
		"to": _to(assets),
		"substitutions": substitutions,
	}
	return {"anyOf": [_object(arrive), _object(travel), _object(visit)]}


## Where a visit goes: one of the place's things (its id; new false), or a new one (new true: a
## short id, its asset, and how it relates to what's there).
static func _to(assets: Array) -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"id": {"type": "string", "minLength": 1},
			"new": {"type": "boolean"},
			"asset": {"type": "string", "enum": assets},
			"relations": _relations(),
		},
		"required": ["id", "new", "asset", "relations"],
		"additionalProperties": false,
	}


static func _relations() -> Dictionary:
	return {
		"type": "array",
		"items": {
			"type": "object",
			"properties": {
				"rel": {"type": "string", "enum": RELATION},
				"target": {"type": "string", "minLength": 1},
			},
			"required": ["rel", "target"],
			"additionalProperties": false,
		},
	}


## The branch of a built schema for one kind ("arrive" or "travel"), or {}.
static func branch(schema: Dictionary, kind: String) -> Dictionary:
	for each in schema.get("anyOf", []):
		if each["properties"]["kind"]["enum"] == [kind]:
			return each
	return {}


## An object schema needing every one of its properties, and no others.
static func _object(properties: Dictionary) -> Dictionary:
	return {"type": "object", "properties": properties, "required": properties.keys(), "additionalProperties": false}


static func _travel(assets: Array) -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"mode": {"type": "string", "enum": TRAVEL_MODE},
			"segments": {
				"type": "array",
				"minItems": 1,
				"items": {
					"type": "object",
					"properties": {
						"feature": {"type": "string", "enum": SEGMENT_FEATURE},
						"side": {"type": "string", "enum": SIDE},
						"scenery": {"type": "array", "items": {"type": "string", "enum": SCENERY}},
						"passing": {"type": "array", "items": {"type": "string", "enum": assets}},
					},
					"required": ["feature", "side", "scenery", "passing"],
					"additionalProperties": false,
				},
			},
		},
		"required": ["mode", "segments"],
		"additionalProperties": false,
	}


static func _place(assets: Array, place_types: Array) -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"type": {"type": "string", "enum": place_types},
			"features": {
				"type": "array",
				"minItems": 1,
				"items": {
					"type": "object",
					"properties": {
						"id": {"type": "string", "minLength": 1},
						"asset": {"type": "string", "enum": assets},
						"implied": {"type": "boolean"},
						"relations": _relations(),
					},
					"required": ["id", "asset", "implied", "relations"],
					"additionalProperties": false,
				},
			},
			"props": {
				"type": "array",
				"items": {
					"type": "object",
					"properties": {
						"asset": {"type": "string", "enum": assets},
						"count": {"type": "integer", "minimum": 1, "maximum": 12},
						"near": {"type": "string", "minLength": 1},
					},
					"required": ["asset", "count", "near"],
					"additionalProperties": false,
				},
			},
			"people_hints": {
				"type": "array",
				"items": {
					"type": "object",
					"properties": {
						"role": {"type": "string", "minLength": 1},
						"count": {"type": "integer", "minimum": 1, "maximum": 12},
						"traits": {"type": "array", "items": {"type": "string"}},
					},
					"required": ["role", "count", "traits"],
					"additionalProperties": false,
				},
			},
		},
		"required": ["type", "features", "props", "people_hints"],
		"additionalProperties": false,
	}


static func _change(values: Array) -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"from": {"type": "string", "enum": values},
			"to": {"type": "string", "enum": values},
		},
		"required": ["from", "to"],
		"additionalProperties": false,
	}
