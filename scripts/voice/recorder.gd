extends Node
# gdlint: disable=max-line-length
## The microphone: start() listens, stop() hands back what was said as a WAV file's bytes (16 kHz
## mono, 16-bit: what whisper wants). It reads the microphone directly (AudioServer's input frames,
## emptied every frame while listening), and the microphone's only open from start() to stop().
##
## Not AudioStreamMicrophone played into a bus with a capture effect: on this PC that came out
## chopped into pieces with blocks of silence between them (the stream running dry and padding with
## zeros), three times too long, and whisper heard no words in it.
##
## Needs audio input on (project.godot: audio/driver/enable_input). With no microphone (headless,
## the tests) it records nothing.

## What whisper listens at.
const RATE := 16000
## The longest a recording may be (push to talk held down and forgotten).
const MOST_SECONDS := 60.0

var _frames := PackedVector2Array()
var _listening := false


func is_listening() -> bool:
	return _listening


func start() -> void:
	_frames = PackedVector2Array()
	AudioServer.set_input_device_active(true)
	# Anything left over from before isn't part of this.
	var stale := AudioServer.get_input_frames_available()
	if stale > 0:
		AudioServer.get_input_frames(stale)
	_listening = true


## What was said since start(), as a WAV file's bytes; and the microphone's closed.
func stop() -> PackedByteArray:
	_take()
	AudioServer.set_input_device_active(false)
	_listening = false
	return wav(to_mono(_frames, AudioServer.get_input_mix_rate(), RATE), RATE)


## How long it's been listening, in seconds.
func seconds() -> float:
	return _frames.size() / AudioServer.get_input_mix_rate()


## How loud the loudest moment was (0 to 1): 0 means the microphone gave nothing.
func peak() -> float:
	var loudest := 0.0
	for frame in _frames:
		loudest = maxf(loudest, maxf(absf(frame.x), absf(frame.y)))
	return loudest


func _process(_delta: float) -> void:
	if _listening:
		_take()


func _take() -> void:
	var available := AudioServer.get_input_frames_available()
	if available > 0 and seconds() < MOST_SECONDS:
		_frames.append_array(AudioServer.get_input_frames(available))


## Stereo frames at one rate as mono samples at another: each output sample is the average of the
## frames it covers (enough to keep what's above 8 kHz from folding down into speech).
static func to_mono(frames: PackedVector2Array, from_rate: float, to_rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var step := from_rate / to_rate
	var count := int(frames.size() / step)
	out.resize(count)
	for i in count:
		var a := int(i * step)
		var b := maxi(a + 1, mini(int((i + 1) * step), frames.size()))
		var sum := 0.0
		for j in range(a, b):
			sum += frames[j].x + frames[j].y
		out[i] = sum / (2.0 * (b - a))
	return out


## Samples (-1 to 1) as a WAV file: 16-bit mono PCM at this rate.
static func wav(samples: PackedFloat32Array, rate: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var out := PackedByteArray()
	out.resize(44)
	out.encode_u32(0, 0x46464952)  # RIFF
	out.encode_u32(4, 36 + data.size())
	out.encode_u32(8, 0x45564157)  # WAVE
	out.encode_u32(12, 0x20746d66)  # "fmt "
	out.encode_u32(16, 16)
	out.encode_u16(20, 1)  # PCM
	out.encode_u16(22, 1)  # mono
	out.encode_u32(24, rate)
	out.encode_u32(28, rate * 2)
	out.encode_u16(32, 2)
	out.encode_u16(34, 16)
	out.encode_u32(36, 0x61746164)  # data
	out.encode_u32(40, data.size())
	out.append_array(data)
	return out
