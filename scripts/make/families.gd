extends RefCounted
# gdlint: disable=max-line-length
## Families of things the storyteller can make anything from (M11, "make anything"): a creature, a
## vessel, a building, a tree, a tower, an arch, a vehicle, a landform. Each is a few numbers and
## colours the model chooses (PARAMS: name, default, what it means), which code turns into parts
## that look right together (PartBuilder builds them). Nothing here is one thing: an alligator, a
## horse and a dragon are all creatures; a rowing boat and an airship are both vessels. The model
## adds its own parts on top, attached to the family's named parts (the hull, the head, the roof).
##
##   var parts := Families.parts("creature", {"body_length": 2.0, "legs": 4, ...})   # coordinate parts

const PARAMS := {
	"creature": {
		"body_length": [1.5, "metres, the body alone"], "body_height": [0.6, "metres, how thick the body is"], "body_width": [0.6, "metres"],
		"legs": [4, "0, 2, 4, 6 or 8"], "leg_length": [0.6, "metres"], "upright": [false, "true: stands on two legs, body upright, with arms (a person, a giant, a bear rearing)"],
		"neck_length": [0.0, "metres (0: none)"], "head_size": [0.4, "metres"], "snout_length": [0.0, "metres (0: none; long for a crocodile or a horse)"],
		"tail_length": [0.5, "metres (0: none)"], "wing_span": [0.0, "metres across both wings (0: none)"], "horns": [0, "0, 1 or 2"], "ears": [false, "true: two ears"],
		"heads": [1, "how many heads, side by side (a three-headed dog 3, a hydra more)"],
		"colour": ["#7a6a50", "#rrggbb"], "underside_colour": ["#a89878", "#rrggbb"], "material": ["fur", "fur, scales, leather, bone, stone..."]},
	"vessel": {
		"length": [8.0, "metres"], "beam": [2.5, "metres wide"], "hull_height": [1.5, "metres"], "masts": [0, "how many"], "mast_height": [8.0, "metres"],
		"sails": ["square", "square, triangle or none"], "sail_colour": ["#e8e0c8", "#rrggbb"], "cabin": [false, "true: a cabin on deck"], "oars": [0, "how many in all"],
		"envelope": [false, "true: a gas envelope above it, as an airship has (the hull hangs below)"], "envelope_length": [0.0, "metres (0: a little longer than the hull)"],
		"envelope_colour": ["#c8c0a8", "#rrggbb"], "colour": ["#6b4a2e", "#rrggbb, the hull"], "material": ["wood", "wood, iron, brass..."]},
	"building": {
		"footprint": ["rect", "rect or round"], "width": [8.0, "metres, front to back"], "depth": [6.0, "metres, side to side"], "storeys": [1, "how many"],
		"storey_height": [3.0, "metres"], "roof": ["gable", "gable, hip, flat, cone, dome or none"], "roof_height": [3.0, "metres"],
		"wall_colour": ["#c8b898", "#rrggbb"], "wall_material": ["stone", "stone, brick, wood, plaster (paint)..."], "roof_colour": ["#7a4a32", "#rrggbb"],
		"roof_material": ["tile", "tile, thatch, stone, iron, canvas..."], "windows": [2, "per storey on each long side"], "door": [true, "a door at the front"], "chimneys": [1, "how many"],
		"stilts": [0.0, "metres it stands raised on posts above the ground or water (0: on the ground)"]},
	"tree": {
		"height": [10.0, "metres"], "trunk_width": [0.6, "metres"], "crown": ["round", "round, cone, columnar, droop, flat, palm or bare"],
		"crown_width": [6.0, "metres"], "leaf_colour": ["#4a6a30", "#rrggbb"], "trunk_colour": ["#5a4030", "#rrggbb"], "roots": [false, "true: roots or knees showing round its foot"]},
	"tower": {
		"height": [15.0, "metres"], "width": [5.0, "metres"], "shape": ["round", "round or square"], "top": ["cone", "cone, flat, battlements, dome or spire"],
		"top_colour": ["#6a4a3a", "#rrggbb"], "colour": ["#9a948a", "#rrggbb"], "material": ["stone", "stone, brick, wood, brass..."], "windows": [3, "how many, up its front"], "ruined": [false, "true: broken off and jagged at the top"],
		"sails": [0, "how many sails turning on its front near the top (a windmill 4; 0: none)"], "sail_length": [0.0, "metres from the hub to a sail's tip (0: about a third of its height)"],
		"sail_colour": ["#e8e0c8", "#rrggbb"]},
	"arch": {
		"span": [6.0, "metres between its feet"], "height": [6.0, "metres"], "thickness": [0.8, "metres"], "curve": ["round", "round, pointed, or lintel (two posts and a beam)"],
		"colour": ["#a8a090", "#rrggbb"], "material": ["stone", "stone, bone, wood, iron..."]},
	"vehicle": {
		"length": [3.0, "metres"], "width": [1.6, "metres"], "body": ["cart", "cart, wagon, coach or sled"], "wheels": [2, "0, 2, 4 or 6"], "wheel_size": [1.0, "metres across"],
		"cover": ["none", "none, hoops (a canvas cover on hoops), or roof"], "colour": ["#7a5a3a", "#rrggbb"], "cover_colour": ["#e0d8c0", "#rrggbb"], "material": ["wood", "wood, iron, paint..."]},
	"fortress": {
		"width": [30.0, "metres, front to back"], "depth": [24.0, "metres, side to side"], "wall_height": [8.0, "metres, the curtain wall"],
		"towers": [4, "how many towers on the wall (0 to 8: the corners first)"], "tower_height": [12.0, "metres"], "round_towers": [true, "true: round, false: square"],
		"tower_tops": ["battlements", "battlements or cone"], "keep": [true, "true: a tall keep inside the walls"], "keep_height": [18.0, "metres"],
		"gate": [true, "true: a gateway in the front wall"], "battlements": [true, "true: notched tops on the walls"], "ruined": [false, "true: broken down and roofless"],
		"colour": ["#8a867c", "#rrggbb"], "roof_colour": ["#4a4a5a", "#rrggbb, cone tops"], "material": ["stone", "stone, wood (a stockade), brick..."]},
	"landform": {
		"shape": ["boulder", "boulder, crag, hill, mound or pile"], "height": [2.0, "metres"], "width": [3.0, "metres"], "colour": ["#8a8478", "#rrggbb"], "material": ["stone", "stone, mud, snow, ice..."]},
}


