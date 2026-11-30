extends Node
## Procedural SFX via AudioStreamGenerator-free simple AudioStreamPlayer tones.
## Uses short generated WAV buffers for shoot/splash/etc.

var muted := false
var _players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	return muted


func _play_tone(freq: float, dur: float, vol: float = -8.0, square: bool = false) -> void:
	if muted:
		return
	var sample_rate := 22050
	var n := int(sample_rate * dur)
	var data := PackedVector2Array()
	data.resize(n)
	for i in n:
		var t := float(i) / sample_rate
		var env := 1.0 - t / dur
		var s: float
		if square:
			s = 0.3 if sin(TAU * freq * t) > 0.0 else -0.3
		else:
			s = sin(TAU * freq * t) * 0.35
		s *= env * env
		data[i] = Vector2(s, s)
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = true
	var bytes := PackedByteArray()
	bytes.resize(n * 4)
	for i in n:
		var v := int(clampf(data[i].x, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 4, v)
		bytes.encode_s16(i * 4 + 2, v)
	stream.data = bytes
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = vol
			p.play()
			return


func shoot() -> void:
	_play_tone(520.0, 0.07, -10.0, true)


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


func trap_snap() -> void:
	_play_tone(160.0, 0.08, -6.0, true)
	_play_tone(90.0, 0.16, -8.0)


func glue() -> void:
	_play_tone(140.0, 0.18, -9.0)


func hurt() -> void:
	_play_tone(150.0, 0.2, -6.0, true)


func place() -> void:
	_play_tone(220.0, 0.06, -11.0)
