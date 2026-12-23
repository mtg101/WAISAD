extends Node
# gdlint: disable=max-line-length
## What's heard, played (from draft 39's `heard`): three layers, each the sound nearest by meaning
## to its words, from a folder of free (CC0) sounds and tunes described in a list (LIST: each
## file and what it sounds like): what's heard round the traveller (the answer's heard.around: "wind
## in the reeds"), what they ride (the vehicle's words: "in a horse-drawn carriage"), and music
## (heard.music: "a fiddler's jig", '' for none). A layer fades into its new sound when its words
## change, and out when there's nothing that sounds like it. Golden rules 3 and 4: the model says
## what's heard in its own words, and picks the sound, as the stand-ins find a like thing: the
## embedder shortlists the sounds nearest by meaning, the storyteller picks the one a listener would
## take for it, or none; never a list of sounds in code. Measured 20 Dec on 112 heard words from
## draft 39's answers against the 23 sounds: by meaning alone about 20 wrong (hail as a fire, a dog
## as a windstorm, the right ones 0.6 to 0.77 and the wrong 0.53 to 0.63, so no line between them);
## picked from the shortlist about 6 (church bells as a pastoral tune, hail as a windstorm), and
## "none" for what there's no sound for (a helicopter, dogs). Sound made by AI waits till after the PoC.
##
## A child of the game: it watches the newest said scene and the vehicle, and embeds with the
## stand-ins' embedder (on the processor). Logged: `sound` (layer, words, what was picked, how near).
## It also silences the whole game (the master bus, the storyteller's voice too): always with `--mute`
## (long runs), and while the window isn't the one in front if the option says so (on unless turned off).
##
## Placed sounds (Russell, 22 Dec): past the three layers, each thing drawn within HEAR_M is asked,
## nearest first and once a play, which sound it makes itself (THING_ASK, the same shortlist and pick),
## or none; the PLACED nearest with one are heard from where they stand (a 3D player moved to the
## nearest of its pieces), louder as you pass. Logged: `sound_placed` (the thing, what was picked).
##
## Music always playing (Russell, 20 and 23 Dec): with no music heard in the story, the music layer
## plays a backing tune for the moment, never stopping, changing as the scene does. Its words are the
## scene's own (its reading, the time and the weather: BACKING); the embedder shortlists the nearest
## tunes (the list's "music" layer, however near), the tune playing now always among them, and the
## storyteller picks one to suit the moment (BACKING_ASK), keeping the one playing unless another suits
## it better; "none" keeps it too. Golden rules 3 and 4: the model picks, from the tunes' own words.

const RunLog = preload("res://scripts/util/run_log.gd")
const SceneStandIns = preload("res://scripts/scene/scene_stand_ins.gd")
const FakeBackend = preload("res://scripts/llm/fake_backend.gd")
const OptionsPanel = preload("res://scripts/game/options_panel.gd")
## Each layer's slider in the options.
const CALLED := {"around": "Sounds round you", "ride": "What you ride", "music": "Music"}  # list-check: not content (the three layers' names)

