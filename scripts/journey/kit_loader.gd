extends RefCounted
## Starts loading every kit model in the background when the game starts, so building road and
## places later only has to put copies together (loading a model the first time is the slow part).
## A load() of a model that's still on its way just waits for it.

const Builder = preload("res://scripts/build/builder.gd")

static var _started := false


static func start() -> int:
	if _started:
		return 0
	_started = true
	var count := 0
	for pack in Builder.PACKS.values():
		var folder := DirAccess.open(pack)
		if folder == null:
			continue
		for file in folder.get_files():
			if file.ends_with(".gltf") and ResourceLoader.exists(pack + file):
				ResourceLoader.load_threaded_request(pack + file, "", true)
				count += 1
	return count
