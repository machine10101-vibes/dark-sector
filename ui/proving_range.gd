extends Control

signal sortie(settings: Dictionary)
signal back

const Model := preload("res://world/penetration.gd")
const ICE := Color("7be8ff")
const GOLD := Color("ffbc6c")
const DIM := Color("98b6c9")
const WHITE := Color("e9f7ff")
const HULLS := ["kestrel", "anvil", "vesper", "cutter"]
const VIEWS := ["Hull", "Systems", "Overlay"]
const NAMES := ["Main battery", "Broadside", "Starfall", "Arc lance", "Seeker", "Flak"]
const Finish := preload("res://world/ship_finish.gd")
const LOADOUT := ["","gun_sponson","coil_cannon","shard_lance"]
var fit := 0
var ship := "kestrel"
var aim := "Core"
var kit := "Stock"
var paint := "Frost"
var weapon := 3
var layer := 2
var probe := true
var bearing := 1.28
var yaw := -.54
var pitch := .89
var zoom := 1.
var camera := Camera3D.new()
var vp := SubViewport.new()
var target := MeshInstance3D.new()
var modules := Node3D.new()
var finish := Finish.new()
var ghost := ShaderMaterial.new()
var assembly := {}
var buttons := {}
var shot := {}
var center := Vector2.ZERO
var unit := 1.
var padding := 0.
var extent := Vector2.ZERO
var radius := 260.
var tall := false
var drag := ""
var finger := -2
var start := Vector2.ZERO
var pulse := 0.
var test_result := ""
var trace := Control.new()
var picture := TextureRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.size = Vector2i(840,840)
	add_child(vp)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.near = .01
	vp.add_child(camera)
	vp.add_child(target)
	vp.add_child(modules)
	ghost.shader = preload("res://world/citadel.gdshader")
	for angle in [Vector3(-48,-32,0),Vector3(-30,140,0)]:
		var sun := DirectionalLight3D.new()
		sun.light_color = Color("fff1de") if angle.y < 0 else Color("78bcff")
		sun.light_energy = 2.2
		vp.add_child(sun)
		sun.rotation_degrees = angle
	picture.texture = vp.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(picture)
	trace.mouse_filter = MOUSE_FILTER_IGNORE
	trace.draw.connect(_trace)
	add_child(trace)
	for key in Model.CENTERS:
		var bus := Node3D.new()
		modules.add_child(bus)
		bus.position.x = Model.CENTERS[key]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/scan_part.gdshader")
		mat.render_priority = 3
		assembly[key] = mat
		var part_id: String = {"Drive":"booster","Core":"claim_core","Sensors":"mast"}[key]
		var part := MeshInstance3D.new()
		part.mesh = _mesh(part_id)
		part.material_override = mat
		var bounds := part.mesh.get_aabb()
		part.scale = Vector3(.19,.152,.16) / bounds.size
		part.position = -bounds.get_center() * part.scale
		bus.add_child(part)
	_load_hull()
	resized.connect(_layout)
	_layout()


func _mesh(id: String) -> Mesh:
	var scene: PackedScene = load("res://world/models/" + id + ".glb")
	var obj := scene.instantiate()
	var mesh: Mesh = obj.find_children("*", "MeshInstance3D", true, false)[0].mesh
	obj.free()
	return mesh


func _load_hull() -> void:
	target.mesh = _mesh(ship)
	var bounds := target.mesh.get_aabb()
	target.scale = Vector3.ONE / bounds.size.x
	target.position = -Vector3(bounds.get_center().x, 0., 0.) / bounds.size.x
	_finish()


func _finish() -> void:
	ghost.set_shader_parameter("tint", Model.LIVERY[paint])
	finish.plate(target, Model.LIVERY[paint],1.,true)
	_refresh()


func _refresh() -> void:
	var power := float(Model.STRIKE[weapon])
	if weapon == 0:
		var parts := [] if fit == 0 else [LOADOUT[fit]]
		power = float(Fit.stats(Game.defs,{"class_id":"kestrel","modules":parts}).gun.damage)
	shot = Model.solve(ship, bearing, Model.ROUNDS[weapon], power, kit, aim)
	target.visible = layer != 1
	modules.visible = layer != 0
	target.material_override = ghost if layer == 2 else null
	for key in assembly:
		var tint: Color = GOLD if probe and shot.system == key and shot.module > 0 else Model.LIVERY[paint]
		assembly[key].set_shader_parameter("tint",tint)
	camera.size = 1.49 / zoom
	var eye := Vector3(sin(yaw) * cos(pitch),sin(pitch),cos(yaw) * cos(pitch))
	camera.look_at_from_position(eye * 3., Vector3.ZERO, Vector3.UP)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	trace.queue_redraw()