## The family's parts, in PartBuilder's coordinate form, from the model's numbers (missing ones
## take their defaults). The first is the main body; the names are the ones other parts go "on".
static func parts(family: String, given: Dictionary) -> Array:
	if not PARAMS.has(family):
		return []
	var p := {}
	for key in PARAMS[family]:
		p[key] = given.get(key, PARAMS[family][key][0])
	var made: Array
	match family:
		"creature":
			made = _creature(p)
		"vessel":
			made = _vessel(p)
		"building":
			made = _building(p)
		"tree":
			made = _tree(p)
		"tower":
			made = _tower(p)
		"arch":
			made = _arch(p)
		"vehicle":
			made = _vehicle(p)
		"fortress":
			made = _fortress(p)
		_:
			made = _landform(p)
	return made


## The PARAMS of a family as lines for the prompt.
static func described(family: String) -> String:
	var out := []
	for key in PARAMS.get(family, {}):
		out.append("- %s: %s (e.g. %s)" % [key, PARAMS[family][key][1], JSON.stringify(PARAMS[family][key][0])])
	return "\n".join(PackedStringArray(out))


static func _part(name: String, shape: String, material: String, colour: String, centre: Vector3, size: Vector3, turn := Vector3.ZERO, mirrored := false) -> Dictionary:
	return {"name": name, "shape": shape, "material": material, "colour": colour, "centre": [centre.x, centre.y, centre.z],
		"size": [absf(size.x), absf(size.y), absf(size.z)], "turn": [turn.x, turn.y, turn.z], "copies": 1, "step": [0, 0, 0], "mirrored": mirrored}


static func _f(p: Dictionary, key: String, least := 0.0) -> float:
	return maxf(float(p[key]), least)


