extends Node
# gdlint: disable=max-line-length
## Ground tiles in the game (the plan's "ground with texture"): every ground the storyteller names
## (its "surface" words, "wet meadow grass"), and every way's ("a muddy lane"), is painted once as a repeating tile by the maker
## (scene_maker.paint_tile), in the order the scenes come, each before the next thing (the ground's always in view); kept, and
## shown on every ground with those words (scene_drawer.show_tile), fading in when it arrives.
## Nothing here knows what any ground is: the words are the storyteller's.
##
## A child of the game (scene_game.gd), whose ride, maker and can_make() it uses:
##   add_child(preload("res://scripts/scene/scene_tiles.gd").new())

const SceneDrawer = preload("res://scripts/scene/scene_drawer.gd")
## How long a tile takes to fade in on the ground when it arrives, in seconds.
const FADE := 2.0

## Grounds waiting for a tile, first said first; the one being painted, since when (the game's clock);
## every ground seen, in the order said (for the list of what's being made).
var to_paint: Array = []
var painting := ""
var painting_since := 0.0
var order: Array = []

var _seen := {}  # scenes already looked at (their nodes)
var _failed := {}  # grounds whose tile couldn't be painted: not asked again this play


func _ready() -> void:
	name = "Tiles"  # found by the list of what's being made (scene_progress.gd)
	SceneDrawer.tiles.clear()
	var kept: Dictionary = get_parent().maker.tiles
	for words in kept:
		_load(str(words), str(kept[words]))


func _process(_delta: float) -> void:
	var game := get_parent()
	for each in game.ride.scenes:
		if not _seen.has(each["node"]):
			_seen[each["node"]] = true
			_want(each["answer"])
	if painting == "" and not to_paint.is_empty() and game.can_make():  # waits its turn in the maker, before the next thing
		_paint_next()


## An answer's grounds and ways that have no tile yet, queued (the way's first: it's under the traveller).
func _want(answer: Dictionary) -> void:
	var surfaces := []
	for stretch in answer.get("stretches", []):
		surfaces.append(stretch.get("way", {}) if stretch is Dictionary else {})
	for ground in answer.get("ground", []):
		surfaces.append(ground.get("surface", {}) if ground is Dictionary else {})
	for surface in surfaces:
		var words := str(surface.get("what", "")).strip_edges() if surface is Dictionary else ""
		if words != "" and not order.has(words):
			order.append(words)
		if words != "" and not SceneDrawer.tiles.has(words) and not to_paint.has(words) and painting != words and not _failed.has(words):
			to_paint.append(words)


func _paint_next() -> void:
	var game := get_parent()
	painting = str(to_paint.pop_front())
	painting_since = game._clock
	var png: String = await game.maker.paint_tile(painting)
	var words := painting
	painting = ""
	if png != "":
		game.progress.took("tile", game._clock - painting_since)
	if png == "" or not _load(words, png):
		_failed[words] = true
		return
	for each in game.ride.scenes:
		var node := each["node"] as Node3D
		var strips: Array = node.get_node("Ground").get_children() if node.get_node_or_null("Ground") != null else []
		if node.get_node_or_null("Way") != null:
			strips.append(node.get_node("Way"))
		for strip in strips:
			SceneDrawer.show_tile(strip, words, FADE)


## A tile read from its file into SceneDrawer.tiles, with its mean colour (linear) for the tint.
func _load(words: String, png: String) -> bool:
	var image := Image.load_from_file(png)
	if image == null or image.is_empty():
		return false
	var one := image.duplicate() as Image
	one.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	image.generate_mipmaps()
	SceneDrawer.tiles[words] = {"texture": ImageTexture.create_from_image(image), "mean": one.get_pixel(0, 0).srgb_to_linear()}
	return true
