extends TextureRect

## Draw a single cached mesh into a private viewport only when the player
## changes the metal or rotates the inspection view.
const Parts := preload("res://surface/parts.gd")
const DARK := "18283d"
const EDGE := "9abbd4"
const BRASS := "c47a30"
const BLUE := "64d5ff30"
var cache := {}
var scene: SubViewport
var model: MeshInstance3D
var current := ""
var expanded := false
var yaw := .65
var pitch := .45
var finger := -1


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _build() -> void:
	scene = SubViewport.new()
	scene.own_world_3d = true
	scene.size = Vector2i(512,512)
	scene.transparent_bg = true
	scene.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(scene)
	texture = scene.get_texture()
	model = MeshInstance3D.new()
	scene.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.9
	camera.position.z = 8.
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c3dafa")
	camera.environment.ambient_light_energy = .54
	scene.add_child(camera)
	for pair in [[Vector3(-38,-34,0),"ffead8",1.85],[Vector3(-12,134,0),"81ccff",1.9],[Vector3(25,34,0),"ffe3dc",.48]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = pair[0]
		light.light_color = Color(pair[1])
		light.light_energy = pair[2]
		scene.add_child(light)


func display(id: String, frame: Rect2, large: bool) -> void:
	if not scene:
		_build()
	position = frame.position
	size = frame.size
	mouse_filter = Control.MOUSE_FILTER_STOP if large else Control.MOUSE_FILTER_IGNORE
	var changed := id!=current or large!=expanded or not visible
	show()
	if not changed:
		return
	expanded = large
	current = id
	finger = -1
	if not cache.has(id):
		var m := Parts.new(true)
		match id:
			"iron": _ore(m,true)
			"aluminum": _ore(m,false)
			"steel": _steel(m)
			"platinum": _platinum(m)
			"titanium": _rods(m)
		cache[id] = m.draft.commit()
	model.mesh = cache[id]
	yaw = -.65 if id!="titanium" else -1.05
	pitch = .52 if id!="platinum" else .67
	_orbit(Vector2.ZERO)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger==-1:
			finger = event.index
		elif not event.pressed and finger==event.index:
			finger = -1
	elif event is InputEventScreenDrag and event.index==finger:
		_orbit(event.relative)
	elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		_orbit(event.relative)
	accept_event()


func _orbit(delta: Vector2) -> void:
	yaw += delta.x*.012
	pitch = clampf(pitch+delta.y*.012,-1.45,1.45)
	model.basis = Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,yaw)
	model.position = -(model.basis*model.mesh.get_aabb().get_center())
	scene.render_target_update_mode = SubViewport.UPDATE_ONCE