## The sounds shortlisted for the storyteller, nearest first, none further than NEAR (cosine).
const SHORTLIST := 5
const NEAR := 0.45
const TITLE := "sound"
## A backing tune's words begin so (words_now), and it's asked for so.
const BACKING := "Background music for this moment of a story: "
const BACKING_ASK := "A moment of a story is described below, and below are tunes. Which one suits it best as quiet background music, for its mood, its place and the time of day? The first is the tune playing now: keep it unless another suits this moment clearly better."
const ASK := "Something is heard in a story, described below. Below are recorded sounds to play for it. Which one sounds most like what's heard, so a listener would take it for that? It must be the same kind of sound (rain for rain, a horse for hooves), not just share a word. Answer \"none\" if none of them sounds like it: silence is better than the wrong sound."
## Placed sounds (Russell, 22 Dec): each thing drawn is asked, the same way, which sound it makes
## itself where it stands, or none (most things are silent). Measured 22 Dec on the 160 things made in
## play (tools/sound_try.py --things): by eye about 35 right, 95 rightly silent, 16 wrong (a large
## church as a steam whistle, houses as a brook); this wording 4 better and 1 worse than the first.
const THING_ASK := "A thing stands in a scene of a story, described below. Below are recorded sounds. Which of them is the sound this thing itself makes as it stands there, so a listener would hear it coming from it (a mill's wheel turning, a smith hammering on the anvil, a flock bleating, an inn full of talk)? Not the sound of something near it (a house by a stream is silent: the stream has its own sound), not one it makes only when it's used or moving (a cart standing, a gate shut, a road), and not music or the weather. Most things are silent: a wall, a house, a well, a fence, a statue, a bench. Answer \"none\" for those, and if none of the sounds is the thing's own."
## How far a thing's sound carries (m), how many are heard at once, how loud one is (dB, at its level
## "around") within PLACED_NEAR_M of it, and how often what's near is looked for (s).
const HEAR_M := 60.0
const PLACED := 4
const PLACED_DB := -8.0
const PLACED_NEAR_M := 8.0
const LOOK_EVERY := 0.25
## Seconds to fade a layer in or out.
const FADE := 2.0
## How loud each layer is at level 1 (dB): what's round them under the ride under the music, all
## under the storyteller (too loud at -6 to -10 in the first playtest). Each has a level in the options.
## The ride's sound keeps time with its speed (Russell, 22 Dec): played this much slower and quieter
## stopped than at full speed (its pitch and loudness), easing between.
const RIDE_SLOWEST := 0.8
const RIDE_STILL_DB := -14.0
const LOUD := {"around": -18.0, "ride": -22.0, "music": -18.0}  # list-check: not content (the three layers' mix)

## The list of sounds: [{"file": "res://…", "about": "what it sounds like", "loop": true}].
static var list_path := "res://assets/sounds/sounds.json"

var game: Node
var sounds: Array = []
## {layer: the words it's playing for}, and the words wanted, as said now.
var playing := {}
var wanted := {}
## {layer: the sound's about now}.
var picked := {}
var busy := false
## {layer: level}, as the options set it (1 as LOUD says, 0 silent, 2 twice as loud).
var levels := {}
## The storyteller asked which sound, on its own connection: stopped when a narration's read (it comes first), and asked again after.
var asker: Node = null
## Silent for good (--mute), quiet while behind (the option), and whether the window's in front.
var muted := false
var quiet_behind := true
var in_front := true
## {thing words: the sound it makes (its about), "" for none}, as the storyteller picked, this play.
var made_sound := {}
## {thing words: its player}, for the things heard now.
var placed := {}
var _stopped := false
var _vectors := {}
## {layer: player} for each layer's sound now; players fading out, freed when silent.
var _players := {}
var _fading: Array[AudioStreamPlayer] = []
var _look_due := 0.0


func _ready() -> void:
	game = get_parent()
	sounds = load_list(list_path)
	_levels_in_options()
	_quiet_in_options()
	if game != null and game.get("backend") != null:
		asker = FakeBackend.new() if game.get("backend") is FakeBackend else game._ollama()
		add_child(asker)
	RunLog.write("sounds", {"list": list_path, "count": sounds.size()})


## Each layer's level from the settings, and its slider in the options (if the game has them).
func _levels_in_options() -> void:
	var settings: ConfigFile = game.get("settings") if game != null else null
	for layer in LOUD:
		levels[layer] = 1.0
		if settings != null:
			levels[layer] = float(settings.get_value("scene", "sound_" + layer, 1.0))
	var options = game.get("_options") if game != null else null
	if not (options is Dictionary) or not options.has("sound"):
		return
	for layer in levels:
		OptionsPanel.volume_row(options["sound"], levels[layer], func(level: float) -> void:
			levels[layer] = level
			game._keep("sound_" + layer, level), CALLED[layer])


