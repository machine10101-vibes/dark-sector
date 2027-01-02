extends SubViewport

## Planet-local camera frame. Columns are screen right, screen up and
## the surface normal under the reticle. Rotations cross both poles freely.
const Atlas := preload("res://surface/atlas.gd")
const Relief := preload("res://ui/planet_relief.gd")
const NEAR := 1500.
const MIN_SPAN := 12.
var camera := Camera3D.new()
var relief := Relief.new()
var globe: MeshInstance3D
var ring: MeshInstance3D
var atlas: Atlas
var axes := Basis.IDENTITY
var span := 0.
var full := 0.
var pixels := Vector2.ONE
var active := false
var changed := true
var stars := SectorArt.texture("reach")


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	handle_input_locally = false
	disable_3d = false
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfddff")
	env.ambient_light_energy = .49
	camera.environment = env
	add_child(camera)
	add_child(relief)


func inspect(body: Dictionary) -> void:
	if is_instance_valid(globe):
		globe.hide()
		globe.queue_free()
	ring = null
	relief._clear_cover()
	var site := str(body.id) if body.id in Atlas.WORLDS else str(body.get("style","cinder"))
	if not site in Atlas.WORLDS:
		site = "cinder"
	atlas = Atlas.new({"id":site,"radius_km":body.get("radius_km",maxf(1.,body.radius/1000.))})
	var sun := Vector3(-.54,.41,.76).normalized()
	globe = SectorArt.globe(1000.)
	SectorArt.light_globe(globe,site,sun)
	globe.material_override.set_shader_parameter("survey_radius",atlas.radius)
	add_child(globe)
	if body.get("ring",false):
		ring = SectorArt.orbit_band(Vector3(-.17,1.,.26),sun,false)
		globe.add_child(ring)
		ring.scale = Vector3.ONE*1000.
	axes = Basis.IDENTITY
	full = atlas.radius*(3.15 if ring else 2.65)
	span = full
	active = true
	changed = true
	relief.hide()


func stop() -> void:
	active = false
	render_target_update_mode = UPDATE_DISABLED
	relief._clear_cover()


func pin() -> Vector2:
	var n := normal()
	return Vector2(rad_to_deg(atan2(n.x,n.z)),rad_to_deg(atan2(n.y,Vector2(n.x,n.z).length())))


func normal() -> Vector3:
	return relief.atlas.point(relief.offset).normalized() if span <= NEAR else axes.z


func _rotate_to(n: Vector3) -> void:
	var axis := axes.z.cross(n)
	if axis.length_squared() > 1e-18:
		axes = (Basis(axis.normalized(),atan2(axis.length(),axes.z.dot(n)))*axes).orthonormalized()


func _frame() -> void:
	if span <= NEAR:
		_rotate_to(normal())
		relief.begin(atlas,axes)


func north_up() -> void:
	var n := normal()
	var east := Vector3.UP.cross(n)
	if east.length_squared() < 1e-10:
		east = Vector3.RIGHT
	east = east.normalized()
	axes = Basis(east,n.cross(east).normalized(),n)
	if span <= NEAR:
		relief.begin(atlas,axes)
	changed = true


func metres_per_pixel() -> float:
	return span/minf(pixels.x,pixels.y)


func _disc(delta: Vector2, extent: float) -> Vector3:
	var xy := Vector2(delta.x,-delta.y)*extent/(atlas.radius*minf(pixels.x,pixels.y))
	return Vector3(xy.x,xy.y,sqrt(maxf(0.,1.-xy.length_squared()))).normalized()


func _ground(delta: Vector2) -> Vector2:
	var d := delta*metres_per_pixel()
	d.y /= cos(relief.tilt)
	return d


func drag(previous: Vector2, at: Vector2) -> void:
	if span <= NEAR:
		relief.offset -= _ground(at-previous)
		if relief.offset.length() > 8000.:
			_frame()
	else:
		var a := previous-pixels*.5
		var b := at-pixels*.5
		var r := atlas.radius/metres_per_pixel()
		if maxf(a.length(),b.length()) < r*.985:
			# Keep the grabbed point under the cursor even near the limb.
			var from := _disc(b,span)
			var to := _disc(a,span)
			var axis := from.cross(to)
			if axis.length_squared() > 1e-18:
				axes = (axes*Basis(axis.normalized(),atan2(axis.length(),from.dot(to)))).orthonormalized()
		else:
			var d := (at-previous)/r
			axes = (axes*Basis(Vector3.UP,-d.x)*Basis(Vector3.RIGHT,-d.y)).orthonormalized()
	changed = true


func zoom(factor: float, anchor := Vector2.INF) -> void:
	var next := clampf(span*factor,MIN_SPAN,full)
	if next == span:
		return
	var delta := anchor-pixels*.5 if anchor.is_finite() else Vector2.ZERO
	if span <= NEAR:
		relief.offset += _ground(delta)*(1.-next/span)
		if next > NEAR:
			_rotate_to(normal())
	else:
		var radius := atlas.radius/metres_per_pixel()
		if delta.length() < radius and delta.length()*next/span < radius:
			var old := _disc(delta,span)
			var new := _disc(delta,next)
			var axis := new.cross(old)
			if axis.length_squared() > 1e-18:
				axes = (axes*Basis(axis.normalized(),atan2(axis.length(),new.dot(old)))).orthonormalized()
		if next <= NEAR:
			relief.begin(atlas,axes)
	span = next
	changed = true


func select_point(at: Vector2) -> void:
	var delta := at-pixels*.5
	if span <= NEAR:
		var p := relief.offset+_ground(delta)
		# Resolve the ray against the inclined terrain, not a flat plane.
		var base := p.y
		for i in 5:
			p.y = base+(relief.height(p)-relief.target_height)*tan(relief.tilt)
		relief.offset = p
	elif delta.length()*metres_per_pixel() <= atlas.radius:
		_rotate_to(axes*_disc(delta,span))
	else:
		return
	changed = true


func toggle_distance() -> void:
	var close := minf(32.,54.*minf(pixels.x,pixels.y)/maxf(pixels.x,pixels.y))
	zoom((full if span <= NEAR else close)/span)


func refresh(area: Vector2) -> void:
	pixels = area
	# Bound the offscreen buffer on high-density phones. Redraw only on input.
	var target := Vector2i((area*minf(1.,1536./maxf(area.x,area.y))).round())
	if size != target:
		size = target
	var width := metres_per_pixel()*area.x
	globe.visible = span > NEAR
	relief.visible = not globe.visible
	if globe.visible:
		camera.basis = Basis.IDENTITY
		camera.position = Vector3(0,0,3100)
		camera.set_orthogonal(width/area.aspect()*1000./atlas.radius,1.,6200.)
		globe.basis = axes.transposed()
		var detail := 1.-smoothstep(.22,1.65,span/atlas.radius)
		globe.material_override.set_shader_parameter("survey_detail",detail)
		if ring:
			ring.visible = span > atlas.radius*1.8
			globe.material_override.set_shader_parameter("ring_axis", (axes.transposed()*ring.basis.y).normalized() if ring.visible else Vector3.ZERO)
	else:
		relief.refresh(camera,width,area.aspect())
	render_target_update_mode = UPDATE_ONCE
	changed = false