static func _ore(m, iron: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 122 if iron else 508
	var stone := "4a2531" if iron else "283d54"
	var colors := ["e45a24","993128","ff8b39","602936"] if iron else ["d3ecf5","8299b8","95cada","536480"]
	m.rock(Vector3(0,-.53,0),Vector3(4.1,2.34,3.69),stone,Vector3(.09,.26,0))
	for i in 26:
		var a := TAU*i/26.
		var direction := Vector3(cos(a),0,sin(a))
		var pos := direction*rng.randf_range(1.08,1.78)
		pos.y = rng.randf_range(-.8,-.17)
		var rot := Vector3(rng.randf_range(-.55,.55),a,.55)
		m.rock(pos,Vector3(1.26,.91,1.08),stone if i%3 else colors[3],rot)
		if i%2==0:
			m.crystal(pos,Vector3(.42,.9,.42),colors[2],rot)
	for i in 21:
		var a := i*2.4
		var radius := sqrt(i/21.)*1.66
		var origin := Vector3(cos(a)*radius,-.46,sin(a)*radius)
		var spread := .14+radius*.31
		var rot := Vector3(spread*sin(a),0.,-spread*cos(a))
		var width := rng.randf_range(.72,1.14)
		var height := rng.randf_range(1.8,2.62)-radius*.52
		if iron:
			m.rock(origin+Vector3.UP*(height*.42),Vector3(width,height,width),colors[i%4],rot)
			m.crystal(origin,Vector3(width*.47,height*1.11,width*.46),colors[(i+1)%3],rot)
		else:
			m.crystal(origin,Vector3(width,height*1.13,width),colors[i%4],rot)
			m.crystal(origin*.91,Vector3(width*.56,height*.91,width*.6),colors[(i+2)%4],rot+Vector3(.21,.12,.37))


static func _steel(m) -> void:
	for i in 3:
		var center := Vector3(0,.98 if i==2 else 0.,[.72,-.72,0.][i])
		m.box(center,Vector3(4.3,.94,1.39),"657e93")
		m.box(center+Vector3.UP*.48,Vector3(4.04,.09,1.21),EDGE)
		for s in [-1.,1.]:
			m.box(center+Vector3(2.15*s,0,0),Vector3(.13,.67,1.08),DARK)
			m.box(center+Vector3(2.22*s,.03,0),Vector3(.05,.35,.86),"7899ac")
			m.box(center+Vector3(0,.02,.7*s),Vector3(2.35,.19,.05),DARK)
			m.box(center+Vector3(1.4*s,0,0),Vector3(.4,1.14,1.48),DARK)
			m.box(center+Vector3(1.4*s,0,0),Vector3(.23,1.18,1.52),BRASS)
		for j in 6:
			m.box(center+Vector3(-.86+j*.34,.54,0),Vector3(.15,.05,.74),DARK,Vector3(0,.28,0))


static func _platinum(m) -> void:
	for i in 3:
		var p := Vector3(0,.86 if i==2 else 0.,[.82,-.82,0.][i])
		m.box(p,Vector3(4.08,.68,1.61),"ae9ac4")
		m.box(p+Vector3.UP*.34,Vector3(3.87,.24,1.47),"f6e9ff")
		m.box(p+Vector3.UP*.47,Vector3(3.57,.08,1.29),"d9d3ee")
		for s in [-1.,1.]:
			m.box(p+Vector3(0,0,.81*s),Vector3(3.73,.12,.05),"785e91")
			for j in 3:
				m.box(p+Vector3((1.04+j*.19)*s,.52,0),Vector3(.088,.054,.87),"836a9e")
			m.box(p+Vector3(2.04*s,0,0),Vector3(.045,.23,1.14),"eee2fa")
		for j in 3:
			var width := .83-.24*j
			m.box(p+Vector3.UP*(.54+j*.05),Vector3(width,.076,width),["77539a","fbf6ff","ae8de7"][j],Vector3(0,.785,0))


static func _rods(m) -> void:
	for i in 7:
		var a := TAU*i/6.
		var p := Vector3(0,sin(a),cos(a)) if i<6 else Vector3.ZERO
		for j in 6:
			var r := j*TAU/6.
			m.box(p+Vector3(0,.394*cos(r),.394*sin(r)),Vector3(3.91,.13,.54),"305375" if j%2 else "1b3552",Vector3(r,0,0))
		for s in [-1.,1.]:
			var axis: Vector3 = Vector3.RIGHT*s
			m.pipe(p+axis*1.92,p+axis*2.,.94,EDGE)
			m.pipe(p+axis*2.,p+axis*2.03,.72,DARK)
			m.pipe(p+axis*2.03,p+axis*2.05,.53,BLUE)
			m.pipe(p+axis*2.05,p+axis*2.07,.35,"32516c")
	for s in [-1.,1.]:
		for j in 12:
			var a := j*TAU/12.
			var p := Vector3(s*1.34,cos(a)*1.49,sin(a)*1.49)
			m.box(p,Vector3(.42,.16,.85),DARK,Vector3(a,0,0))
			m.box(p,Vector3(.27,.23,.83),EDGE,Vector3(a,0,0))
