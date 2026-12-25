extends Node

var voices: Array[AudioStreamPlayer2D] = []
var next_voice := 0
var clips: Dictionary = {}
var ready_audio := false
var drive: AudioStreamPlayer
var rupture: AudioStreamPlayer2D
var capacitor: AudioStreamPlayer
var turbine: AudioStreamPlayer2D
var compression := 0.
var cooldowns := {}
const GATES := {"hit":.047,"ricochet":.07,"enemy_gun":.055,"detonation":.085,"magazine":.18,"screen_hit":.075}
var mix_rng := RandomNumberGenerator.new()
const LEVELS := {"gun": -9.0, "enemy_gun": -13.0, "hit": -11.0, "arc": -4.0,
	"broadside": -5.0, "starfall": -5.0, "destroyed": -4.0, "flak": -6., "seeker": -6.,
	"torpedo": -7., "ricochet": -5., "screen_hit": -6., "detonation": -10., "magazine": -8.}
const PITCH := {"gun": .91, "enemy_gun": .74, "hit": 1.32, "broadside": .87, "starfall": 1.15, "torpedo": .84, "detonation": .76, "magazine": .58}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	drive = AudioStreamPlayer.new()
	rupture = AudioStreamPlayer2D.new()
	capacitor = AudioStreamPlayer.new()
	capacitor.stream = _capacitor()
	add_child(capacitor)
	turbine = AudioStreamPlayer2D.new()
	turbine.stream = _motor_loop()
	turbine.volume_db = -55.
	add_child(turbine)
	drive.stream = preload("res://audio/drive.ogg")
	drive.volume_db = -60.0
	add_child(drive)
	add_child(rupture)
	for i in 10:
		var voice := AudioStreamPlayer2D.new()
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
		"seeker": preload("res://audio/rocket.ogg"),
		"torpedo": preload("res://audio/rocket.ogg"),
		"flak": preload("res://audio/flak.ogg"),
		"ricochet": preload("res://audio/ricochet.ogg"),
		"magazine": preload("res://audio/flak.ogg"),
		"detonation": preload("res://audio/impact.ogg"),
		"screen_hit": _sweep(1260,330,.24,.14),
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


func quiet() -> void:
	if not ready_audio:
		return
	if capacitor.playing:
		capacitor.stop()
	if turbine.playing:
		turbine.stop()
	turbine.volume_db = -55.
	compression = 0.
	cooldowns.clear()


# Pan in camera space. Distance is relative to the pilot, never to zoom.
static func placement(offset: Vector2, right: Vector3, strength: float) -> Vector2:
	var distance := offset.length()
	var side := offset.dot(Vector2(right.x,right.z)) / maxf(90.,distance)
	var db := -minf(22., 10. * log(1. + distance / 290.)) - 5. * (1. - clampf(strength,0.,1.))
	return Vector2(clampf(side,-1.,1.),db)


# Keep one track for the nearest incoming motor, independent of the
# one-shot voice pool. Blend handoffs so pairs do not chatter in stereo.
func _approach(track: Dictionary, right: Vector3, dt: float) -> void:
	var blend := 1. - exp(-19.*dt)
	if track.is_empty() or track.distance > 520. or track.age < .08:
		if turbine.playing:
			turbine.volume_db = lerpf(turbine.volume_db,-60.,blend)
			if turbine.volume_db < -51.:
				turbine.stop()
		return
	var side := placement(track.gap,right,1.).x
	var size := get_viewport().get_visible_rect().size
	var target := size * Vector2(.5 + side*.39,.5)
	var shift := .96 + clampf(track.closing/600.,-.38,.51)
	var level := -10. - 27. * smoothstep(20.,520.,track.distance)
	turbine.max_distance = size.x*20.
	if not turbine.playing:
		turbine.position = target
		turbine.pitch_scale = shift
		turbine.play()
	turbine.position = turbine.position.lerp(target,blend)
	turbine.pitch_scale = lerpf(turbine.pitch_scale,shift,blend)
	turbine.volume_db = lerpf(turbine.volume_db,level-compression,blend)


func mix_combat(events: Array, origin: Vector2, right: Vector3, charge: float, dt: float, track := {}) -> void:
	if not ready_audio:
		return
	for key in cooldowns:
		cooldowns[key] = maxf(0.,cooldowns[key]-dt)
	compression *= exp(-5. * dt)
	_approach(track,right,dt)
	drive.volume_db -= minf(1.,dt * 5.) * compression
	if charge > 0.:
		capacitor.pitch_scale = .68 + 1.48 * charge
		capacitor.volume_db = -29. + 15. * charge
		if not capacitor.playing:
			capacitor.play()
	elif capacitor.playing:
		capacitor.stop()
	for event in events:
		if event is String:
			play(event)
		else:
			var mix := placement(event.pos-origin,right,event.strength)
			play(event.kind,mix.x,mix.y)


func play(kind: String, pan := 0., gain := 0.) -> void:
	if not ready_audio:
		return
	if not clips.has(kind) or cooldowns.get(kind,0.) > 0.:
		return
	if GATES.has(kind):
		cooldowns[kind] = GATES[kind]
	if kind in ["destroyed","arc","flak","broadside"]:
		compression = maxf(compression, 6. + gain * .3)
	elif kind in ["enemy_gun","hit","detonation"]:
		gain -= compression * .5
	# Reserve the long explosion tail so rapid impacts cannot steal its voice.
	var voice := rupture
	if kind != "destroyed":
		voice = voices[next_voice]
		next_voice = (next_voice + 1) % voices.size()
	var size := get_viewport().get_visible_rect().size
	voice.position = size * Vector2(.5 + pan*.36,.5)
	voice.max_distance = size.x * 20.
	voice.volume_db = float(LEVELS.get(kind, -10.0)) + gain
	voice.pitch_scale = PITCH.get(kind, 1.0) * mix_rng.randf_range(.94, 1.06) if LEVELS.has(kind) else 1.0
	voice.stream = clips[kind]
	voice.play()


func _motor_loop() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = wav.mix_rate
	var bytes := PackedByteArray()
	bytes.resize(wav.loop_end * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 382
	var hiss := 0.
	for i in wav.loop_end:
		var t := TAU * i / wav.mix_rate
		hiss = lerpf(hiss,rng.randf_range(-1.,1.),.48)
		var blade := sin(328.*t+sin(t*7.)) + .51*sin(665.*t+1.2*sin(t*5.))
		var motor := .7*sin(83.*t) + .28*blade + 1.6*hiss
		var edge := smoothstep(0.,120.,minf(i,wav.loop_end-1-i))
		bytes.encode_s16(i*2,int(motor*edge*(8600.+650.*sin(17.*t))))
	wav.data = bytes
	return wav


func _capacitor() -> AudioStreamWAV:
	# Integer partials keep the loop continuous as pitch tracks trigger travel.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = wav.mix_rate
	var bytes := PackedByteArray()
	bytes.resize(2 * wav.mix_rate)
	for i in wav.mix_rate:
		var t := TAU * i / wav.mix_rate
		var hum := sin(121.*t) + .45*sin(245.*t) + .21*sin(608.*t+sin(5.*t))
		bytes.encode_s16(2*i,int(hum * (7800. + 1300.*sin(8.*t))))
	wav.data = bytes
	return wav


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
