extends RefCounted
## Growing in (the plan's "growing in"): something newly drawn grows up out of the ground over a
## second or two instead of popping into being, so the world reads as being told into place. It's
## stretched up from flat (only its height), so it stays where it stands: one thing, a row of them or
## a whole scattered wood alike. Used wherever something appears: a new scene's things, and a thing
## drawn again as its design or made shape comes (scene_ride.gd).
##
##   add_child(node); Grow.grow_in(node)   # once it's in the tree

## How long growing in takes, in seconds.
const SECONDS := 1.5


static func grow_in(node: Node3D, seconds := SECONDS) -> void:
	if not node.is_inside_tree():
		return
	var full := node.scale
	node.scale = Vector3(full.x, full.y * 0.01, full.z)
	node.create_tween().tween_property(node, "scale", full, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
