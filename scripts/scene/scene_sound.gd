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
const ASK := "Something is heard in a story, described below. Below are recorded sounds to play for it. Which one sounds most like what's heard, so a listener would take it for that? It must be the same kind of sound (rain for rain, a horse for hooves), not just share a word. Answer \"none\" if none of them sounds like it: silence is better than the wrong sound."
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
var _stopped := false
var _vectors := {}
## {layer: player} for each layer's sound now; players fading out, freed when silent.
var _players := {}
var _fading: Array[AudioStreamPlayer] = []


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
	out["ride"] = str(ride.vehicle.words).strip_edges()
	return out


func _process(delta: float) -> void:
	_fade(delta)
	if sounds.is_empty() or game == null:
		return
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


## A layer's sound for these words: the nearest by meaning, faded in; none near enough, or no
## words, and the layer fades out.
func _pick(layer: String, words: String) -> void:
	busy = true
	_stopped = false
	playing[layer] = words
	var best := ["", 0.0]
	if words != "":
		best = await nearest(words)
	if _stopped:
		playing.erase(layer)  # stopped for a narration: asked again after
		busy = false
		return
	if playing.get(layer, "") != words:
		busy = false
		return  # changed again while it was being found
	RunLog.write("sound", {"layer": layer, "words": words, "picked": best[0], "near": snappedf(best[1], 0.01)})
	if best[0] != picked.get(layer, ""):
		picked[layer] = best[0]
		_play(layer, best[0])
	busy = false


## The sound for the words, as [its about, how near]: the storyteller's pick from those nearest by
## meaning, or ["", 0] for none.
func nearest(words: String) -> Array:
	var backend: Node = game.stand_ins.backend if game != null and game.get("stand_ins") != null else null
	if backend == null:
		return ["", 0.0]
	var abouts: Array = sounds.map(func(s: Dictionary) -> String: return str(s["about"]))
	var fresh: Array = abouts.filter(func(a: String) -> bool: return not _vectors.has(a))
	var vectors: Array = await backend.embed(fresh + [words], "document")
	if vectors.size() != fresh.size() + 1:
		return ["", 0.0]
	for i in fresh.size():
		_vectors[fresh[i]] = vectors[i]
	var near := []
	for about in abouts:
		var close := SceneStandIns.cosine(vectors[-1], _vectors[about])
		if close >= NEAR:
			near.append([close, about])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	near = near.slice(0, SHORTLIST)
	if near.is_empty():
		return ["", 0.0]
	var shortlist: Array = near.map(func(pair: Array) -> String: return pair[1])
	var choice := await ask(asker if asker != null else backend, words, shortlist)
	for pair in near:
		if pair[1] == choice:
			return [choice, pair[0]]
	return ["", 0.0]


## The storyteller's pick from the shortlist ("none" if none sounds like it, or the ask failed).
static func ask(asked: Node, words: String, shortlist: Array) -> String:
	var schema := {"title": TITLE, "type": "object", "properties": {"sound": {"type": "string", "enum": shortlist + ["none"]}}, "required": ["sound"]}
	var messages := [{"role": "system", "content": ASK}, {"role": "user", "content": "Heard: %s\nSounds: %s" % [words, "; ".join(shortlist)]}]  # list-check: not content (a chat message's keys)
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
	var sound: Dictionary = sounds.filter(func(s: Dictionary) -> bool: return s["about"] == about)[0]
	var stream: AudioStream = load(str(sound["file"]))
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = sound.get("loop", true) == true
	elif stream is AudioStreamWAV and sound.get("loop", true) == true:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(stream as AudioStreamWAV).loop_end = int((stream as AudioStreamWAV).get_length() * (stream as AudioStreamWAV).mix_rate)
	var player := AudioStreamPlayer.new()
	player.name = "Sound_" + layer
	player.stream = stream
	player.volume_db = -60.0
	player.set_meta("layer", layer)
	add_child(player)
	player.play()
	_players[layer] = player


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
