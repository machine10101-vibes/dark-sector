extends Camera3D

## The external eyes from the published helm (d4c03ff, world/overhead.gd).
## Ashen Reach uses +Z for increasing simulation Y, so orbit zero faces -Z.
const MODES := ["orbit", "chase", "tactical"]
const CRUISE_HEIGHT := 920.0
const BACK := 0.62
const PITCH := 0.74
const CHASE_PITCH := 0.36
var deck := false
const ANGLES := [Vector2(-2.21,.77),Vector2(-.98,.49),Vector2(.92,.40),Vector2(-1.57,1.38)]
const SHOTS := ["Port","Starboard","Bow","Overhead"]
var deck_slot := 0
var deck_zoom := 1.
var desired: Vector2 = ANGLES[0]
var rig: Vector2 = ANGLES[0]
var mode := "orbit"
var yaw := 0.0
var pitch := PITCH
var chase_yaw := 0.0
var framing := Vector2.ZERO
var battle_span := 0.0
var mining_offset := Vector3.ZERO
var mining_distance := 0.
var cam_span := 300.0


func _ready() -> void:
	fov = 50.0
	near = 2.0
	far = 280000.0
	current = true


static func world(pos: Vector2, height := 0.0) -> Vector3:
	return Vector3(pos.x, height, pos.y)


func reset(ship: Dictionary) -> void:
	deck = false
	deck_slot = 0
	deck_zoom = 1.
	desired = ANGLES[0]
	rig = desired
	battle_span = 0.0
	mode = "orbit"
	yaw = 0
	pitch = PITCH
	chase_yaw = -PI * 0.5 - float(ship.rot)


func cycle() -> void:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]


func change_shot() -> void:
	deck_slot = (deck_slot+1)%ANGLES.size()
	desired = ANGLES[deck_slot]


func orbit(motion: Vector2) -> void:
	if deck:
		desired.x = wrapf(desired.x-motion.x*.0075,-PI,PI)
		desired.y = clampf(desired.y+motion.y*.006,.14,1.5)
		return
	if mode == "chase":
		yaw = chase_yaw
		pitch = CHASE_PITCH
	mode = "orbit"
	yaw = wrapf(yaw - motion.x * 0.0075, -PI, PI)
	pitch = clampf(pitch + motion.y * 0.006, 0.2, 1.48)


## Widen at cruise, and take a knock from anything that goes up close by.
## Both read the simulation, so a paused frame holds still.
func _feel(ship: Dictionary, delta: float) -> void:
	var sim = Game.sim
	var wide := 50.0
	if bool(sim.helm.cruise):
		wide = 64.0
	elif float(sim.salvo.boost) > 0.0:
		wide = 53.0
	fov = lerpf(fov, wide, 1.0 - exp(-3.2 * delta)) if delta > 0.0 else fov
	var knock := clampf(float(ship.get("hurt_cd", 0.0)) / 0.4, 0.0, 1.0) * 0.25
	for blast in sim.blasts:
		var age := float(blast.age)
		if age > 0.7:
			continue
		var near_by := 1.0 - clampf(ship.pos.distance_to(blast.pos) / 720.0, 0.0, 1.0)
		knock += near_by * near_by * clampf(float(blast.power) / 90.0, 0.05, 1.7) * pow(1.0 - age / 0.7, 2.0)
	knock = minf(knock, 1.5) * (0.0 if Game.paused else 1.0)
	var span := cam_span * 0.006 * knock
	h_offset = span * sin(sim.time * 71.0)
	v_offset = span * sin(sim.time * 57.0 + 1.3)


func follow(ship: Dictionary, zoom: float, delta: float) -> void:
	_feel(ship, delta)
	_aim(ship, zoom, delta)
	cam_span = global_position.distance_to(world(ship.pos))