static func _creature(p: Dictionary) -> Array:
	var mat := str(p["material"])
	var skin := str(p["colour"])
	var legs := clampi(int(p["legs"]), 0, 8)
	var leg := _f(p, "leg_length")
	var bl := _f(p, "body_length", 0.1)
	var bh := _f(p, "body_height", 0.05)
	var bw := _f(p, "body_width", 0.05)
	var head := _f(p, "head_size", 0.05)
	var out := []
	var leg_w := clampf(minf(bh, bw) * 0.28, 0.03, 2.0)
	if bool(p["upright"]):
		var hips := leg
		out.append(_part("body", "capsule", mat, skin, Vector3(0, hips + bl / 2.0, 0), Vector3(bh, bl, bw)))
		out.append(_part("legs", "cylinder", mat, skin, Vector3(0, hips / 2.0, bw * 0.25), Vector3(leg_w, hips, leg_w), Vector3.ZERO, true))
		out.append(_part("arms", "cylinder", mat, skin, Vector3(0, hips + bl * 0.6, bw / 2.0 + leg_w * 0.6), Vector3(leg_w * 0.8, bl * 0.75, leg_w * 0.8), Vector3(10, 0, 0), true))
		var top := []
		top.append(_part("head", "sphere", mat, skin, Vector3(0, hips + bl + head * 0.45, 0), Vector3.ONE * head))
		top.append(_part("eyes", "sphere", "glass", "#202020", Vector3(head * 0.42, hips + bl + head * 0.55, head * 0.18), Vector3.ONE * head * 0.14, Vector3.ZERO, true))
		_head_things(top, p, Vector3(0, hips + bl + head * 0.45, 0), head, mat, skin)
		return out + _heads(top, p, head)
	var body_y := leg + bh / 2.0 * 0.8
	out.append(_part("body", "capsule", mat, skin, Vector3(0, body_y, 0), Vector3(bh, bl, bw), Vector3(0, 0, 90)))
	out.append(_part("belly", "capsule", mat, str(p["underside_colour"]), Vector3(0, body_y - bh * 0.12, 0), Vector3(bh * 0.85, bl * 0.9, bw * 1.02), Vector3(0, 0, 90)))
	if legs > 0:
		var pairs := maxi(1, int(legs / 2.0))
		for i in pairs:
			var x := 0.0 if pairs == 1 else lerpf(bl * 0.32, -bl * 0.32, i / float(pairs - 1))
			out.append(_part("legs", "cylinder", mat, skin, Vector3(x, (leg + bh * 0.3) / 2.0, bw * 0.32), Vector3(leg_w, leg + bh * 0.3, leg_w), Vector3.ZERO, true))
	var neck := _f(p, "neck_length")
	var head_at := Vector3(bl / 2.0 + head * 0.35, body_y + bh * 0.1, 0)
	var front := []
	if neck > 0.0:
		var nw := clampf(bh * 0.45, 0.04, 3.0)
		var lean := Vector3(0.6, 0.8, 0) * neck
		front.append(_part("neck", "cylinder", mat, skin, Vector3(bl * 0.42, body_y + bh * 0.2, 0) + lean / 2.0, Vector3(nw, neck * 1.1, nw), Vector3(0, 0, -37)))
		head_at = Vector3(bl * 0.42, body_y + bh * 0.2, 0) + lean + Vector3(head * 0.2, 0, 0)
	front.append(_part("head", "sphere", mat, skin, head_at, Vector3(head * 1.1, head * 0.85, head * 0.9)))
	front.append(_part("eyes", "sphere", "glass", "#202020", head_at + Vector3(head * 0.38, head * 0.2, head * 0.3), Vector3.ONE * head * 0.18, Vector3.ZERO, true))
	var snout := _f(p, "snout_length")
	if snout > 0.0:
		front.append(_part("snout", "box", mat, skin, head_at + Vector3(head * 0.4 + snout / 2.0, -head * 0.15, 0), Vector3(snout, head * 0.4, head * 0.55)))
	_head_things(front, p, head_at, head, mat, skin)
	out += _heads(front, p, head)
	var tail := _f(p, "tail_length")
	if tail > 0.0:
		var tw := clampf(minf(bh, bw) * 0.7, 0.03, 4.0)
		out.append(_part("tail", "cone", mat, skin, Vector3(-bl / 2.0 - tail / 2.0 + bh * 0.2, body_y - bh * 0.05, 0), Vector3(tw, tail, tw * 0.8), Vector3(0, 0, 90)))
	var span := _f(p, "wing_span")
	if span > 0.0:
		var wing := span / 2.0
		out.append(_part("wings", "wedge", mat, skin, Vector3(0, body_y + bh * 0.45, bw / 2.0 + wing / 2.0), Vector3(bl * 0.7, bh * 0.12, wing), Vector3(-12, 0, 0), true))
	return out


## The head's parts (and its neck) as many times as it has heads, side by side across the body;
## with more than one, each mirrored part (eyes, ears, horns) is a left and a right of its own.
static func _heads(of_head: Array, p: Dictionary, head: float) -> Array:
	var count := clampi(int(p["heads"]), 1, 9)
	if count == 1:
		return of_head
	var out := []
	for k in count:
		var dz := (k - (count - 1) / 2.0) * head * 1.15
		for part in of_head:
			var z := float(part["centre"][2])
			var sides := [1.0, -1.0] if bool(part["mirrored"]) and absf(z) > 0.05 else [1.0]
			for side in sides:
				var copy: Dictionary = part.duplicate(true)
				copy["centre"][2] = z * side + dz
				copy["turn"] = [float(part["turn"][0]) * side, float(part["turn"][1]) * side, float(part["turn"][2])]
				copy["mirrored"] = false
				out.append(copy)
	return out


static func _head_things(out: Array, p: Dictionary, at: Vector3, head: float, mat: String, skin: String) -> void:
	var horns := clampi(int(p["horns"]), 0, 2)
	if horns == 1:
		out.append(_part("horns", "cone", "bone", "#e8e0c8", at + Vector3(head * 0.3, head * 0.5, 0), Vector3(head * 0.18, head * 0.6, head * 0.18), Vector3(0, 0, -30)))
	elif horns == 2:
		out.append(_part("horns", "cone", "bone", "#e8e0c8", at + Vector3(-head * 0.05, head * 0.5, head * 0.25), Vector3(head * 0.16, head * 0.6, head * 0.16), Vector3(25, 0, 20), true))
	if bool(p["ears"]):
		out.append(_part("ears", "cone", mat, skin, at + Vector3(-head * 0.1, head * 0.45, head * 0.3), Vector3(head * 0.25, head * 0.35, head * 0.12), Vector3(20, 0, 0), true))


