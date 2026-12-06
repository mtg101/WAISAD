extends RefCounted
## What the dashboard's testing buttons (test_controls.gd) do in the game (game.gd): each says
## what it did under the buttons, and in the run log.

const RunLog = preload("res://scripts/util/run_log.gd")


static func connect_to(game: Node) -> void:
	var controls: Node = game.dashboard.controls
	var say := func(text: String) -> void:
		controls.said.text = text
	controls.narrate.connect(func(text: String): game.narrate(text))
	controls.shape_now.connect(func():
		if game.workshop == null or game.workshop.queue.is_empty():
			say.call("Nothing's waiting to be shaped.")
		elif game.workshop.working:
			say.call("Already shaping the %s." % game.workshop.queue[0])
		else:
			say.call("Shaping the %s now." % game.workshop.queue[0])
			game.workshop.work_now())
	controls.let_go.connect(func():
		game.models.let_go_all()
		say.call("Let go of the game's models (the next narration loads the storyteller again)."))
	controls.speed.connect(func(times: float):
		Engine.time_scale = times
		RunLog.write("speed", {"times": times})
		say.call("Everything at %d× the speed." % int(times)))
	controls.copy_chain.connect(func():
		var text: String = game.dashboard.picked_chain()
		DisplayServer.clipboard_set(text)
		say.call("Copied %d characters." % text.length() if text != "" else "Nothing said yet to copy."))
	controls.screenshot.connect(func():
		var folder := ProjectSettings.globalize_path("res://reports/shots/play") if OS.has_feature("editor") else OS.get_user_data_dir().path_join("shots")
		DirAccess.make_dir_recursive_absolute(folder)
		var path := folder.path_join(Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_") + ".png")
		game.get_viewport().get_texture().get_image().save_png(path)
		RunLog.write("screenshot", {"path": path})
		say.call("Saved %s" % path))
	controls.open_logs.connect(func():
		OS.shell_open(RunLog.log_folder())
		say.call("Opened %s" % RunLog.log_folder()))
