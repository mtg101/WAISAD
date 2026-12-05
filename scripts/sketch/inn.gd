extends "res://scripts/sketch/sketch.gd"
## The inn narration's place (inn_place.gd), built by hand and seen from the road, in the painterly
## look. T and W change the time of day and the weather; see sketch.gd for screenshots.

const InnPlace = preload("res://scripts/sketch/inn_place.gd")


func build() -> void:
	add_child(InnPlace.build())
	var camera := Camera3D.new()
	camera.fov = 55
	add_child(camera)
	camera.look_at_from_position(InnPlace.EYE, InnPlace.LOOK_AT)
