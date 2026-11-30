extends Node
## SFX: real gunshot sample + procedural fallbacks for other cues.

var muted := false
var _players: Array[AudioStreamPlayer] = []
var _gun_stream: AudioStream = null

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	if ResourceLoader.exists("res://audio/gunshot.wav"):
		_gun_stream = load("res://audio/gunshot.wav")


func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted


func _play_stream(stream: AudioStream, vol: float = 0.0) -> void:
	if muted or stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = vol
			p.play()
			return


func _play_tone(freq: float, dur: float, vol: float = -8.0, square: bool = false) -> void:
	if muted:
		return
	var sample_rate := 22050
	var n := int(sample_rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 4)
	for i in n:
		var t := float(i) / sample_rate
		var env := 1.0 - t / dur
		var s: float
		if square:
			s = 0.3 if sin(TAU * freq * t) > 0.0 else -0.3
		else:
			s = sin(TAU * freq * t) * 0.35
		s *= env * env
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 4, v)
		bytes.encode_s16(i * 4 + 2, v)
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = true
	stream.data = bytes
	_play_stream(stream, vol)


## High-quality synthesized gun report fallback (noise crack + boom).
func _synth_gunshot() -> void:
	if muted:
		return
	var sample_rate := 44100
	var dur := 0.5
	var n := int(sample_rate * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / sample_rate
		var noise := randf() * 2.0 - 1.0
		# one-pole LPF for body
		prev = prev * 0.92 + noise * 0.08
		var crack := 0.0
		if t < 0.012:
			crack = noise * (1.0 - t / 0.012) * 0.9
		var snap := 0.0
		if t < 0.04:
			snap = sin(TAU * 2200.0 * t) * exp(-t * 90.0) * 0.4
			snap += sin(TAU * 3400.0 * t) * exp(-t * 120.0) * 0.22
		var boom := sin(TAU * 95.0 * t) * exp(-t * 8.5) * 0.8
		boom += sin(TAU * 55.0 * t) * exp(-t * 5.5) * 0.5
		var roar := prev * exp(-t * 6.0) * 0.5
		var tail := noise * exp(-t * 3.2) * 0.1
		var s := tanh(crack + snap + boom + roar + tail)
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	stream.data = bytes
	_play_stream(stream, -2.0)


func shoot() -> void:
	if _gun_stream:
		_play_stream(_gun_stream, -1.5)
	else:
		_synth_gunshot()


func splash() -> void:
	_play_tone(280.0, 0.12, -9.0)


func clean() -> void:
	_play_tone(720.0, 0.1, -8.0)
	_play_tone(900.0, 0.12, -10.0)


func foot() -> void:
	_play_tone(90.0, 0.05, -16.0)


func human_step() -> void:
	_play_tone(70.0, 0.08, -12.0)


func alert() -> void:
	_play_tone(420.0, 0.1, -8.0, true)
	_play_tone(560.0, 0.12, -9.0, true)


func grab_whoosh() -> void:
	_play_tone(180.0, 0.15, -7.0)
	_play_tone(110.0, 0.2, -9.0, true)


func trap_snap() -> void:
	_play_tone(160.0, 0.08, -6.0, true)
	_play_tone(90.0, 0.16, -8.0)


func glue() -> void:
	_play_tone(140.0, 0.18, -9.0)


func hurt() -> void:
	_play_tone(150.0, 0.2, -6.0, true)


func place() -> void:
	_play_tone(220.0, 0.06, -11.0)


func holster() -> void:
	_play_tone(200.0, 0.05, -14.0)


func draw_gun() -> void:
	_play_tone(340.0, 0.06, -12.0)
