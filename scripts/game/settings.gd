extends RefCounted
# gdlint: disable=max-line-length
## The player's options, kept between sessions in user://settings.cfg:
##   [voice] narration = "off", "push" (push to talk) or "always" (not yet: greyed out);
##           server, model = where whisper-server and its model are, if not where toolchain.md puts them.
##   [scene] spoken, make = the new game's storyteller speaking its reading, and things made from pictures;
##           storyteller_voice = the Kokoro voice it speaks in ("" for its own, bm_fable); storyteller_volume = how loud (1 as made, 0 silent, 2 twice);
##           sound_around, sound_ride, sound_music = each sound layer's level, the same way (scene_sound.gd).
##
##   var settings := Settings.load_from(); settings.set_value("voice", "narration", "off"); Settings.save_to(settings)

const VOICE := ["off", "push", "always"]
const DEFAULTS := {"voice": {"narration": "push"}, "scene": {"spoken": true, "make": true, "storyteller_voice": "", "storyteller_volume": 1.0, "sound_around": 1.0, "sound_ride": 1.0, "sound_music": 1.0, "quiet_behind": true}}  # list-check: not content (the options' names)

## Where they're kept ("": nowhere: tests).
static var path := "user://settings.cfg"


## The saved settings, with the defaults for anything not saved. They're saved back where they came
## from: loaded from "" (tests, --say, autoplay), never saved, so a test can't put the defaults over
## the player's options.
static func load_from(at: String = path) -> ConfigFile:
	var config := ConfigFile.new()
	config.set_meta("at", at)
	if at != "" and FileAccess.file_exists(at):
		config.load(at)
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			if not config.has_section_key(section, key):
				config.set_value(section, key, DEFAULTS[section][key])
	if not VOICE.has(str(config.get_value("voice", "narration"))):
		config.set_value("voice", "narration", DEFAULTS["voice"]["narration"])
	return config


## Saved where they were loaded from (at, if given).
static func save_to(config: ConfigFile, at := "") -> void:
	var to := at if at != "" else str(config.get_meta("at", ""))
	if to != "":
		config.save(to)