static func _vessel(p: Dictionary) -> Array:
	var length := _f(p, "length", 0.5)
	var beam := _f(p, "beam", 0.3)
	var high := _f(p, "hull_height", 0.2)
	var mat := str(p["material"])
	var wood := str(p["colour"])
	var out := []
	var lift := 0.0
	if bool(p["envelope"]):
		var long := _f(p, "envelope_length") if _f(p, "envelope_length") > 0.0 else length * 1.6
		var girth := long * 0.32
		lift = 0.0
		var env_y := high + girth * 0.35 + girth / 2.0
		out.append(_part("hull", "box", mat, wood, Vector3(0, high / 2.0, 0), Vector3(length * 0.85, high, beam)))
		out.append(_part("bow", "prism", mat, wood, Vector3(length * 0.425 + length * 0.075, high / 2.0, 0), Vector3(high, length * 0.15, beam), Vector3(0, 0, -90)))
		out.append(_part("envelope", "capsule", "canvas", str(p["envelope_colour"]), Vector3(0, env_y, 0), Vector3(girth, long, girth), Vector3(0, 0, 90)))
		out.append(_part("ropes", "cylinder", "cloth", "#4a3a2a", Vector3(length * 0.3, high + girth * 0.2, beam * 0.4), Vector3(0.05 * beam, girth * 0.5, 0.05 * beam), Vector3.ZERO, true))
		out.append(_part("ropes", "cylinder", "cloth", "#4a3a2a", Vector3(-length * 0.3, high + girth * 0.2, beam * 0.4), Vector3(0.05 * beam, girth * 0.5, 0.05 * beam), Vector3.ZERO, true))
		out.append(_part("fins", "wedge", "canvas", str(p["envelope_colour"]), Vector3(-long * 0.45, env_y, girth * 0.45), Vector3(long * 0.15, girth * 0.05, girth * 0.4), Vector3(-90, 0, 0), true))
		out.append(_part("fins", "wedge", "canvas", str(p["envelope_colour"]), Vector3(-long * 0.45, env_y + girth * 0.45, 0), Vector3(long * 0.15, girth * 0.4, girth * 0.05)))
		out.append(_part("propellers", "box", "wood", "#3a2a1a", Vector3(-length * 0.5, high * 0.5, 0), Vector3(high * 0.1, high * 1.4, high * 0.25)))
	else:
		out.append(_part("hull", "box", mat, wood, Vector3(-length * 0.05, high / 2.0, 0), Vector3(length * 0.8, high, beam)))
		out.append(_part("bow", "prism", mat, wood, Vector3(length * 0.35 + length * 0.075, high / 2.0, 0), Vector3(high, length * 0.15, beam), Vector3(0, 0, -90)))
		out.append(_part("deck", "box", "wood", "#8a6a48", Vector3(-length * 0.05, high + 0.02, 0), Vector3(length * 0.78, 0.04 * high + 0.02, beam * 0.92)))
	var masts := clampi(int(p["masts"]), 0, 6)
	var mast_h := _f(p, "mast_height", 0.5)
	for i in masts:
		var x := 0.0 if masts == 1 else lerpf(length * 0.28, -length * 0.3, i / float(masts - 1))
		out.append(_part("masts", "cylinder", "wood", "#5a4030", Vector3(x, high + mast_h / 2.0 + lift, 0), Vector3(beam * 0.08, mast_h, beam * 0.08)))
		match str(p["sails"]):
			"square":
				out.append(_part("sails", "box", "canvas", str(p["sail_colour"]), Vector3(x + beam * 0.06, high + mast_h * 0.55, 0), Vector3(beam * 0.04, mast_h * 0.55, beam * 1.2)))
			"triangle":
				out.append(_part("sails", "wedge", "canvas", str(p["sail_colour"]), Vector3(x - mast_h * 0.2, high + mast_h * 0.5, 0), Vector3(mast_h * 0.4, mast_h * 0.75, beam * 0.04), Vector3(0, 180, 0)))
	if bool(p["cabin"]):
		out.append(_part("cabin", "box", "wood", wood, Vector3(-length * 0.3, high + high * 0.5, 0), Vector3(length * 0.2, high, beam * 0.7)))
	var oars := clampi(int(p["oars"]), 0, 60)
	if oars > 0:
		var each := maxi(1, int(oars / 2.0))
		var oar := _part("oars", "cylinder", "wood", "#8a6a48", Vector3(length * 0.2, high * 0.7, beam * 0.75), Vector3(beam * 0.05, beam * 0.9, beam * 0.05), Vector3(70, 0, 0), true)
		oar["copies"] = each
		oar["step"] = [-length * 0.5 / maxf(1.0, each - 1.0), 0, 0]
		out.append(oar)
	return out


