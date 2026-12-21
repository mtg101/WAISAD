extends RefCounted
## Checks a parsed JSON value against a JSON schema: the subset the spec schema uses (anyOf, type, enum,
## properties, required, additionalProperties: false, items, minItems, maxItems, minLength,
## minimum, maximum). Ollama's `format` should already keep replies to the schema; this catches
## the times it doesn't, and checks the fake backend's fixtures the same way.


## Every problem, as "path: what's wrong"; [] if the value fits.
static func problems(value: Variant, schema: Dictionary, path: String = "$") -> Array:
	if schema.has("anyOf"):
		return _any_of_problems(value, schema["anyOf"], path)
	var out := []
	if schema.has("type") and not _is_type(value, schema["type"]):
		out.append("%s: expected %s, got %s" % [path, schema["type"], _type_name(value)])
		return out
	if schema.has("enum") and not _in_enum(value, schema["enum"]):
		out.append("%s: '%s' isn't one of %s" % [path, value, schema["enum"]])
	if value is String:
		if schema.has("minLength") and (value as String).length() < int(schema["minLength"]):
			out.append("%s: shorter than %d" % [path, int(schema["minLength"])])
	elif value is int or value is float:
		if schema.has("minimum") and value < schema["minimum"]:
			out.append("%s: %s is below %s" % [path, _number(value), _number(schema["minimum"])])
		if schema.has("maximum") and value > schema["maximum"]:
			out.append("%s: %s is above %s" % [path, _number(value), _number(schema["maximum"])])
	elif value is Array:
		if schema.has("minItems") and (value as Array).size() < int(schema["minItems"]):
			out.append("%s: fewer than %d items" % [path, int(schema["minItems"])])
		if schema.has("maxItems") and (value as Array).size() > int(schema["maxItems"]):
			out.append("%s: more than %d items" % [path, int(schema["maxItems"])])
		if schema.has("items"):
			for i in (value as Array).size():
				out.append_array(problems(value[i], schema["items"], "%s[%d]" % [path, i]))
	elif value is Dictionary:
		var properties: Dictionary = schema.get("properties", {})
		for key in schema.get("required", []):
			if not (value as Dictionary).has(key):
				out.append("%s: missing '%s'" % [path, key])
		for key in (value as Dictionary).keys():
			if properties.has(key):
				out.append_array(problems(value[key], properties[key], "%s.%s" % [path, key]))
			elif schema.get("additionalProperties", true) == false:
				out.append("%s: unexpected '%s'" % [path, key])
	return out


## Fits if any of the schemas fits; if none, the problems with the closest one (fewest problems).
static func _any_of_problems(value: Variant, schemas: Array, path: String) -> Array:
	var best: Array = []
	for i in schemas.size():
		var found := problems(value, schemas[i], path)
		if found.is_empty():
			return []
		if i == 0 or found.size() < best.size():
			best = found
	return best


static func _is_type(value: Variant, wanted: Variant) -> bool:
	if wanted is Array:
		return (wanted as Array).any(func(w): return _is_type(value, w))
	var right := false
	match str(wanted):
		"object":
			right = value is Dictionary
		"array":
			right = value is Array
		"string":
			right = value is String
		"boolean":
			right = value is bool
		"null":
			right = value == null
		"number":
			right = value is int or value is float
		"integer":
			# (JSON.parse_string gives every number as a float)
			right = value is int or (value is float and is_finite(value) and value == floorf(value))
	return right


## A number as people write it: 9, not 9.0.
static func _number(value: Variant) -> String:
	if value is float and is_finite(value) and value == floorf(value):
		return str(int(value))
	return str(value)


static func _in_enum(value: Variant, values: Array) -> bool:
	for each in values:
		if typeof(each) == typeof(value) and each == value:
			return true
	return false


static func _type_name(value: Variant) -> String:
	if value == null:
		return "null"
	if value is Dictionary:
		return "object"
	if value is Array:
		return "array"
	if value is String:
		return "string"
	if value is bool:
		return "boolean"
	return "number"
