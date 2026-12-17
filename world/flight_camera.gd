extends Camera3D

## The external eyes from the published helm (d4c03ff, world/overhead.gd).
## Ashen Reach uses +Z for increasing simulation Y, so orbit zero faces -Z.
const MODES := ["orbit", "chase", "tactical"]
const CRUISE_HEIGHT := 920.0
const BACK := 0.62
const PITCH := 0.74
const CHASE_PITCH := 0.36
var mode := "orbit"
var yaw := 0.0
var pitch := PITCH
var chase_yaw := 0.0


func _ready() -> void:
	fov = 50.0
	near = 2.0
	far = 280000.0
	current = true


static func world(pos: Vector2, height := 0.0) -> Vector3:
	return Vector3(pos.x, height, pos.y)


func reset(ship: Dictionary) -> void:
	mode = "orbit"
	yaw = 0
	pitch = PITCH
	chase_yaw = -PI * 0.5 - float(ship.rot)


func cycle() -> void:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]


func orbit(motion: Vector2) -> void:
	if mode == "chase":
		yaw = chase_yaw
		pitch = CHASE_PITCH
	mode = "orbit"
	yaw = wrapf(yaw - motion.x * 0.0075, -PI, PI)
	pitch = clampf(pitch + motion.y * 0.006, 0.2, 1.48)


func follow(ship: Dictionary, zoom: float, delta: float) -> void:
	var forward := Vector2.from_angle(ship.rot)
	var heading := atan2(-forward.x, -forward.y)
	chase_yaw = lerp_angle(chase_yaw, heading, 1.0 - exp(-3.0 * delta))
	var target := world(ship.pos)
	var height := CRUISE_HEIGHT / zoom
	var span := height * sqrt(1.0 + BACK * BACK)
	var angle := yaw
	var tilt := pitch
	var reach := span * 0.26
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
			target += world(forward) * reach * 0.35
		elif mode == "tactical":
			angle = 0.0
			tilt = atan2(1.0, BACK)
			reach = span
			var speed: float = ship.vel.length()
			target += world(forward) * clampf(72.0 + speed * 0.2, 90, 340) / zoom
		tilt = lerpf(tilt, atan2(1.0, BACK), chart)
		reach = lerpf(reach, span, chart)
	var offset := Vector3(sin(angle) * cos(tilt), sin(tilt), cos(angle) * cos(tilt))
	look_at_from_position(target + offset * reach, target, Vector3.UP)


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