func _button(id: String, caption: String, rect: Rect2, action: Callable, active := false, ink := ICE) -> void:
	var button: Button = buttons.get(id)
	if button == null:
		button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_act.bind(action))
		button.add_theme_font_override("font", ThemeKit.CONSOLE)
		add_child(button)
		buttons[id] = button
	button.text = caption
	button.accessibility_name = caption
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0a1b2b").lerp(ink, .22 if active else .015)
	box.border_color = ink if active else Color("234456")
	box.set_border_width_all(1)
	box.border_width_left = 4 if active else 1
	box.corner_radius_bottom_right = 8
	button.add_theme_stylebox_override("normal",box)
	var hot := box.duplicate()
	hot.bg_color = box.bg_color.lightened(.15)
	for state in ["hover","pressed"]:
		button.add_theme_stylebox_override(state,hot)
	button.add_theme_color_override("font_color", ink if active else WHITE)
	button.add_theme_font_size_override("font_size",roundi(unit * (21 if tall else 18)))
	button.position = rect.position * unit
	button.size = rect.size * unit


func _act(action: Callable) -> void:
	test_result = ""
	action.call()
	if is_queued_for_deletion():
		return
	_refresh()
	_layout()


func _layout() -> void:
	if size.x < 1 or size.y < 1:
		return
	tall = size.aspect() < 1.28
	unit = minf(size.x / 760., size.y / 1250.) if tall else minf(size.x / 1280.,size.y / 720.)
	extent = size / unit
	padding = clampf((extent.y-1250.)*.5,0.,140.) if tall else 0.
	var origin := Vector2.UP*padding + (extent - (Vector2(760,1250) if tall else Vector2(1280,720))) * .5
	center = origin + (Vector2(380,374+padding*.4) if tall else Vector2(610,321))
	radius = 264. if tall else 248.
	picture.position = (center - Vector2.ONE * radius * 1.25) * unit
	picture.size = Vector2.ONE * radius * 2.5 * unit
	trace.size = size
	_button("back","‹  Menu",Rect2(origin + Vector2(24,18),Vector2(112,48)),func(): back.emit())
	for i in HULLS.size():
		var id: String = HULLS[i]
		var pos := Vector2(156+i*146,18) if tall else Vector2(333+i*157,18)
		_button(id,id.capitalize(),Rect2(origin+pos,Vector2(138 if tall else 148,48)),func(): ship = id; _load_hull(),id == ship)
	for i in NAMES.size():
		var pos := Vector2(24+(i%3)*240,730+padding+floori(i/3.)*(64+padding*.23)) if tall else Vector2(28,150+i*66)
		_button(NAMES[i],"%02d    %s" % [i+1,NAMES[i]],Rect2(origin+pos,Vector2(230 if tall else 216,55+padding*.23)),func(): weapon = i,weapon == i,GOLD)
	for i in VIEWS.size():
		var pos := Vector2(24+i*147,650+padding) if tall else Vector2(316+i*132,551)
		_button(VIEWS[i],VIEWS[i],Rect2(origin+pos,Vector2(138 if tall else 124,51)),func(): layer = i,i == layer)
	var yp: float = 650+padding if tall else 551.
	var xp := 466 if tall else 712
	_button("probe","Probe " + ("on" if probe else "off"),Rect2(origin+Vector2(xp,yp),Vector2(126,51)),func(): probe = not probe,probe,GOLD)
	for i in 2:
		_button(str(i),"−" if i == 0 else "+",Rect2(origin+Vector2(xp+134+54*i,yp),Vector2(48,51)),func(): zoom = clampf(zoom + (.12 if i else -.12),.62,1.34))
	var sys := origin + (Vector2(24,866+padding*1.5) if tall else Vector2(962,423))
	for i in 3:
		var key: String = Model.CENTERS.keys()[i]
		_button(key,key,Rect2(sys + Vector2((i%2)*162, floori(i/2.)*60) if tall else sys+Vector2(i*98,0),Vector2(154 if tall else 92,51)),func(): aim = key,aim == key)
	var foot := origin + (Vector2(24,1076+padding*2.) if tall else Vector2(28,636))
	_button("kit","Armor   /   "+kit,Rect2(foot, Vector2(229,58)),func(): kit = Model.KITS[(Model.KITS.find(kit)+1)%3],true)
	_button("paint","Livery   /   "+paint,Rect2(foot+Vector2(240,0),Vector2(223,58)),func(): paint = Model.LIVERY.keys()[(Model.LIVERY.keys().find(paint)+1)%3]; _finish(),true,Model.LIVERY[paint])
	var fitting := ["Stock","Sponson","Coil","Lance"]
	var fit_pos := origin + Vector2(364,78) if tall else foot + Vector2(474,0)
	_button("fit","Loadout   /   "+str(fitting[fit]),Rect2(fit_pos,Vector2(350 if tall else 219,58)),_cycle_fit,true)
	_button("fire","Test shot",Rect2(foot + (Vector2(482,0) if tall else Vector2(704,0)),Vector2(218,58)),_fire,false,GOLD)
	_button("launch","Launch trial   ›",Rect2(foot + (Vector2(0,72) if tall else Vector2(934,0)),Vector2(700 if tall else 289,58)),_launch,true,GOLD)
	queue_redraw()
	trace.queue_redraw()