func _aim(ship: Dictionary, zoom: float, delta: float) -> void:
	if deck:
		var aspect := get_viewport().get_visible_rect().size.aspect()
		var blend := 1. - exp(-6.*delta)
		rig.x = lerp_angle(rig.x,desired.x,blend)
		rig.y = lerpf(rig.y,desired.y,blend)
		var angle := -float(ship.rot) + rig.x
		var at := world(ship.pos,4.) + world(Vector2.from_angle(ship.rot) * 10.)
		var distance := 124. / (minf(aspect,1.) * deck_zoom)
		var offset := Vector3(sin(angle)*cos(rig.y),sin(rig.y),cos(angle)*cos(rig.y))
		look_at_from_position(at+offset*distance,at,Vector3.UP)
		return
	if Game.combat:
		_frame_battle(ship, zoom, delta)
		return
	battle_span = 0.0
	var forward := Vector2.from_angle(ship.rot)
	var heading := atan2(-forward.x, -forward.y)
	chase_yaw = lerp_angle(chase_yaw, heading, 1.0 - exp(-3.0 * delta))
	var target := world(ship.pos)
	var height := CRUISE_HEIGHT / zoom
	var span := height * sqrt(1.0 + BACK * BACK)
	var angle := yaw
	var tilt := pitch
	var reach := span * 0.23
	var chart := 1.0 - smoothstep(0.02, 0.28, zoom)
	if Game.view == "free":
		# Free orbit keeps the dragged yaw and pitch, and rises as the wheel pulls back
		# so the belts read as a chart instead of a strip of sky.
		angle = yaw
		tilt = lerpf(pitch, maxf(pitch, 1.22), chart)
		reach = lerpf(maxf(96.0, span * 0.2), span, chart)
	else:
		if mode == "chase":
			angle = chase_yaw
			tilt = CHASE_PITCH
			reach = maxf(112.0, span * 0.18)
			# Sit the keel clear of the instruments along the lower edge.
			target += world(forward) * reach * 0.35 + Vector3.DOWN * reach * 0.09
		elif mode == "tactical":
			angle = 0.0
			tilt = atan2(1.0, BACK)
			reach = span
			var speed: float = ship.vel.length()
			target += world(forward) * clampf(72.0 + speed * 0.2, 90, 340) / zoom
		tilt = lerpf(tilt, atan2(1.0, BACK), chart)
		reach = lerpf(reach, span, chart)
	# Widen the orbit just enough to see both ends of the beam on narrow screens.
	var shift := Vector3.ZERO
	var extra := 0.
	var view := get_viewport().get_visible_rect().size
	if Game.sim != null and Game.sim.gather.get("active",false) and mode == "orbit" and Game.view == "classic" and view.y > view.x:
		var ore := PlasmaHarvest.by_id(Game.sim, Game.sim.gather.target)
		if not ore.is_empty():
			shift = (world(ore.pos) - target) * .5
			var width := shift.length() + maxf(55., float(ore.size))
			extra = maxf(0., width * view.y / view.x / tan(deg_to_rad(fov * .5)) * 1.15 - reach)
	var k := 1. if delta <= 0. else 1. - exp(-5.*delta)
	mining_offset = mining_offset.lerp(shift,k)
	mining_distance = lerpf(mining_distance,extra,k)
	target += mining_offset
	reach += mining_distance
	var offset := Vector3(sin(angle) * cos(tilt), sin(tilt), cos(angle) * cos(tilt))
	look_at_from_position(target + offset * reach, target, Vector3.UP)


## Smooth the framing relative to the ship so a boost can't leave it off-screen.
func _frame_battle(ship: Dictionary, zoom: float, delta: float) -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var sim = Game.sim
	var relative := Vector2.ZERO
	var foe = sim.nearest_hostile(ship.pos, 1200.0)
	if sim.focus.get("kind") == "actor" and ship.pos.distance_to(sim.focus.pos) < 1200:
		relative = sim.focus.pos - ship.pos
	elif foe != null:
		relative = foe.pos - ship.pos
	# Fit the nearer hull with perspective foreshortening and room for the
	# instrument strip. Keep a fixed horizon so turning doesn't rotate aim.
	var portrait := 1.0 - smoothstep(0.6, 1.0, aspect)
	var tilt := lerpf(0.68, 0.82, portrait)
	var lead: Vector2 = relative * 0.46 + ship.vel.limit_length(160) * 0.10
	var depth := absf(relative.y)
	var near_margin := depth * 0.46 * cos(tilt)
	var width := (absf(relative.x) + 128.0) * 1.09 / aspect + near_margin
	var height := (depth * sin(tilt) + 108.0) * 1.25 + near_margin
	var span := maxf(238.0, maxf(width, height))
	var blend := 1.0 if battle_span == 0 else 1.0 - exp(-3.6 * delta)
	framing = framing.lerp(lead, blend)
	# Widen quickly for a dash, settle back slowly after a pass.
	var spring := 5.0 if span > battle_span else 2.0
	battle_span = span if battle_span == 0 else lerpf(battle_span, span, 1.0 - exp(-spring * delta))
	var distance := battle_span * 0.90 / clampf(zoom, 0.28, 1.45)
	var anchor := world(ship.pos + framing.limit_length(distance * minf(0.42, aspect * 0.39)))
	anchor.z += distance * (0.042 + 0.115 * portrait)
	look_at_from_position(anchor + Vector3(0, sin(tilt), cos(tilt)) * distance, anchor, Vector3.UP)


func pick(screen: Vector2, targets: Array) -> Vector2:
	# Raycast the visual volumes first: at low pitches the visible limb can be
	# far from the flight-plane intersection. Return the original sim centre.
	var eye := project_ray_origin(screen)
	var ray := project_ray_normal(screen)
	var best := far
	var selected := Vector2.INF
	for target in targets:
		var rel: Vector3 = eye - target.center
		var extent: Vector3 = target.extent
		var v := ray / extent
		var p := rel / extent
		var a := v.length_squared()
		var b := p.dot(v)
		var discriminant := b * b - a * (p.length_squared() - 1.0)
		if discriminant < 0 or b > 0:
			continue
		var distance := (-b - sqrt(discriminant)) / a
		if distance > 0 and distance < best:
			best = distance
			selected = target.pos
	if selected != Vector2.INF:
		return selected
	var hit = Plane(Vector3.UP, 0).intersects_ray(eye, ray)
	if hit == null:
		# Sky beyond the horizon is an empty click, not a point at the sun.
		return Vector2(far, far)
	return Vector2(hit.x, hit.z)