## --mute, and the option to go quiet while the window's behind (in the options' sound group).
func _quiet_in_options() -> void:
	muted = OS.get_cmdline_user_args().has("--mute")
	var settings: ConfigFile = game.get("settings") if game != null else null
	if settings != null:
		quiet_behind = bool(settings.get_value("scene", "quiet_behind", true))
	var options = game.get("_options") if game != null else null
	if options is Dictionary and options.has("sound"):
		OptionsPanel.toggle(options["sound"], "Quiet when the window's behind", quiet_behind, func(now: bool) -> void:
			quiet_behind = now
			game._keep("quiet_behind", now)
			_hush())
	_hush()


## The whole game silent or not, as --mute, the option and the window say.
func _hush() -> void:
	AudioServer.set_bus_mute(0, muted or (quiet_behind and not in_front))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		in_front = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_hush()
	elif what == NOTIFICATION_PREDELETE:
		AudioServer.set_bus_mute(0, false)  # (the next game, or test, starts heard)


## How loud a layer is at full now (dB): its LOUD at its level.
func loudness(layer: String) -> float:
	return float(LOUD.get(layer, -18.0)) + linear_to_db(maxf(float(levels.get(layer, 1.0)), 0.001))


## The sounds a list describes, each with a file that's there; [] if there's no list.
static func load_list(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out := []
	for each in parsed if parsed is Array else []:
		if each is Dictionary and str(each.get("about", "")).strip_edges() != "" and ResourceLoader.exists(str(each.get("file", ""))):
			out.append(each)
	return out


## The words each layer wants now: the newest said scene's heard (or, once it's let go, the way going on's, carried from it), and what's ridden.
func words_now() -> Dictionary:
	var out := {"around": "", "ride": "", "music": ""}
	var ride: Node = game.get("ride") if game != null else null
	if ride == null or ride.scenes.is_empty():
		return out
	var newest: int = ride.newest_said()
	var answer: Dictionary = ride.scenes[newest if newest >= 0 else -1]["answer"]  # the said scene long passed and let go: the way going on carries its heard
	var heard: Dictionary = answer.get("heard", {}) if answer.get("heard", {}) is Dictionary else {}
	out["around"] = str(heard.get("around", "")).strip_edges()
	out["music"] = str(heard.get("music", "")).strip_edges()
	if out["music"] == "":  # none heard in the story: a backing tune for the moment, always
		var state: Dictionary = game.get("state") if game.get("state") is Dictionary else {}
		out["music"] = BACKING + "%s It is %s, and the weather is %s." % [str(answer.get("reading", "")).strip_edges(), state.get("time_of_day", "day"),
			str(answer.get("weather", state.get("weather", "clear")))]
	out["ride"] = str(ride.vehicle.words).strip_edges()
	return out


func _process(delta: float) -> void:
	_fade(delta)
	if sounds.is_empty() or game == null:
		return
	_look_due -= delta
	var near := {}
	if _look_due <= 0.0:
		_look_due = LOOK_EVERY
		near = things_near()
		_place(near)
	var now := words_now()
	for layer in now:
		wanted[layer] = now[layer]
	if busy and game.get("reading") and asker != null and not _stopped:
		_stopped = true
		asker.stop()  # what's said comes first: this sound's asked again once it's read
	if busy or game.get("reading"):
		return
	for layer in wanted:
		if wanted[layer] != playing.get(layer, ""):
			_pick(layer, wanted[layer])
			return
	for words in near:
		if not made_sound.has(words):
			_pick_thing(words)  # nearest first
			return


## The sound a thing makes itself, asked once a play.
func _pick_thing(words: String) -> void:
	busy = true
	_stopped = false
	var best: Array = await nearest(words, THING_ASK, "Thing")
	busy = false
	if _stopped:
		return  # stopped for a narration: asked again after
	made_sound[words] = best[0]
	RunLog.write("sound_placed", {"thing": words, "picked": best[0], "near": snappedf(best[1], 0.01)})


## The things drawn within HEAR_M of the view, nearest first: {words: the nearest of its pieces}.
func things_near() -> Dictionary:
	var ride: Node = game.get("ride") if game != null else null
	if ride == null or ride.get("camera") == null:
		return {}
	var ear: Vector3 = ride.camera.global_position
	var found := []
	for scene in ride.scenes:
		var made := (scene["node"] as Node).get_node_or_null("Made")
		for thing in made.get_meta("placed", []) if made != null else []:
			if not is_instance_valid(thing) or str(thing.get_meta("what", "")) == "":
				continue
			for piece in thing.get_children():
				if piece is Node3D and not piece is Label3D and (piece as Node3D).global_position.distance_to(ear) < HEAR_M:
					found.append([(piece as Node3D).global_position.distance_to(ear), str(thing.get_meta("what")), piece])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := {}
	for each in found:
		if not out.has(each[1]):
			out[each[1]] = each[2]
	return out


## The PLACED nearest things that make a sound heard from where they stand (not one the layer round
## the traveller already plays); the rest fade out.
func _place(near: Dictionary) -> void:
	var heard := {}
	for words in near:
		var about := str(made_sound.get(words, ""))
		if about != "" and about != picked.get("around", "") and heard.size() < PLACED:
			heard[words] = near[words]
	for words in placed.keys():
		if not heard.has(words):
			var going: AudioStreamPlayer3D = placed[words]
			placed.erase(words)
			going.create_tween().tween_property(going, "volume_db", -60.0, FADE).finished.connect(going.queue_free)
	for words in heard:
		if not placed.has(words):
			placed[words] = _player_3d(made_sound[words])
		placed[words].global_position = (heard[words] as Node3D).global_position
		placed[words].volume_db = PLACED_DB + linear_to_db(maxf(float(levels.get("around", 1.0)), 0.001))


## A sound heard from a spot: louder the nearer, silent past HEAR_M.
func _player_3d(about: String) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = "Placed"
	player.stream = _stream(about)
	player.unit_size = PLACED_NEAR_M
	player.max_distance = HEAR_M
	add_child(player, true)
	player.play()
	return player


## A layer's sound for these words: the nearest by meaning, faded in; none near enough, or no
## words, and the layer fades out.
func _pick(layer: String, words: String) -> void:
	busy = true
	_stopped = false
	playing[layer] = words
	var best := ["", 0.0]
	var backing := layer == "music" and words.begins_with(BACKING)
	if backing:
		best = await nearest(words.trim_prefix(BACKING), BACKING_ASK, "The moment", "music", str(picked.get("music", "")))
	elif words != "":
		best = await nearest(words)
	if _stopped:
		playing.erase(layer)  # stopped for a narration: asked again after
		busy = false
		return
	if playing.get(layer, "") != words:
		busy = false
		return  # changed again while it was being found
	RunLog.write("sound", {"layer": layer, "words": words, "picked": best[0], "near": snappedf(best[1], 0.01), "backing": backing})
	if backing and best[0] == "":
		best[0] = str(picked.get("music", ""))  # none: the tune playing goes on (the music never stops)
	if best[0] != picked.get(layer, ""):
		picked[layer] = best[0]
		_play(layer, best[0])
	busy = false


## The sound for the words, as [its about, how near]: the storyteller's pick from those nearest by
## meaning, or ["", 0] for none. layer: only the list's sounds of that layer, the nearest however far
## (a backing tune), with `first` (the one playing) first among them.
func nearest(words: String, question := ASK, said := "Heard", layer := "", first := "") -> Array:
	var backend: Node = game.stand_ins.backend if game != null and game.get("stand_ins") != null else null
	if backend == null:
		return ["", 0.0]
	var abouts: Array = sounds.filter(func(s: Dictionary) -> bool: return layer == "" or str(s.get("layer", "")) == layer).map(func(s: Dictionary) -> String: return str(s["about"]))
	var fresh: Array = abouts.filter(func(a: String) -> bool: return not _vectors.has(a))
	var vectors: Array = await backend.embed(fresh + [words], "document")
	if vectors.size() != fresh.size() + 1:
		return ["", 0.0]
	for i in fresh.size():
		_vectors[fresh[i]] = vectors[i]
	var near := []
	for about in abouts:
		var close := SceneStandIns.cosine(vectors[-1], _vectors[about])
		if close >= NEAR or layer != "":
			near.append([close, about])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	near = near.slice(0, SHORTLIST)
	if first != "" and abouts.has(first):
		near = [[SceneStandIns.cosine(vectors[-1], _vectors[first]), first]] + near.filter(func(pair: Array) -> bool: return pair[1] != first).slice(0, SHORTLIST - 1)
	if near.is_empty():
		return ["", 0.0]
	var shortlist: Array = near.map(func(pair: Array) -> String: return pair[1])
	var choice := await ask(asker if asker != null else backend, words, shortlist, question, said)
	for pair in near:
		if pair[1] == choice:
			return [choice, pair[0]]
	return ["", 0.0]


## The storyteller's pick from the shortlist ("none" if none sounds like it, or the ask failed).
static func ask(asked: Node, words: String, shortlist: Array, question := ASK, said := "Heard") -> String:
	var schema := {"title": TITLE, "type": "object", "properties": {"sound": {"type": "string", "enum": shortlist + ["none"]}}, "required": ["sound"]}
	var messages := [{"role": "system", "content": question}, {"role": "user", "content": "%s: %s\nSounds: %s" % [said, words, "; ".join(shortlist)]}]  # list-check: not content (a chat message's keys)
	var reply: Dictionary = await asked.ask_json(messages, schema)
	var parsed = JSON.parse_string(str(reply.get("text", ""))) if reply.get("ok", false) else null
	var choice := str(parsed.get("sound", "none")) if parsed is Dictionary else "none"
	return choice if shortlist.has(choice) else "none"


## The layer's old sound fades out; the new one (by its about, "" for none) fades in, looping.
func _play(layer: String, about: String) -> void:
	if _players.has(layer):
		_fading.append(_players[layer])
		_players.erase(layer)
	if about == "":
		return
	var stream := _stream(about)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.name = "Sound_" + layer
	player.stream = stream
	player.volume_db = -60.0
	player.set_meta("layer", layer)
	add_child(player)
	player.play()
	_players[layer] = player


## A sound of the list by its about, set to loop if the list says so.
func _stream(about: String) -> AudioStream:
	var sound: Dictionary = sounds.filter(func(s: Dictionary) -> bool: return s["about"] == about)[0]
	var stream: AudioStream = load(str(sound["file"]))
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = sound.get("loop", true) == true
	elif stream is AudioStreamWAV and sound.get("loop", true) == true:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(stream as AudioStreamWAV).loop_end = int((stream as AudioStreamWAV).get_length() * (stream as AudioStreamWAV).mix_rate)
	return stream


## How much of full speed what's ridden is going (1 with no ride: tests, the old game).
func pace() -> float:
	var ride: Node = game.get("ride") if game != null else null
	if ride == null or ride.get("_speed") == null:
		return 1.0
	return clampf(float(ride._speed) / float(ride.SPEED), 0.0, 1.0)


func _pace_db() -> float:
	return lerpf(RIDE_STILL_DB, 0.0, pace())


## Each layer's sound eases to full, those fading out to silence (then freed).
func _fade(delta: float) -> void:
	var step := 60.0 * delta / FADE
	for layer in _players:
		var player: AudioStreamPlayer = _players[layer]
		var full := loudness(layer) + (_pace_db() if layer == "ride" else 0.0)
		player.volume_db = minf(full, player.volume_db + step) if player.volume_db <= full else move_toward(player.volume_db, full, step)
		if layer == "ride":
			player.pitch_scale = lerpf(RIDE_SLOWEST, 1.0, pace())
	for player in _fading.duplicate():
		player.volume_db -= step
		if player.volume_db <= -60.0:
			_fading.erase(player)
			player.queue_free()
