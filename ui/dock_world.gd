extends Node3D
const DeckGun := preload("res://world/deck_gun.gd")

## A camera in the flight viewport. The hidden flight stage retains its mesh cache.
const STEEL := Color("242933")
const IRON := Color("141720")
const EDGE := Color("46515f")
const SAFETY := Color("b46b2b")
const ICE := Color("91e4ff")
const FIRE := Color("ff882f")
var camera := Camera3D.new()
var finish := preload("res://world/ship_finish.gd").new()
var vessel: MeshInstance3D
var stage
var yaw := .78
var elevation := .54
var zoom := 1.
var clock := 0.
var batches := {}
var jets: Array[MeshInstance3D] = []
var signature := []
var portrait := false
var focus := ""


func build(source) -> void:
	stage = source
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("090d14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b2bfd6")
	env.ambient_light_energy = .24
	env.fog_enabled = true
	env.fog_light_color = Color("293341")
	env.fog_density = .003
	camera.environment = env
	camera.fov = 36
	camera.far = 110
	add_child(camera)
	camera.make_current()
	_light(Vector3(-52, -38, 0), Color("ffe4c3"), 1.42, true)
	_light(Vector3(-19, 139, 0), Color("9dcaff"), 1.08, false)
	_platform()
	_hall()
	_batch()
	frame()


func _light(angles: Vector3, tint: Color, power: float, shadows: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_color = tint
	sun.light_energy = power
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 48
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


func _box(p: Vector3, extent: Vector3, color: Color, angle := 0., lit := false) -> void:
	var key := [color, lit]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP, angle).scaled_local(extent), p))