static func _building(p: Dictionary) -> Array:
	var w := _f(p, "width", 1.0)
	var d := _f(p, "depth", 1.0)
	var tall := clampi(int(p["storeys"]), 1, 30) * _f(p, "storey_height", 1.0)
	var is_round := str(p["footprint"]) == "round"
	var walls := str(p["wall_colour"])
	var out := []
	if is_round:
		d = w
		out.append(_part("walls", "cylinder", str(p["wall_material"]), walls, Vector3(0, tall / 2.0, 0), Vector3(w, tall, w)))
	else:
		out.append(_part("walls", "box", str(p["wall_material"]), walls, Vector3(0, tall / 2.0, 0), Vector3(w, tall, d)))
	var rh := _f(p, "roof_height", 0.1)
	var roof_mat := str(p["roof_material"])
	var roof_col := str(p["roof_colour"])
	match str(p["roof"]):
		"gable":
			out.append(_part("roof", "prism", roof_mat, roof_col, Vector3(0, tall + rh / 2.0, 0), Vector3(d * 1.15, rh, w * 1.1), Vector3(0, 90, 0)))
		"hip", "cone":
			out.append(_part("roof", "cone", roof_mat, roof_col, Vector3(0, tall + rh / 2.0, 0), Vector3(w * 1.15, rh, d * 1.15)))
		"dome":
			out.append(_part("roof", "sphere", roof_mat, roof_col, Vector3(0, tall, 0), Vector3(w * 1.02, rh * 2.0, d * 1.02)))
		"flat":
			out.append(_part("roof", "box", roof_mat, roof_col, Vector3(0, tall + 0.15, 0), Vector3(w * 1.05, 0.3, d * 1.05)))
	var storeys := clampi(int(p["storeys"]), 1, 30)
	var per := clampi(int(p["windows"]), 0, 12)
	var sh := tall / storeys
	if per > 0:
		for s in storeys:
			var win := _part("windows", "box", "glass", "#3a4a5a", Vector3(-w * 0.35, sh * (s + 0.55), d / 2.0), Vector3(w * 0.1, sh * 0.35, 0.1), Vector3.ZERO, true)
			win["copies"] = per
			win["step"] = [w * 0.7 / maxf(1.0, per - 1.0), 0, 0]
			if per == 1:
				win["centre"] = [0, sh * (s + 0.55), d / 2.0]
			out.append(win)
	if bool(p["door"]):
		out.append(_part("door", "box", "wood", "#4a3020", Vector3(w / 2.0, minf(2.2, sh * 0.7) / 2.0, 0), Vector3(0.15, minf(2.2, sh * 0.7), minf(1.2, d * 0.3))))
	var chimneys := clampi(int(p["chimneys"]), 0, 6)
	for i in chimneys:
		out.append(_part("chimneys", "box", "brick", "#6a4a3a", Vector3(lerpf(-w * 0.3, w * 0.3, (i + 0.5) / chimneys), tall + rh * 0.6, d * 0.2), Vector3(0.6, rh * 0.9, 0.6)))
	_on_stilts(out, clampf(_f(p, "stilts"), 0.0, 30.0), w, d)
	return out


## Everything raised by `high` metres, on posts under its corners and middles (a hut on stilts).
static func _on_stilts(out: Array, high: float, w: float, d: float) -> void:
	if high <= 0.0:
		return
	for part in out:
		part["centre"][1] = float(part["centre"][1]) + high
	var post := clampf(minf(w, d) * 0.06, 0.15, 0.6)
	for x in [-0.45, 0.0, 0.45]:
		for z in [-0.45, 0.45]:
			out.append(_part("stilts", "cylinder", "wood", "#5a4632", Vector3(x * w, high / 2.0, z * d), Vector3(post, high, post)))


static func _tree(p: Dictionary) -> Array:
	var tall := _f(p, "height", 0.3)
	var trunk_w := _f(p, "trunk_width", 0.02)
	var crown_w := _f(p, "crown_width", 0.1)
	var leaf := str(p["leaf_colour"])
	var bark := str(p["trunk_colour"])
	var out := []
	var crown := str(p["crown"])
	var trunk_h := tall * (0.95 if crown in ["palm", "bare"] else 0.55)
	out.append(_part("trunk", "cylinder", "bark", bark, Vector3(0, trunk_h / 2.0, 0), Vector3(trunk_w, trunk_h, trunk_w)))
	var top := tall - trunk_h
	match crown:
		"round":
			out.append(_part("crown", "sphere", "leaves", leaf, Vector3(0, trunk_h + top * 0.4, 0), Vector3(crown_w, top * 1.1, crown_w)))
		"cone":
			out.append(_part("crown", "cone", "leaves", leaf, Vector3(0, trunk_h * 0.6 + (tall - trunk_h * 0.6) / 2.0, 0), Vector3(crown_w, tall - trunk_h * 0.6, crown_w)))
		"columnar":
			out.append(_part("crown", "capsule", "leaves", leaf, Vector3(0, trunk_h * 0.5 + (tall - trunk_h * 0.5) / 2.0, 0), Vector3(crown_w * 0.5, tall - trunk_h * 0.5, crown_w * 0.5)))
		"droop":
			out.append(_part("crown", "sphere", "leaves", leaf, Vector3(0, trunk_h + top * 0.2, 0), Vector3(crown_w, top * 0.9, crown_w)))
			out.append(_part("hanging", "cylinder", "leaves", leaf, Vector3(0, trunk_h - top * 0.1, 0), Vector3(crown_w * 0.95, top * 0.8, crown_w * 0.95)))
		"flat":
			out.append(_part("crown", "sphere", "leaves", leaf, Vector3(0, trunk_h + top * 0.3, 0), Vector3(crown_w, top * 0.4, crown_w)))
		"palm":
			for a in 6:
				out.append(_part("fronds", "wedge", "leaves", leaf, Vector3(cos(a * TAU / 6) * crown_w * 0.25, trunk_h, sin(a * TAU / 6) * crown_w * 0.25), Vector3(crown_w * 0.5, 0.1 + crown_w * 0.03, crown_w * 0.12), Vector3(0, -rad_to_deg(a * TAU / 6), -15)))
		"bare":
			for a in 4:
				out.append(_part("branches", "cylinder", "bark", bark, Vector3(cos(a * TAU / 4) * crown_w * 0.18, trunk_h * 0.8, sin(a * TAU / 4) * crown_w * 0.18), Vector3(trunk_w * 0.35, crown_w * 0.45, trunk_w * 0.35), Vector3(sin(a * TAU / 4) * 40, 0, -cos(a * TAU / 4) * 40)))
	if bool(p["roots"]):
		for a in 5:
			out.append(_part("roots", "cone", "bark", bark, Vector3(cos(a * TAU / 5) * trunk_w * 1.1, trunk_w * 0.35, sin(a * TAU / 5) * trunk_w * 1.1), Vector3(trunk_w * 0.35, trunk_w * 0.7, trunk_w * 0.35)))
		out.append(_part("roots", "cone", "bark", bark, Vector3(0, trunk_w * 0.5, 0), Vector3(trunk_w * 2.2, trunk_w, trunk_w * 2.2)))
	return out