func _cycle_fit() -> void:
	fit = (fit+1)%LOADOUT.size()
	weapon = 0


func restore(settings: Dictionary) -> void:
	ship = settings.ship
	aim = settings.aim
	kit = settings.kit
	paint = settings.paint
	bearing = settings.bearing
	weapon = Model.ROUNDS.find(settings.weapon)
	fit = LOADOUT.find(settings.fit)
	_load_hull()
	_layout()


func _fire() -> void:
	probe = true
	pulse = .65
	test_result = "Hull only"
	if shot.module > 0.:
		var left := maxi(0,ceili(Model.LIMIT[shot.system] - shot.module))
		test_result = str(shot.system)+"   /   "+ ("%d HP left" % left if left else "OFFLINE")


func _launch() -> void:
	sortie.emit({"ship":ship, "fit":LOADOUT[fit], "paint":paint, "kit":kit, "bearing":bearing, "aim":aim, "weapon":Model.ROUNDS[weapon]})


func _pos(v: Vector2) -> Vector2:
	return center + (camera.unproject_position(Vector3(v.x,0,v.y)) / Vector2(vp.size) - Vector2.ONE * .5) * radius * 2.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		var id: int = event.index if event is InputEventScreenTouch else -1
		if not event.pressed:
			if id == finger:
				finger = -2
				drag = ""
			return
		if event is InputEventMouseButton and event.button_index in [4,5]:
			zoom = clampf(zoom + (.1 if event.button_index == 4 else -.1),.62,1.34)
			_refresh()
			return
		if finger != -2:
			return
		finger = id
		start = event.position / unit
		drag = "orbit" if start.distance_to(center) < radius * .73 or (id == -1 and event.button_index != 1) else "probe"
		test_result = ""
		if drag == "probe":
			_probe_at(start)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var id: int = event.index if event is InputEventScreenDrag else -1
		if id != finger:
			return
		var p: Vector2 = event.position / unit
		test_result = ""
		if drag == "probe":
			_probe_at(p)
		else:
			yaw -= (p.x - start.x) * .008
			pitch = clampf(pitch+(p.y-start.y)*.007,.18,1.51)
			_refresh()
		start = p


func _probe_at(p: Vector2) -> void:
	var offset := p-center
	bearing = Vector2(offset.x,offset.y).angle() - yaw
	probe = true
	_refresh()
	if buttons.probe.text != "Probe on":
		_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	test_result = ""
	match event.keycode:
		KEY_ESCAPE, KEY_G: back.emit()
		KEY_P: probe = not probe
		KEY_LEFT: bearing -= .09
		KEY_RIGHT: bearing += .09
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: weapon = event.keycode - KEY_1
		KEY_SPACE: _fire()
		_: return
	get_viewport().set_input_as_handled()
	if not is_queued_for_deletion():
		_refresh()
		_layout()


func _process(dt: float) -> void:
	if pulse > 0.:
		pulse = maxf(0.,pulse-dt)
		trace.queue_redraw()