func _batch() -> void:
	# Repeated deck ribs, warning stripes and gantry details share one draw per finish.
	for key in batches:
		var mesh := BoxMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://ui/gantry.gdshader")
		mat.set_shader_parameter("enamel",key[0])
		mat.set_shader_parameter("lamp",key[1])
		mat.set_shader_parameter("grain",SectorArt.vapor())
		mesh.material = mat
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = batches[key].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, batches[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		if key[1]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	batches.clear()


func _drum(radius: float, y: float, height: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 96
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = .48
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position.y = y
	finish.plate(node, Color("b48b54"), 3.)
	add_child(node)


func _platform() -> void:
	_drum(8.3, -3.84, .48, STEEL)
	_drum(7.87, -3.55, .27, IRON)
	_drum(6.42, -3.36, .31, STEEL)
	_drum(5.15, -3.17, .25, IRON)
	_drum(3.55, -3., .25, STEEL)
	_drum(2.1, -2.58, .72, IRON)
	_drum(1.72, -2.15, .24, EDGE)
	for i in 96:
		var a := TAU * i / 96.
		var v := Vector3(sin(a), 0, cos(a))
		_box(v*8.12 + Vector3.DOWN*3.57, Vector3(.48,.08,.18), SAFETY if i%12 < 4 else EDGE, a)
		_box(v*7.14 + Vector3.DOWN*3.37, Vector3(.39,.11,1.2), STEEL if i%4 else IRON, a)
		_box(v*5.72 + Vector3.DOWN*3.18, Vector3(.31,.08,.98), IRON, a)
		_box(v*4.28 + Vector3.DOWN*3.02, Vector3(.23,.08,1.3), STEEL, a)
		if i%4 == 0:
			_box(v*6.36 + Vector3.DOWN*3.14, Vector3(.55,.07,.065), FIRE if i%12 else ICE, a, true)
		if i%12 != 0:
			continue
		# Hydraulic locking shoes and double rails.
		_box(v*5.25 + Vector3.DOWN*2.98, Vector3(1.14,.43,3.6), IRON, a)
		_box(v*4.75 + Vector3.DOWN*2.73, Vector3(.69,.25,2.4), STEEL, a)
		for side in [-1.,1.]:
			var offset: Vector3 = Vector3(v.z,0,-v.x) * side
			_box(v*5.6 + offset*.42 + Vector3.DOWN*2.72, Vector3(.105,.16,2.92), EDGE, a)
			_box(v*6.92 + offset*.32 + Vector3.DOWN*2.51, Vector3(.27,.38,.8), SAFETY, a)
			_box(v*4.8 + offset*.25 + Vector3.DOWN*2.59, Vector3(.06,.04,2.16), EDGE, a)
			for tooth in 5:
				_box(v*(5.5+.27*tooth) + offset*.51 + Vector3.DOWN*2.65, Vector3(.095,.11,.119), SAFETY, a)
		_box(v*6.92 + Vector3.DOWN*2.48, Vector3(.3,.3,.94), STEEL, a)
		finish.corona(self, v*6.9 + Vector3.DOWN*2.25, 2.65, FIRE)


func _hall() -> void:
	for x in range(-7,8):
		for z in range(-7,8):
			var p := Vector3(x*4,-4.36,z*4)
			_box(p, Vector3(3.95,.62,3.94), STEEL if posmod(x+z,3) else IRON)
			_box(p + Vector3(0,.32,-1.77), Vector3(3.6,.025,.065), EDGE)
			for j in 7:
				_box(p + Vector3(1.45,.32,j*.13-.65), Vector3(.7,.04,.075), IRON)
	for i in 12:
		var a := TAU*i/12.
		var v := Vector3(sin(a),0,cos(a))
		var t := Vector3(v.z,0,-v.x)
		_box(v*25 + Vector3.UP*4, Vector3(13.65,18,1.4), IRON, a)
		_box(v*23 + Vector3.UP*4, Vector3(1.5,17,3), STEEL, a)
		_box(v*21.47 + Vector3.UP*4, Vector3(.5,16,.16), IRON, a)
		for j in 10:
			_box(v*24.15 + Vector3.UP*(j*.63-3) + t*3.36, Vector3(4.42,.53,.44), STEEL, a)
		for h in [2.8,3.5,7.8]:
			_box(v*23.1 + Vector3.UP*h, Vector3(12.6,.28,1.1), STEEL, a)
		for s in [-1.,1.]:
			# Inspection walkways, conduit runs and recessed service bays.
			for j in 3:
				_box(v*21.97 + t*s*(1.31+j*.23) + Vector3.UP*2.,Vector3(.15,12.,.16),EDGE,a)
			for j in 6:
				var window: Vector3 = v*23.76 + t*s*(2.29+j*.69) + Vector3.UP*1.29
				_box(window,Vector3(.67,1.05,.41),IRON,a)
				if (j+i)%4 != 0:
					_box(window-v*.23,Vector3(.5,.46,.052),FIRE if i%3 == 1 else ICE,a,true)
			for j in 2:
				_box(v*22.47 + t*s*3.91 + Vector3.UP*(.19+j*.38),Vector3(4.17,.068,.09),SAFETY,a)
			for j in 7:
				_box(v*22.47 + t*s*(1.88+j*.68) + Vector3.UP*.13,Vector3(.07,1.,.07),EDGE,a)
			var pos: Vector3 = v*21.35 + t*s*1.02 + Vector3.UP*2.2
			_box(pos,Vector3(1.58,.25,.3), ICE,a,true)
			finish.corona(self,pos-v*.3,7.,ICE)
			_box(v*13. + t*s*2.12 + Vector3.DOWN*4.,Vector3(.1,.05,8.),SAFETY,a)
			for j in 9:
				_box(v*(j*.7+9.8) + t*s*1.88 + Vector3.DOWN*4.,Vector3(.31,.05,.3),EDGE,a+.38)
		var base := v*15. + Vector3.DOWN*3.4
		_box(base, Vector3(4.2,1.4,4.8), IRON, a)
		_box(base + Vector3.UP*.79, Vector3(3.92,.21,4.1), STEEL,a)
		for j in 6:
			_box(base + Vector3.UP*.96 + t*(j*.6-1.5), Vector3(.23,.19,3.88), EDGE,a)
		_box(base - v*2.45, Vector3(2.8,.14,.1), FIRE,a,true)
		finish.corona(self,base-v*2.6,4.,FIRE)


func preview(hull: String, shapes: Array, paint: String, engine: bool, modules := []) -> void:
	var key := [hull, shapes, paint, engine, modules]
	if signature == key:
		return
	signature = key
	if vessel:
		vessel.hide()
		vessel.queue_free()
	jets.clear()
	vessel = MeshInstance3D.new()
	vessel.mesh = stage.model(hull)
	add_child(vessel)
	var trim: Color = SectorSim.Penetration.LIVERY.get(paint, finish.ICE)
	finish.plate(vessel, trim, 1., paint != "")
	var box := vessel.mesh.get_aabb()
	for shape in shapes:
		var part := MeshInstance3D.new()
		part.mesh = stage.model(Silhouette.fitting_id(hull, shape))
		part.transform = Silhouette.mount(hull, shape)
		finish.plate(part, finish.AMBER if shape in ["coil","lance","sponson"] else trim, 1.6)
		for id in modules:
			if Game.defs.modules[id].shape == shape:
				part.name = id
				break
		vessel.add_child(part)
		box = box.merge(part.transform * part.mesh.get_aabb())
	if DeckGun.MOUNTS.has(hull):
		var gun := DeckGun.new()
		vessel.add_child(gun)
		gun.build(hull, trim)
	finish.equipment.mount(vessel,hull,modules)
	var scale_factor := minf(14.3 / maxf(box.size.x, box.size.z), 4.1 / box.size.y)
	vessel.scale = Vector3.ONE * scale_factor
	vessel.position = -box.get_center() * scale_factor
	for jet in Silhouette.exhaust_seats(hull, shapes):
		var at := Vector3(jet[0]-.42,0,jet[1])
		var glow := finish.corona(vessel,at,jet[2]*(14. if engine else 6.), ICE if engine else FIRE)
		if engine:
			glow.set_meta("diameter",glow.scale.x)
			jets.append(glow)


func frame() -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	portrait = aspect < 1.23
	# Widen the lens on narrow displays. Tilting the camera keeps the eye above
	# the deck even when the ship is framed over the portrait controls.
	var distance := 20.5
	var field := maxf(.316, .406 / maxf(.73, aspect - .87)) if not portrait else maxf(.57, .46/aspect)
	field *= zoom
	camera.fov = rad_to_deg(2.*atan(field))
	var target := Vector3.ZERO
	if not focus.is_empty() and vessel and vessel.has_node(focus):
		var part := vessel.get_node(focus) as MeshInstance3D
		var bounds := part.mesh.get_aabb()
		target = part.to_global(bounds.get_center())
		distance = bounds.size.length()*part.global_basis.get_scale().x*.87/maxf(.15,field/zoom)
		if portrait:
			distance *= 1.72
	camera.position = target + Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))*distance
	camera.look_at(target)
	if portrait:
		var height := maxf(1190.,686./aspect)
		camera.rotate_object_local(Vector3.RIGHT,-atan(field*746./height))
	else:
		camera.rotate_object_local(Vector3.RIGHT,-.028)


func _process(delta: float) -> void:
	clock += delta
	for jet in jets:
		jet.scale = Vector3.ONE * float(jet.get_meta("diameter")) * (1. + .08*sin(clock*13.))