static func _tower(p: Dictionary) -> Array:
	var tall := _f(p, "height", 1.0)
	var wide := _f(p, "width", 0.5)
	var is_round := str(p["shape"]) == "round"
	var mat := str(p["material"])
	var col := str(p["colour"])
	var out := []
	var body := tall * (0.82 if bool(p["ruined"]) else 0.78)
	out.append(_part("tower", "cylinder" if is_round else "box", mat, col, Vector3(0, body / 2.0, 0), Vector3(wide, body, wide)))
	if bool(p["ruined"]):
		for i in 5:
			var a := i * TAU / 5
			out.append(_part("broken top", "box", mat, col, Vector3(cos(a) * wide * 0.4, body + (0.3 + 0.5 * ((i * 7) % 5) / 5.0) * wide * 0.4, sin(a) * wide * 0.4), Vector3(wide * 0.25, (0.3 + 0.7 * ((i * 7) % 5) / 5.0) * wide * 0.8, wide * 0.25)))
	else:
		var top_h := tall - body
		match str(p["top"]):
			"cone", "spire":
				out.append(_part("top", "cone", "tile", str(p["top_colour"]), Vector3(0, body + top_h * (1.6 if str(p["top"]) == "spire" else 1.0) / 2.0, 0), Vector3(wide * 1.15, top_h * (1.6 if str(p["top"]) == "spire" else 1.0), wide * 1.15)))
			"dome":
				out.append(_part("top", "sphere", "tile", str(p["top_colour"]), Vector3(0, body, 0), Vector3(wide, top_h * 2.0, wide)))
			"battlements":
				for i in 8:
					var a := i * TAU / 8
					out.append(_part("battlements", "box", mat, col, Vector3(cos(a) * wide * 0.42, body + wide * 0.12, sin(a) * wide * 0.42), Vector3(wide * 0.18, wide * 0.25, wide * 0.18)))
			_:
				out.append(_part("top", "box", mat, col, Vector3(0, body + 0.1, 0), Vector3(wide * 1.1, 0.2, wide * 1.1)))
	var windows := clampi(int(p["windows"]), 0, 20)
	for i in windows:
		out.append(_part("windows", "box", "glass", "#2a3038", Vector3(wide * 0.5, body * (i + 0.6) / (windows + 0.4), 0), Vector3(0.2, minf(1.4, body / (windows + 1) * 0.5), minf(0.8, wide * 0.18))))
	_sails(out, p, body, wide)
	return out


## A windmill's sails on the tower's front (+x) near its top, round a hub, evenly spaced; kept
## off the ground.
static func _sails(out: Array, p: Dictionary, body: float, wide: float) -> void:
	var count := clampi(int(p["sails"]), 0, 16)
	if count == 0:
		return
	var hub_y := body * 0.85
	var hub := Vector3(wide * 0.5 + wide * 0.12, hub_y, 0)
	var long := clampf(_f(p, "sail_length") if _f(p, "sail_length") > 0.0 else body / 3.0, 0.3, hub_y * 0.92)
	var hub_r := clampf(wide * 0.12, 0.1, 1.5)
	out.append(_part("hub", "cylinder", "wood", "#4a3a2a", hub, Vector3(hub_r * 2.0, wide * 0.25, hub_r * 2.0), Vector3(0, 0, 90)))
	for k in count:
		var a := TAU * k / count
		var reach := hub_r + long / 2.0
		out.append(_part("sails", "box", "canvas", str(p["sail_colour"]), hub + Vector3(wide * 0.06, cos(a) * reach, sin(a) * reach),
			Vector3(0.08, long, maxf(long * 0.22, 0.2)), Vector3(rad_to_deg(a), 0, 0)))