func _text(at: Vector2, value: String, px: int, ink := WHITE, title := false) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeKit.DISPLAY if title else ThemeKit.CONSOLE,(at*unit).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(unit*px),ink)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("040c16"))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
	for i in range(0, int(extent.x), 40):
		draw_line(Vector2(i,0),Vector2(i,extent.y),Color("11263655"))
	for i in range(0, int(extent.y), 40):
		draw_line(Vector2(0,i),Vector2(extent.x,i),Color("11263655"))
	for i in range(50,0,-1):
		draw_circle(center,i*8.,Color(ICE,.003))
	for i in 120:
		var a := i*TAU/120.
		var v := Vector2.from_angle(a)
		draw_line(center+v*radius,center+v*(radius-(12 if i%10==0 else 5)),Color(ICE,.65 if i%10==0 else .24),1.4,true)
	for r in [.52,.83,1.]:
		draw_arc(center,radius*r,0.,TAU,148,Color(ICE,.19),1.,true)
	var o := center - (Vector2(380,374+padding*.4) if tall else Vector2(610,321))
	if not tall:
		_text(o+Vector2(158,48),"PROVING RANGE",16,ICE,true)
		_text(o+Vector2(1004,47),"ASHEN REACH   /   SIMULATION",17,DIM)
		_text(o+Vector2(30,126),"01    /    ARMAMENT",18,ICE)
		_text(o+Vector2(30,574),"Kestrel   /   Single impact",17,DIM)
		_text(o+Vector2(30,598),"Full charge" if weapon == 3 else "Direct hit",16,DIM)
		draw_line(o+Vector2(28,618),o+Vector2(1251,618),Color("254552"))
	else:
		_text(o+Vector2(24,108),"PROVING RANGE",21,ICE,true)
	var read := o + (Vector2(370,852+padding*1.5) if tall else Vector2(964,100))
	var tint := GOLD if shot.module > 0 else ICE
	_text(read+Vector2(0,22),"02    /    "+ ("IMPACT ANALYSIS" if probe else "INSPECTION"),19,ICE)
	_text(read+Vector2(0,63),shot.result if probe else ship.to_upper(),22,tint,true)
	_text(read+Vector2(0,91),shot.face+"   /   "+shot.system if probe else "Probe disabled",19,WHITE)
	var data := [["INCIDENCE","%.1f°"%shot.angle],["ARMOR","%.1f mm"%shot.armor],["HULL","−%.1f HP"%shot.hull],["SYSTEM","−%.1f HP"%shot.module if shot.module>0. else "0 HP"]]
	for i in 4:
		var p := read + Vector2((i%2)*148,109+floori(i/2.)*(54 if tall else 78))
		draw_rect(Rect2(p,Vector2(140,50 if tall else 69)),Color("0d2233"))
		_text(p+Vector2(10,18),data[i][0],15,DIM)
		_text(p+Vector2(10,42 if tall else 54),data[i][1] if probe else "—",22,WHITE if i<2 else tint)
	if not tall:
		_text(read+Vector2(0,303),"03    /    AIM POINT",18,ICE)
		_text(read+Vector2(0,416),"On failure   /   "+aim,17,DIM)
		_text(read+Vector2(0,444),Model.EFFECT[aim],20,WHITE)
		_text(read+Vector2(0,494),"Drag ring to aim   ·   Ship to orbit",17,ICE)
		_text(read+Vector2(0,471),"Target thrust   /   %d%%" % roundi(Model.speed(kit)*100),17,DIM)
	else:
		_text(o+Vector2(24,1020+padding*1.5),Model.EFFECT[aim],21,WHITE)
		_text(o+Vector2(24,1050+padding*1.5),"Drag ring to aim   ·   Ship to orbit",19,ICE)


func _trace() -> void:
	if not probe:
		return
	trace.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
	if not test_result.is_empty():
		var origin := center + Vector2(-122,-201)
		trace.draw_rect(Rect2(origin,Vector2(244,40)),Color("081522f1"))
		trace.draw_string(ThemeKit.CONSOLE,origin+Vector2(0,27),test_result.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,244,20,GOLD)
	var handle := center+Vector2.from_angle(bearing+yaw)*radius
	var entry := _pos(shot.entry)
	var end := _pos(shot.stop)
	var tint := GOLD if shot.module > 0 else ICE
	trace.draw_dashed_line(handle,entry,Color(GOLD,.78),2.,7.)
	trace.draw_line(entry,end,GOLD,3.,true)
	trace.draw_circle(handle,17.,Color("342318"))
	trace.draw_arc(handle,16.,0,TAU,40,GOLD,2.,true)
	trace.draw_circle(handle,6.,GOLD)
	for r in [9.,16.]:
		trace.draw_arc(end,r,.38,5.96,36,tint,1.6,true)
	if pulse > 0:
		var phase := 1. - pulse / .65
		var at := handle.lerp(entry,clampf(phase*2.,0.,1.)) if phase < .5 else entry.lerp(end,minf((phase-.5)*5.,1.))
		if phase > .7:
			trace.draw_arc(end, (phase-.7)*145.,0,TAU,48, Color(GOLD, (1.-phase)*3.), 3.,true)
		trace.draw_circle(at,12., Color(GOLD,.26))
		trace.draw_circle(at,4., WHITE)
