extends Node

var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var clips: Dictionary = {}
var ready_audio := false
var drive: AudioStreamPlayer
var rupture: AudioStreamPlayer
var mix_rng := RandomNumberGenerator.new()
const LEVELS := {"gun": -9.0, "enemy_gun": -13.0, "hit": -11.0, "arc": -4.0,
	"broadside": -5.0, "starfall": -5.0, "destroyed": -3.0}
const PITCH := {"gun": .91, "enemy_gun": .74, "hit": 1.32, "broadside": .87, "starfall": 1.15}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	drive = AudioStreamPlayer.new()
	rupture = AudioStreamPlayer.new()
	drive.stream = preload("res://audio/drive.ogg")
	drive.volume_db = -60.0
	add_child(drive)
	add_child(rupture)
	for i in 10:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -10.0
		add_child(voice)
		voices.append(voice)
	clips = {
		"gun": preload("res://audio/cannon.ogg"),
		"launch": _tone(420.0, 0.12, 0.3, 0.8),
		"dock": _tone(540.0, 0.1, 0.28, 1.0),
		"hit": preload("res://audio/impact.ogg"),
		"hail": _tone(660.0, 0.22, 0.25, 0.6),
		"extract": _tone(280.0, 0.16, 0.3, 0.7),
		"scan_done": _tone(740.0, 0.18, 0.28, 0.5),
		"install": _tone(190.0, 0.2, 0.4, 0.6),
		"destroyed": preload("res://audio/rupture.ogg"),
		"enemy_gun": preload("res://audio/cannon.ogg"),
		"save": _tone(360.0, 0.12, 0.22, 0.9),
		"plasma": _plasma(),
		"arc": preload("res://audio/arc.ogg"),
		"broadside": preload("res://audio/salvo.ogg"),
		"starfall": preload("res://audio/salvo.ogg"),
		"incoming": _sweep(820, 490, 0.4, 0.0),
		"intercept": _sweep(510, 52, 0.19, 0.42),
		"aegis": _sweep(180, 740, 0.36, 0.02),
		"seeker": _sweep(300, 1180, 0.5, 0.38),
		"flak": _sweep(240, 70, 0.3, 0.82),
		"lance_charge": _sweep(90, 640, 1.5, 0.05),
		"lance_fire": _sweep(1900, 60, 0.6, 0.3),
		"screen_down": _sweep(980, 120, 0.42, 0.2),
		"cruise": _sweep(60, 420, 1.3, 0.3),
		"order": _tone(980.0, 0.06, 0.2, 1.4),
		"ui": _tone(720.0, 0.05, 0.18, 1.4),
		"boost": _sweep(76, 175, 0.65, 0.68),
	}
	ready_audio = true


func engine(power: float, dt: float) -> void:
	if not ready_audio:
		return
	if power <= 0.0:
		drive.stop()
		drive.volume_db = -60.0
		return
	if not drive.playing:
		drive.play()
	var blend := 1.0 - exp(-5.0 * dt)
	drive.pitch_scale = lerpf(drive.pitch_scale, .76 + .52 * power, blend)
	drive.volume_db = lerpf(drive.volume_db, -28.0 + 18.0 * power, blend)


func play(kind: String) -> void:
	if not ready_audio:
		return
	if not clips.has(kind):
		return
	# Reserve the long explosion tail so rapid impacts cannot steal its voice.
	var voice := rupture
	if kind != "destroyed":
		voice = voices[next_voice]
		next_voice = (next_voice + 1) % voices.size()
	voice.volume_db = LEVELS.get(kind, -10.0)
	voice.pitch_scale = PITCH.get(kind, 1.0) * mix_rng.randf_range(.94, 1.06) if LEVELS.has(kind) else 1.0
	voice.stream = clips[kind]
	voice.play()


func _sweep(start: float, end: float, duration: float, noise: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var count := int(duration * wav.mix_rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var rumble := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start)
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(start, end, t) / wav.mix_rate
		rumble = lerpf(rumble, rng.randf_range(-1, 1), .28)
		var sample := lerpf(sin(phase) + 0.3 * sin(phase * 1.51), 2.0 * rumble, noise)
		bytes.encode_s16(i * 2, int(sample * 9000 * smoothstep(0, .04, t) * (1.0 - t)))
	wav.data = bytes
	return wav


func _plasma() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.32
	var count := int(rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in count:
		var env := pow(1.0 - float(i) / float(count), 0.65)
		var sample := (sin(p1) * 0.2 + sin(p2) * 0.1 + sin(p3) * 0.05) * env
		var iv := int(clampf(sample * 32767.0, -32767.0, 32767.0))
		bytes[i * 2] = iv & 255
		bytes[i * 2 + 1] = (iv >> 8) & 255
		p1 += TAU * 92.0 / float(rate)
		p2 += TAU * 246.0 / float(rate)
		p3 += TAU * 680.0 / float(rate)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav


func _tone(freq: float, duration: float, volume: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var step := TAU * freq / float(rate)
	for i in count:
		var env := pow(1.0 - float(i) / float(count), decay)
		var sample := sin(phase) * volume * env
		var iv := int(clampf(sample * 32767.0, -32767.0, 32767.0))
		bytes[i * 2] = iv & 255
		bytes[i * 2 + 1] = (iv >> 8) & 255
		phase += step
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