static func _arch(p: Dictionary) -> Array:
	var span := _f(p, "span", 0.5)
	var tall := _f(p, "height", 0.5)
	var thick := _f(p, "thickness", 0.05)
	var mat := str(p["material"])
	var col := str(p["colour"])
	match str(p["curve"]):
		"lintel":
			return [_part("posts", "box", mat, col, Vector3(0, tall / 2.0, span / 2.0), Vector3(thick, tall, thick), Vector3.ZERO, true),
				_part("beam", "box", mat, col, Vector3(0, tall + thick * 0.4, 0), Vector3(thick * 1.2, thick * 0.8, span + thick * 1.6))]
		"pointed":
			return [_part("arch", "arch", mat, col, Vector3(0, tall / 2.0, 0), Vector3(span + thick * 2.0, tall, thick), Vector3(0, 90, 0)),
				_part("point", "cone", mat, col, Vector3(0, tall, 0), Vector3(thick * 1.2, tall * 0.25, thick))]
	return [_part("arch", "arch", mat, col, Vector3(0, tall / 2.0, 0), Vector3(span + thick * 2.0, tall, thick), Vector3(0, 90, 0))]


## A castle, fort or walled stronghold: the keep (if any) first, then the curtain wall round it
## with a gateway in its front (+x), towers at its corners and then along its sides, and
## battlements: notches along the wall tops, a ring of them on each tower.
static func _fortress(p: Dictionary) -> Array:
	var w := _f(p, "width", 4.0)
	var d := _f(p, "depth", 4.0)
	var ruined := bool(p["ruined"])
	var wall_h := _f(p, "wall_height", 1.0) * (0.6 if ruined else 1.0)
	var thick := clampf(minf(w, d) * 0.05, 0.5, 3.0)
	var mat := str(p["material"])
	var col := str(p["colour"])
	var notched := bool(p["battlements"]) and not ruined
	var out := []
	if bool(p["keep"]):
		var kh := maxf(_f(p, "keep_height", 1.0), wall_h * 1.3) * (0.7 if ruined else 1.0)
		var keep := Vector3(w * 0.34, kh, d * 0.34)
		out.append(_part("keep", "box", mat, col, Vector3(-w * 0.08, kh / 2.0, 0), keep))
		if notched:
			_notches(out, Vector3(-w * 0.08, kh, 0), keep.x, keep.z, thick, mat, col)
		out.append(_part("windows", "box", "glass", "#20242a", Vector3(-w * 0.08 + keep.x / 2.0, kh * 0.7, 0), Vector3(0.1, minf(2.0, kh * 0.12), minf(1.0, keep.z * 0.1))))
	var gate := clampf(d * 0.18, 3.0, 8.0) if bool(p["gate"]) else 0.0
	var side := (d - gate) / 2.0
	out.append(_part("walls", "box", mat, col, Vector3(-w / 2.0 + thick / 2.0, wall_h / 2.0, 0), Vector3(thick, wall_h, d)))
	out.append(_part("walls", "box", mat, col, Vector3(0, wall_h / 2.0, -d / 2.0 + thick / 2.0), Vector3(w, wall_h, thick)))
	out.append(_part("walls", "box", mat, col, Vector3(0, wall_h / 2.0, d / 2.0 - thick / 2.0), Vector3(w, wall_h, thick)))
	for flip in [-1.0, 1.0]:
		out.append(_part("walls", "box", mat, col, Vector3(w / 2.0 - thick / 2.0, wall_h / 2.0, flip * (gate / 2.0 + side / 2.0)), Vector3(thick, wall_h, side)))
	if gate > 0.0:
		var opening := minf(wall_h * 0.7, gate * 1.3)
		out.append(_part("walls", "box", mat, col, Vector3(w / 2.0 - thick / 2.0, (opening + wall_h) / 2.0, 0), Vector3(thick, wall_h - opening, gate)))
		out.append(_part("gate", "box", "wood", "#4a3424", Vector3(w / 2.0 - thick * 0.3, opening / 2.0, 0), Vector3(0.25, opening, gate * 0.95)))
	if notched:
		_notches(out, Vector3(0, wall_h, 0), w, d, thick, mat, col)
	var spots := [Vector2(w / 2, d / 2), Vector2(w / 2, -d / 2), Vector2(-w / 2, d / 2), Vector2(-w / 2, -d / 2),
		Vector2(-w / 2, 0), Vector2(0, d / 2), Vector2(0, -d / 2), Vector2(w / 2, 0)]
	var towers := clampi(int(p["towers"]), 0, 8)
	var across := clampf(thick * 2.6, 2.0, 9.0)
	var th := maxf(_f(p, "tower_height", 1.0), wall_h * 1.25) * (0.75 if ruined else 1.0)
	var is_round := bool(p["round_towers"])
	for i in towers:
		var at: Vector2 = spots[i]
		if i == 7 and gate > 0.0:
			at = Vector2(w / 2, gate / 2.0 + across / 2.0)
		out.append(_part("towers", "cylinder" if is_round else "box", mat, col, Vector3(at.x, th / 2.0, at.y), Vector3(across, th, across)))
		if ruined:
			continue
		if str(p["tower_tops"]) == "cone":
			out.append(_part("tower tops", "cone", "tile", str(p["roof_colour"]), Vector3(at.x, th + across * 0.5, at.y), Vector3(across * 1.15, across, across * 1.15)))
		elif notched:
			for k in 6:
				var a := TAU * k / 6.0
				out.append(_part("battlements", "box", mat, col, Vector3(at.x + cos(a) * across * 0.4, th + 0.4, at.y + sin(a) * across * 0.4), Vector3(across * 0.2, 0.8, across * 0.2)))
	return out


