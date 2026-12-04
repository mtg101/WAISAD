extends RefCounted
## The spec's JSON schema, built from the catalogue so every asset ID is an enum of real ones.
## It's sent to Ollama as the reply's `format`, which constrains the model to it, and the same
## schema is checked again on our side (SchemaCheck) whatever the backend.
##
## Two shapes (anyOf), one per kind: an arrival has a place and a twist, a journey its route.
## Ollama writes keys in alphabetical order, so "kind" comes first and the rest must fit it
## (found in M0: with one shape for both, the inn narration came back as a journey with no place).

const Catalogue = preload("res://scripts/spec/catalogue.gd")

const TIME_OF_DAY := ["day", "dusk", "night"]
const WEATHER := ["clear", "rain", "fog"]
const TRAVEL_MODE := ["road", "river", "rail", "sea"]
const SEGMENT_FEATURE := ["straight", "bend", "hill_crest", "crossroads", "bridge", "tunnel", "fog_bank", "open_water"]
const SCENERY := ["woods", "meadow", "fields", "river_bank", "hills", "moor", "village_edge", "open_water"]
const RELATION := ["faces", "beside", "near", "behind", "across", "along", "on"]
## Things every place has, which a relation can point at as well as the spec's own features.
const LANDMARKS := ["road", "river", "path", "square", "water"]


static func build(catalogue: Dictionary) -> Dictionary:
	var assets := Catalogue.ids(catalogue)
	var place_types: Array = catalogue.get("place_types", [])
	var shared := {
		"time_of_day": _change(TIME_OF_DAY),
		"weather": _change(WEATHER),
		"substitutions": {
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
		},
		"narration_echo": {"type": "array", "items": {"type": "string", "minLength": 1}, "minItems": 1},
	}
	var arrive := {"kind": {"type": "string", "enum": ["arrive"]}}
	arrive.merge(shared)
	arrive["place"] = _place(assets, place_types)
	arrive["twist"] = {"type": "string", "minLength": 1}
	var travel := {"kind": {"type": "string", "enum": ["travel"]}}
	travel.merge(shared)
	travel["travel"] = _travel(assets)
	return {"anyOf": [_object(arrive), _object(travel)]}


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
						"scenery": {"type": "array", "items": {"type": "string", "enum": SCENERY}},
						"passing": {"type": "array", "items": {"type": "string", "enum": assets}},
					},
					"required": ["feature", "scenery"],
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
						"relations": {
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
						},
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