## Battlements round a rectangle's top (w by d, its middle at `top`): notches a merlon's width
## apart along each side, at most 30 a side.
static func _notches(out: Array, top: Vector3, w: float, d: float, thick: float, mat: String, col: String) -> void:
	var tall := clampf(thick * 0.9, 0.5, 1.4)
	for along_x in [true, false]:
		var length := w if along_x else d
		var count := clampi(int(length / 2.0), 2, 30)
		var gap := length / count
		for flip in [-1.0, 1.0]:
			var first := top + (Vector3(-length / 2.0 + gap / 2.0, tall / 2.0, flip * (d / 2.0 - thick / 2.0)) if along_x else Vector3(flip * (w / 2.0 - thick / 2.0), tall / 2.0, -length / 2.0 + gap / 2.0))
			var notch := _part("battlements", "box", mat, col, first, Vector3(gap * 0.5, tall, thick) if along_x else Vector3(thick, tall, gap * 0.5))
			notch["copies"] = count
			notch["step"] = [gap, 0, 0] if along_x else [0, 0, gap]
			out.append(notch)


static func _vehicle(p: Dictionary) -> Array:
	var length := _f(p, "length", 0.3)
	var wide := _f(p, "width", 0.2)
	var wheel := _f(p, "wheel_size", 0.1)
	var mat := str(p["material"])
	var col := str(p["colour"])
	var out := []
	var sled := str(p["body"]) == "sled"
	var bed_y := (0.35 * wheel if sled else wheel * 0.55)
	var bed_h := (0.4 if str(p["body"]) == "cart" else 0.8) * wide
	var body_h := wide * 1.1 if str(p["body"]) == "coach" else bed_h
	out.append(_part("body", "box", mat, col, Vector3(0, bed_y + body_h / 2.0, 0), Vector3(length, body_h, wide)))
	if sled:
		out.append(_part("runners", "box", "wood", "#4a3020", Vector3(0, bed_y * 0.4, wide * 0.4), Vector3(length * 1.15, bed_y * 0.4, wide * 0.08), Vector3.ZERO, true))
	else:
		var wheels := clampi(int(p["wheels"]), 0, 6)
		var pairs := maxi(1, int(wheels / 2.0))
		for i in pairs:
			var x := 0.0 if pairs == 1 else lerpf(length * 0.32, -length * 0.32, i / float(pairs - 1))
			out.append(_part("wheels", "cylinder", "wood", "#4a3020", Vector3(x, wheel / 2.0, wide / 2.0 + wheel * 0.06), Vector3(wheel, wheel * 0.12, wheel), Vector3(90, 0, 0), true))
	match str(p["cover"]):
		"hoops":
			out.append(_part("cover", "capsule", "canvas", str(p["cover_colour"]), Vector3(0, bed_y + body_h, 0), Vector3(wide * 1.05, length * 0.95, wide * 1.4), Vector3(0, 0, 90)))
		"roof":
			out.append(_part("cover", "box", mat, col, Vector3(0, bed_y + body_h + wide * 0.45, 0), Vector3(length * 0.9, wide * 0.9, wide)))
	out.append(_part("shafts", "cylinder", "wood", "#5a4030", Vector3(length / 2.0 + length * 0.3, bed_y + body_h * 0.3, wide * 0.3), Vector3(0.06 * wide, length * 0.6, 0.06 * wide), Vector3(0, 0, 90), true))
	return out


static func _landform(p: Dictionary) -> Array:
	var tall := _f(p, "height", 0.1)
	var wide := _f(p, "width", 0.1)
	var mat := str(p["material"])
	var col := str(p["colour"])
	match str(p["shape"]):
		"crag":
			return [_part("rock", "cone", mat, col, Vector3(0, tall / 2.0, 0), Vector3(wide, tall, wide * 0.8)),
				_part("rock", "box", mat, col, Vector3(wide * 0.15, tall * 0.3, 0), Vector3(wide * 0.7, tall * 0.6, wide * 0.6), Vector3(0, 25, 8))]
		"hill", "mound":
			return [_part("ground", "sphere", mat, col, Vector3(0, 0, 0), Vector3(wide, tall * 2.0, wide))]
		"pile":
			var out := []
			for i in 6:
				var a := i * TAU / 6
				out.append(_part("stones", "sphere", mat, col, Vector3(cos(a) * wide * 0.3, tall * 0.25, sin(a) * wide * 0.3), Vector3(wide * 0.35, tall * 0.5, wide * 0.3)))
			out.append(_part("stones", "sphere", mat, col, Vector3(0, tall * 0.6, 0), Vector3(wide * 0.4, tall * 0.8, wide * 0.4)))
			return out
	return [_part("rock", "sphere", mat, col, Vector3(0, tall / 2.0, 0), Vector3(wide, tall, wide * 0.8))]
