extends Control

signal sortie(settings: Dictionary)
signal back
signal cue(kind: String)

const Art := preload("res://ui/fire_instruments.gd")
const Fire := preload("res://world/fire_control.gd")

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
const Modules := preload("res://world/range_modules.gd")
const ORDER := ["Sensors","Drive","Core"]
const SPENT := Color("8793ac")
const RANGES := [230.,360.,120.]
var range_index := 0
var inspecting := false
var comparing := false
var drilling := false
var stage := 0
var failed := false
var reason := ""
var history := []
var receipt := ""
var fit_damage := {}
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
var impact_sound := ""
var fired_path := {}
var test_result := ""
const BLOCK := Color("f47e70")
const CLEAR := Color("57e2c1")
const SAMPLES := 180
var sectors := PackedColorArray()
var sector_key := []
var dummy := {}
var hits := 0
var charge := 1.
var power := 0.
var tap_origin := Vector2.ZERO
var can_pick := false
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
		var part := MeshInstance3D.new()
		part.mesh = Modules.build(key)
		part.material_override = mat
		var bounds := part.mesh.get_aabb()
		part.scale = Vector3.ONE * .188 / bounds.size[bounds.size.max_axis_index()]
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
	for child in target.get_children():
		target.remove_child(child)
		child.queue_free()
	target.mesh = _mesh(ship)
	finish.engine_detail(target,ship,[])
	var bounds := target.mesh.get_aabb()
	ghost.set_shader_parameter("hull_scale",1./bounds.size.x)
	target.scale = Vector3.ONE / bounds.size.x
	target.position = -Vector3(bounds.get_center().x, 0., 0.) / bounds.size.x
	_finish()


func _finish() -> void:
	ghost.set_shader_parameter("tint", Model.LIVERY[paint])
	_refresh()


func _reset_target() -> void:
	var hp := float(Game.defs.ships[ship].hp)
	dummy = {"class_id":ship, "plating":kit, "max_hp":hp, "hp":hp, "trauma":{}}
	hits = 0
	history.clear()
	receipt = ""
	stage = 0
	failed = false
	reason = ""
	if drilling:
		aim = ORDER[0]
	pulse = 0.
	test_result = ""


func _refresh() -> void:
	finish.plate(target, Model.LIVERY[paint],1.,true,kit)
	if dummy.get("class_id") != ship or dummy.get("plating") != kit:
		_reset_target()
	power = _power(weapon)
	shot = Model.solve(ship, bearing, Model.ROUNDS[weapon], power, kit, aim)
	var signature := [ship, kit, aim, weapon, power]
	for key in Model.CENTERS:
		signature.append(Model.disabled(dummy,key))
	if sector_key != signature:
		sector_key = signature
		sectors.clear()
		for i in SAMPLES:
			var s := Model.solve(ship,(i+.5)*TAU/SAMPLES,Model.ROUNDS[weapon],power,kit,aim)
			sectors.append(_color(s))
	target.visible = layer != 1 and not inspecting
	for detail in target.get_children():
		detail.visible = layer == 0
	modules.visible = layer != 0 or inspecting
	for i in modules.get_child_count():
		modules.get_child(i).visible = not inspecting or Model.CENTERS.keys()[i] == aim
	target.material_override = ghost if layer == 2 else null
	for key in assembly:
		var tint: Color = GOLD if probe and shot.system == key and shot.module > 0 else Model.LIVERY[paint]
		if Model.disabled(dummy,key):
			tint = BLOCK
		assembly[key].set_shader_parameter("tint",tint)
		assembly[key].set_shader_parameter("integrity",1.-float(dummy.trauma.get(key,0.))/float(Model.LIMIT[key]))
	camera.size = (.395 if inspecting else 1.49) / zoom
	var eye := Vector3(sin(yaw) * cos(pitch),sin(pitch),cos(yaw) * cos(pitch))
	var focus := Vector3.RIGHT * float(Model.CENTERS[aim]) if inspecting else Vector3.ZERO
	camera.look_at_from_position(focus + eye * 3., focus, Vector3.UP)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	trace.queue_redraw()


func _button(id: String, caption: String, rect: Rect2, action: Callable, active := false, ink := ICE) -> void:
	var button: Button = buttons.get(id)
	if button == null:
		button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.draw.connect(_button_art.bind(button,id))
		button.pressed.connect(_act.bind(action))
		button.add_theme_font_override("font", ThemeKit.CONSOLE)
		add_child(button)
		buttons[id] = button
	var gun := NAMES.find(id)
	var hull := id in HULLS
	var launch := id == "launch"
	var decorated := hull or gun >= 0
	if gun >= 0:
		ink = Fire.COLORS[gun]
	var style_key := [caption,rect,active,ink,unit,tall]
	if button.get_meta("style_key",[]) == style_key:
		button.queue_redraw()
		return
	button.set_meta("style_key",style_key)
	button.set_meta("accent",ink)
	button.set_meta("selected",active)
	button.text = caption
	button.accessibility_name = caption
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0b1c2c").lerp(ink,.18 if active else .01)
	box.border_color = Color(ink,.83 if active else .23)
	box.set_border_width_all(maxi(1,roundi(unit)))
	box.corner_radius_top_left = roundi(9*unit)
	box.corner_radius_bottom_right = roundi(9*unit)
	if decorated:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.content_margin_left = (59. if hull else 58.)*unit
		box.border_width_left = maxi(1,roundi((4. if active else 1.)*unit))
	if launch:
		box.bg_color = GOLD
		box.border_color = Color("ffe2ac")
		box.shadow_color = Color(GOLD,.19)
		box.shadow_size = roundi(8.*unit)
	button.add_theme_stylebox_override("normal",box)
	var hot := box.duplicate()
	hot.bg_color = box.bg_color.lightened(.15)
	for state in ["hover","pressed"]:
		button.add_theme_stylebox_override(state,hot)
	var label := Color("131a20") if launch else (ink if active else WHITE)
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
		button.add_theme_color_override(state,label)
	button.add_theme_font_size_override("font_size",roundi(unit * (21 if tall else 18)))
	button.position = (rect.position*unit).round()
	button.size = (rect.size*unit).round()
	button.queue_redraw()


func _button_art(button: Button, id: String) -> void:
	var ink: Color = button.get_meta("accent",ICE)
	var active: bool = button.get_meta("selected",false)
	var wh := button.size/unit
	button.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
	var index := NAMES.find(id)
	if index >= 0:
		var hub := Vector2(29,wh.y*.5)
		button.draw_circle(hub,19.,Color("06121def"))
		button.draw_arc(hub,19.,-.76,4.82,32,Color(ink,.8 if active else .36),1.6,true)
		Art.icon(button,Model.ROUNDS[index],hub,ink)
		var estimate := _forecast(index)
		var width := wh.x - 69.
		var fill := minf(dummy.hp,estimate.hull)/32.
		button.draw_rect(Rect2(58,wh.y-7,width,3),Color(ink,.18))
		button.draw_rect(Rect2(58,wh.y-7,width*fill,3),ink)
		if probe:
			var estimate_text := "%.1f" % minf(estimate.hull,dummy.hp)
			button.draw_string(ThemeKit.CONSOLE,Vector2(wh.x-54,wh.y*.5+6),estimate_text,HORIZONTAL_ALIGNMENT_RIGHT,43,18,ink)
		if not tall:
			button.draw_circle(Vector2(12,12),9.,Color("071524"))
			button.draw_string(ThemeKit.CONSOLE,Vector2(8,17),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13,WHITE)
		if active:
			button.draw_circle(Vector2(wh.x-10,10),3.,ink)
	elif id in HULLS:
		Art.hull(button,id,Rect2(9,wh.y*.5-16,43,32))
	elif id == "launch":
		for side in [-1.,1.]:
			var x: float = wh.x*.5+side*(104. if not tall else 129.)
			for j in 3:
				button.draw_line(Vector2(x+j*6-4,wh.y*.5+6),Vector2(x+j*6+2,wh.y*.5-6),Color("73451c"),2.,true)
	elif id in Model.CENTERS:
		var left := float(Model.LIMIT[id])-float(dummy.trauma.get(id,0.))
		var loss := minf(left,shot.module) if probe and id==shot.system and dummy.hp>0 else 0.
		var step := (wh.x-14.)/8.
		for i in 8:
			var bar := Rect2(8+i*step,wh.y-10,step-2,5)
			button.draw_rect(bar,Color(ink,.18))
			bar.size.x = (step-2)*clampf(left*8./Model.LIMIT[id]-i,0.,1.)
			button.draw_rect(bar,GOLD)
			bar.size.x = (step-2)*clampf((left-loss)*8./Model.LIMIT[id]-i,0.,1.)
			button.draw_rect(bar,ink)
	button.draw_set_transform(Vector2.ZERO)


func _act(action: Callable) -> void:
	test_result = ""
	pulse = 0.
	action.call()
	if is_queued_for_deletion():
		return
	_refresh()
	_layout()


func _layout() -> void:
	if size.x < 1 or size.y < 1:
		return
	tall = size.aspect() < 1.28
	unit = minf(size.x / 760., size.y / 1372.) if tall else minf(size.x / 1280.,size.y / 720.)
	extent = size / unit
	padding = clampf((extent.y-1356.)*.5,0.,140.) if tall else 0.
	var origin := Vector2.UP*padding + (extent - (Vector2(760,1356) if tall else Vector2(1280,720))) * .5
	center = origin + (Vector2(380,418+padding*.52) if tall else Vector2(610,309))
	radius = 207.+padding*.19 if tall else 223.
	picture.position = (center - Vector2.ONE * radius * 1.32) * unit
	picture.size = Vector2.ONE * radius * 2.64 * unit
	trace.size = size
	var tools := ["best","flip","compare","undo","drill"]
	var names := ["Best aim","Flip 180°","Compare","Undo","End drill" if drilling else "Drill"]
	for i in tools.size():
		var pos := Vector2(24+i*144,146) if tall else Vector2(270 if i < 3 else 841,185+(i%3)*60)
		var active := (i == 2 and comparing) or (i == 4 and drilling)
		_button(tools[i],names[i],Rect2(origin+pos,Vector2(136 if tall else 96,50)),_tool.bind(i),active,GOLD if i == 4 else ICE)
		buttons[tools[i]].disabled = (i == 3 and history.is_empty()) or (i == 0 and (dummy.hp <= 0. or Model.disabled(dummy,aim)))
	_button("back","‹  Menu",Rect2(origin + Vector2(24,18),Vector2(112,48)),func(): back.emit())
	for i in HULLS.size():
		var id: String = HULLS[i]
		var pos := Vector2(156+i*146,18) if tall else Vector2(333+i*157,18)
		_button(id,id.capitalize(),Rect2(origin+pos,Vector2(138 if tall else 148,48)),func(): ship = id; _load_hull(),id == ship)
	var extra := ["tune","burst","distance","inspect","patch"]
	var titles := ["Tune Arc","Burst ×3","%d m" % RANGES[range_index],"Exit lens" if inspecting else "Inspect","Repair"]
	for i in extra.size():
		var at := Vector2(270,365+i*60) if i < 2 else Vector2(841,305+(i-2)*60)
		if tall:
			at = Vector2(24+144*i,717+padding)
		_button(extra[i],titles[i],Rect2(origin+at,Vector2(136 if tall else 96,50)),_extra.bind(i),i==3 and inspecting,GOLD if i<2 else ICE)
	var dead: bool = dummy.hp <= 0.
	buttons.burst.disabled = drilling or dead
	buttons.patch.disabled = dead or drilling or dummy.trauma.get(aim,0.) <= 0.
	buttons.tune.disabled = dead or Model.disabled(dummy,aim) or _finished()
	buttons.distance.tooltip_text = "Cycle starting distance for the trial and flak preview"
	buttons.tune.tooltip_text = "Find the lowest Arc setting that disables the aimed system"
	buttons.patch.tooltip_text = "Restore the selected system only"
	buttons.burst.tooltip_text = "Simulate three shots and undo them together"
	for i in NAMES.size():
		var pos := Vector2(24+(i%3)*240,792+padding+floori(i/3.)*(64+padding*.23)) if tall else Vector2(28,150+i*66)
		var caption: String = NAMES[i] if i != 3 else "Arc   /   %d%%" % roundi(charge*100.)
		_button(NAMES[i],caption,Rect2(origin+pos,Vector2(230 if tall else 216,55+padding*.23)),_select.bind(i),weapon == i,GOLD)
	var reset_at := origin + Vector2(186,988+padding*1.5) if tall else origin+Vector2(1028,18)
	_button("reset","Reset target",Rect2(reset_at,Vector2(154 if tall else 222,49)),_reset_target)
	for i in VIEWS.size():
		var pos := Vector2(24+i*147,650+padding) if tall else Vector2(304+i*130,551)
		_button(VIEWS[i],VIEWS[i],Rect2(origin+pos,Vector2(138 if tall else 124,51)),func(): layer = i; inspecting = false,i == layer and not inspecting)
	var yp: float = 650+padding if tall else 551.
	var xp := 466 if tall else 694
	_button("probe","Probe " + ("on" if probe else "off"),Rect2(origin+Vector2(xp,yp),Vector2(126,51)),func(): probe = not probe,probe,GOLD)
	for i in 2:
		_button(str(i),"−" if i == 0 else "+",Rect2(origin+Vector2(xp+134+54*i,yp),Vector2(48,51)),func(): zoom = clampf(zoom + (.12 if i else -.12),.62,1.34))
	var sys := origin + (Vector2(24,928+padding*1.5) if tall else Vector2(962,423))
	for i in 3:
		var key: String = Model.CENTERS.keys()[i]
		var remaining := float(Model.LIMIT[key]) - float(dummy.trauma.get(key,0.))
		var label := key+" "+str(ceili(remaining)) if remaining > 0. else key+" ×"
		_button(key,label,Rect2(sys + Vector2((i%2)*162, floori(i/2.)*60) if tall else sys+Vector2(i*98,0),Vector2(154 if tall else 92,51)),func(): aim = key,aim == key, BLOCK if remaining <= 0. else ICE)
	var foot := origin + (Vector2(24,1182+padding*2.) if tall else Vector2(28,636))
	_button("kit","Armor   /   "+kit,Rect2(foot, Vector2(229,58)),func(): kit = Model.KITS[(Model.KITS.find(kit)+1)%3],true)
	_button("paint","Livery   /   "+paint,Rect2(foot+Vector2(240,0),Vector2(223,58)),func(): paint = Model.LIVERY.keys()[(Model.LIVERY.keys().find(paint)+1)%3]; _finish(),true,Model.LIVERY[paint])
	var fitting := ["Stock","Sponson","Coil","Lance"]
	var fit_pos := origin + Vector2(364,78) if tall else foot + Vector2(474,0)
	_button("fit","Loadout   /   "+str(fitting[fit]),Rect2(fit_pos,Vector2(350 if tall else 219,58)),_cycle_fit,true)
	var verdict := "Test shot"
	if probe:
		verdict = "Fire   /   Hull only"
		if shot.module > 0. and not Model.disabled(dummy,shot.system):
			var remaining: float = Model.LIMIT[shot.system]-dummy.trauma.get(shot.system,0.)
			verdict = ("Disable " if shot.module >= remaining else "Hit ")+shot.system
		if shot.hull >= dummy.hp: verdict = "Destroy hull"
	_button("fire","Retry drill" if _finished() else ("New target" if dummy.hp <= 0. else verdict),Rect2(foot + (Vector2(482,0) if tall else Vector2(704,0)),Vector2(218,58)),_fire,true,_color(shot) if probe else ICE)
	_button("launch","Launch trial   ›",Rect2(foot + (Vector2(0,72) if tall else Vector2(934,0)),Vector2(700 if tall else 289,58)),_launch,true,GOLD)
	queue_redraw()
	trace.queue_redraw()


func _select(index: int) -> void:
	if index == 3 and weapon == 3:
		charge = 0. if charge >= 1. else charge+.25
	weapon = index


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
	charge = float(settings.get("charge",1.))
	yaw = float(settings.get("yaw",yaw))
	pitch = float(settings.get("pitch",pitch))
	zoom = float(settings.get("zoom",zoom))
	layer = int(settings.get("layer",layer))
	probe = settings.get("probe",true)
	drilling = settings.get("drilling",false)
	inspecting = settings.get("inspecting",false)
	range_index = maxi(0,RANGES.find(float(settings.get("range_m",230.))))
	if settings.has("bench"):
		_resume(settings.bench,false)
		history = settings.history.duplicate(true)
	else:
		_reset_target()
	_load_hull()
	_layout()


func _remember() -> void:
	if history.size() >= 32:
		history.pop_front()
	history.append(_snapshot())


func _extra(index: int) -> void:
	comparing = false
	match index:
		0:
			if dummy.hp <= 0 or Model.disabled(dummy,aim) or _finished():
				return
			var remaining: float = Model.LIMIT[aim]-dummy.trauma.get(aim,0.)
			for i in 5:
				var power_step := Model.arc_damage(i*.25)
				var prediction := Model.solve(ship,bearing,"arc",power_step,kit,aim)
				if prediction.system == aim and prediction.module >= remaining:
					weapon = 3
					charge = i*.25
					probe = true
					test_result = "Arc set to %d%%" % (25*i)
					return
			test_result = "Try Best aim"
			probe = true
		1:
			if drilling or dummy.hp <= 0:
				return
			var previous_hits := hits
			var hp: float = dummy.hp
			_fire()
			for i in 2:
				if dummy.hp <= 0:
					break
				var result := Model.hit(dummy,bearing,Model.ROUNDS[weapon],power,aim)
				dummy.hp = maxf(0.,dummy.hp-result.hull)
				hits += 1
			receipt = "Burst   /   %d hit%s   /   −%.1f hull" % [hits-previous_hits,"" if hits-previous_hits == 1 else "s",hp-dummy.hp]
			test_result = "Burst complete" if dummy.hp > 0 else "Target destroyed"
			if dummy.hp <= 0: impact_sound = "destroyed"
		2:
			range_index = (range_index+1)%RANGES.size()
		3:
			inspecting = not inspecting
		4:
			if not drilling and dummy.hp > 0 and dummy.trauma.get(aim,0.) > 0.:
				_remember()
				dummy.trauma.erase(aim)
				receipt = aim+" repaired   /   hull unchanged"
				test_result = aim+" restored"


func _fire() -> void:
	comparing = false
	if dummy.hp <= 0. or _finished():
		_reset_target()
		return
	_remember()
	probe = true
	pulse = .65
	fired_path = shot
	hits += 1
	cue.emit("gun" if weapon == 0 else Model.ROUNDS[weapon])
	impact_sound = "ricochet" if shot.module <= 0. else "hit"
	dummy.pin = aim
	var result := Model.hit(dummy,bearing,Model.ROUNDS[weapon],power)
	var loss := minf(dummy.hp,result.hull)
	dummy.hp -= loss
	receipt = "Last   −%.1f hull   /   −%.1f %s" % [loss,result.module,result.system]
	if drilling:
		if result.system == ORDER[stage] and result.module > 0. and Model.disabled(dummy,result.system):
			stage += 1
			if stage < ORDER.size():
				aim = ORDER[stage]
		failed = stage < ORDER.size() and (stage < hits or dummy.hp <= 0.)
		if failed:
			reason = "Plate stopped shot" if result.module <= 0. else ("Hit "+result.system+" first" if result.system != ORDER[stage] else "More damage needed")
			if dummy.hp <= 0.: reason = "Hull destroyed"
	test_result = "Hull only"
	if result.module > 0.:
		var left := ceili(Model.LIMIT[result.system] - dummy.trauma[result.system])
		test_result = result.system+"   /   "+ ("%d HP left" % left if left else "OFFLINE")
	if dummy.hp == 0.:
		test_result = "Target destroyed"
		impact_sound = "destroyed"


func _launch() -> void:
	sortie.emit({"range_m":RANGES[range_index],"inspecting":inspecting,"probe":probe,"drilling":drilling,"bench":_snapshot(),"history":history.duplicate(true),
		"charge":charge, "layer":layer, "zoom":zoom, "yaw":yaw, "pitch":pitch,
		"ship":ship, "fit":LOADOUT[fit], "paint":paint, "kit":kit, "bearing":bearing, "aim":aim, "weapon":Model.ROUNDS[weapon]})


func _pos(v: Vector2) -> Vector2:
	return center + (camera.unproject_position(Vector3(v.x,0,v.y)) / Vector2(vp.size) - Vector2.ONE * .5) * radius * 2.64


func _pick_system(point: Vector2) -> void:
	if comparing:
		var local := point - (center-Vector2(210,155))
		var row := floori((local.y-66.)/35.)
		if local.x >= 10. and local.x < 410. and row >= 0 and row < NAMES.size() and fposmod(local.y-66.,35.) <= 31.:
			weapon = row
			comparing = false
			probe = true
			_refresh()
			_layout()
		return
	if inspecting:
		return
	if probe and layer != 0:
		for key in Model.CENTERS:
			if _tag(key).has_point(point):
				aim = key
				_refresh()
				_layout()
				return
	var best := 38.
	var pick := ""
	for key in Model.CENTERS:
		var dist := point.distance_to(_pos(Vector2(Model.CENTERS[key],0.)))
		if dist < best:
			best = dist
			pick = key
	if pick != "":
		aim = pick
		_refresh()
		_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		finger = -2
		drag = ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		var id: int = event.index if event is InputEventScreenTouch else -1
		if not event.pressed:
			if id == finger:
				if can_pick and drag == "orbit" and not (event is InputEventScreenTouch and event.canceled):
					_pick_system(event.position / unit)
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
		tap_origin = start
		can_pick = id >= 0 or event.button_index == MOUSE_BUTTON_LEFT
		drag = "orbit" if comparing or inspecting or _over_label(start) or start.distance_to(center) < radius * .73 or (id == -1 and event.button_index != 1) else "probe"
		test_result = ""
		if drag == "probe":
			_probe_at(start)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var id: int = event.index if event is InputEventScreenDrag else -1
		if id != finger:
			return
		var p: Vector2 = event.position / unit
		if p.distance_to(tap_origin) > 8.:
			can_pick = false
		if comparing or (drag == "orbit" and can_pick):
			return
		test_result = ""
		if drag == "probe":
			_probe_at(p)
		else:
			yaw -= (p.x - start.x) * .008
			pitch = clampf(pitch+(p.y-start.y)*.007,.18,1.51)
			_refresh()
		start = p


func _probe_at(p: Vector2) -> void:
	pulse = 0.
	var offset := p-center
	bearing = offset.angle() - yaw
	var cardinal := snappedf(bearing,PI*.5)
	if absf(cardinal-bearing) < deg_to_rad(1.5):
		bearing = cardinal
	probe = true
	_refresh()
	_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	test_result = ""
	match event.keycode:
		KEY_ESCAPE:
			if comparing:
				comparing = false
			elif inspecting:
				inspecting = false
			else:
				back.emit()
		KEY_G: back.emit()
		KEY_P: probe = not probe
		KEY_LEFT, KEY_RIGHT:
			pulse = 0.
			bearing += deg_to_rad(1. if event.shift_pressed else 5.) * (-1 if event.keycode == KEY_LEFT else 1)
			probe = true
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _select(event.keycode - KEY_1)
		KEY_R: _reset_target()
		KEY_SPACE: _fire()
		_: return
	get_viewport().set_input_as_handled()
	if not is_queued_for_deletion():
		_refresh()
		_layout()


func _process(dt: float) -> void:
	if pulse > 0.:
		var previous := pulse
		pulse = maxf(0.,pulse-dt)
		if previous > .325 and pulse <= .325 and impact_sound != "":
			cue.emit(impact_sound)
			impact_sound = ""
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
	var o := center - (Vector2(380,418+padding*.52) if tall else Vector2(610,309))
	# The central dial stays uncluttered. Only the live numbers sit on glass.
	Silhouette.light(self,Rect2(center-Vector2.ONE*radius*1.55,Vector2.ONE*radius*3.1),Color("12648b71"))
	draw_circle(center,radius-15,Color("04111ed1"))
	for i in 12:
		var axis := Vector2.from_angle(i*PI/6.)
		draw_line(center+axis*radius*.28,center+axis*(radius-21.),Color(ICE,.09),1.)
		if i%3 == 0:
			draw_arc(center,radius+3.,i*PI/6.-.18,i*PI/6.+.18,18,Color(ICE,.55),2.,true)
	for i in 4:
		draw_arc(center,radius-22.,i*PI*.5+.045,(i+1)*PI*.5-.045,42,Color(ICE,.19),1.3,true)
	if not tall:
		Art.plate(self,Rect2(o+Vector2(14,85),Vector2(245,526)),ICE)
		Art.plate(self,Rect2(o+Vector2(944,85),Vector2(322,295)),ICE)
		Art.plate(self,Rect2(o+Vector2(944,390),Vector2(322,221)),ICE)
		draw_line(o+Vector2(28,78),o+Vector2(1250,78),Color(ICE,.23))
		draw_line(o+Vector2(28,136),o+Vector2(242,136),Color(ICE,.23))
		draw_line(o+Vector2(962,133),o+Vector2(1249,133),Color(ICE,.23))
		var plate_color := _color(shot)
		_text(o+Vector2(303,113),"BEARING",15,DIM)
		_text(o+Vector2(303,140),"%03d°"%posmod(roundi(rad_to_deg(bearing)),360),21,plate_color,true)
		_text(o+Vector2(846,113),"ZOOM",15,DIM)
		_text(o+Vector2(846,140),"%d%%"%roundi(zoom*100.),19,WHITE,true)
		if probe:
			var margin: float = shot.depth-shot.armor
			_text(o+Vector2(292,490),"PIERCE MARGIN",15,DIM)
			_text(o+Vector2(292,516),"%+.1f mm"%margin,19,plate_color)
	else:
		_text(o+Vector2(32,217+padding*.4),"BEARING",18,DIM)
		_text(o+Vector2(32,246+padding*.4),"%03d°"%posmod(roundi(rad_to_deg(bearing)),360),24,ICE,true)
		_text(o+Vector2(626,217+padding*.4),"ZOOM",18,DIM)
		_text(o+Vector2(626,246+padding*.4),"%d%%"%roundi(zoom*100.),22,WHITE,true)
		Art.plate(self,Rect2(o+Vector2(14,914+padding*1.5),Vector2(338,257)),ICE)
		Art.plate(self,Rect2(o+Vector2(358,914+padding*1.5),Vector2(376,257)),ICE)
	for i in 120:
		var a := i*TAU/120.
		var v := Vector2.from_angle(a)
		draw_line(center+v*radius,center+v*(radius-(12 if i%10==0 else 5)),Color(ICE,.65 if i%10==0 else .24),1.4,true)
	if probe and not inspecting:
		for i in sectors.size():
			var a := yaw + i*TAU/SAMPLES
			var b := yaw + (i+1)*TAU/SAMPLES
			draw_line(center + Vector2.from_angle(a)*(radius-14),center + Vector2.from_angle(b)*(radius-14),Color(sectors[i],.98),5.,true)
	for r in [.52,.83,1.]:
		draw_arc(center,radius*r,0.,TAU,148,Color(ICE,.19),1.,true)
	if not tall:
		_text(o+Vector2(158,48),"PROVING RANGE",16,ICE,true)
		_text(o+Vector2(30,118),"WEAPONS    /    HULL DMG",17,ICE)
		_text(o+Vector2(31,565),"Clear",16,CLEAR)
		_text(o+Vector2(90,565),"Masked",16,GOLD)
		_text(o+Vector2(157,565),"Stop",16,BLOCK)
		_text(o+Vector2(204,565),"Off",16,SPENT)
		_text(o+Vector2(31,595),"Tap Arc again to set charge",17,DIM)
		draw_line(o+Vector2(28,618),o+Vector2(1251,618),Color("254552"))
	else:
		_text(o+Vector2(24,108),"PROVING RANGE",21,ICE,true)
		_text(o+Vector2(24,135),"Clear",18,CLEAR)
		_text(o+Vector2(99,135),"Masked",18,GOLD)
		_text(o+Vector2(190,135),"Stop",18,BLOCK)
		_text(o+Vector2(250,135),"Off",18,SPENT)
	var read := o + (Vector2(370,914+padding*1.5) if tall else Vector2(964,100))
	var tint := _color(shot)
	if not probe:
		tint = ICE
	_text(read+Vector2(0,22),"02    /    "+ ("IMPACT ANALYSIS" if probe else "INSPECTION"),19,ICE)
	_text(read+Vector2(0,63),_outcome() if probe else ship.to_upper(),22,tint,true)
	var detail: String = shot.face+"   /   "+shot.system+"   /   %.0f mm pierce" % shot.depth
	if _outcome() == "MASKED":
		detail = shot.system+" blocks "+aim+"   /   Try Best aim"
	elif _outcome() == "STOPPED":
		detail = "Short %.1f mm   /   Try Tune Arc" % (shot.armor-shot.depth)
	elif _outcome() == "OFFLINE":
		detail = shot.system+" down   /   Pick a new aim point"
	_text(read+Vector2(0,91),detail if probe else "Probe disabled",17,WHITE)
	var module_hit := minf(shot.module,Model.LIMIT[shot.system]-dummy.trauma.get(shot.system,0.)) if dummy.hp > 0 else 0.
	var data := [["INCIDENCE","%.1f°"%shot.angle],["ARMOR","%.1f mm"%shot.armor],["NEXT HULL","−%.1f HP"%minf(shot.hull,dummy.hp)],["NEXT SYSTEM","−%.1f HP"%module_hit if module_hit>0. else "0 HP"]]
	for i in 4:
		var p := read + Vector2((i%2)*(175 if tall else 148),106+floori(i/2.)*(54 if tall else 78))
		var wh := Vector2(168 if tall else 140,50 if tall else 69)
		draw_rect(Rect2(p,wh),Color("142f44"))
		draw_rect(Rect2(p,Vector2(3,wh.y)),Color(ICE if i<2 else tint,.8))
		_text(p+Vector2(10,18),data[i][0],15,DIM)
		_text(p+Vector2(10,40 if tall else 48),data[i][1] if probe else "—",22,WHITE if i<2 else tint)
		if probe:
			var fraction := [shot.angle/90.,shot.armor/80.,minf(shot.hull,dummy.hp)/dummy.max_hp,module_hit/Model.LIMIT[shot.system]]
			var rail := Rect2(p+Vector2(10,wh.y-7),Vector2(wh.x-19,3))
			draw_rect(rail,Color(DIM,.18))
			rail.size.x *= clampf(fraction[i],0.,1.)
			draw_rect(rail,ICE if i<2 else tint)
	var drive := Model.speed(kit) * (.5 if Model.disabled(dummy,"Drive") else 1.)
	var effect: String = ("Offline   /   " if Model.disabled(dummy,aim) else "If disabled   /   ")+Model.EFFECT[aim]
	var readout := "Thrust %d%%    /    Trial %d m" % [roundi(drive*100),RANGES[range_index]]
	if not tall:
		_text(read+Vector2(0,313),"03    /    AIM POINT",18,ICE)
		_text(read+Vector2(0,405),effect,16,WHITE)
		_text(read+Vector2(0,430),readout,17,BLOCK if Model.disabled(dummy,"Drive") else DIM)
		_text(read+Vector2(0,502),receipt if receipt != "" else "Drag ring   /   Shift + arrows for 1°",16,GOLD if receipt != "" else ICE)
	else:
		_text(o+Vector2(24,1082+padding*1.5),effect,18,WHITE)
		_text(o+Vector2(24,1112+padding*1.5),readout,18,ICE)
		_text(o+Vector2(24,1144+padding*1.5),receipt,17,GOLD)
	var bar := read + Vector2(0,458) if not tall else o+Vector2(372,1147+padding*1.5)
	var health: float = dummy.hp / dummy.max_hp
	_text(bar,"HULL    %d / %d     ·     %d HIT%s" % [ceili(dummy.hp),dummy.max_hp,hits,"" if hits==1 else "S"],18,ICE if health > .3 else BLOCK)
	var step := 17.4 if tall else 14.4
	for i in 20:
		var box := Rect2(bar+Vector2(i*step,9),Vector2(step-2,6))
		draw_rect(box,Color("214256"))
		box.size.x *= clampf(20.*health-i,0.,1.)
		draw_rect(box,ICE if health > .3 else BLOCK)
		if probe:
			box.size.x = (step-2)*clampf(20.*(dummy.hp-shot.hull)/dummy.max_hp-i,0.,1.)
			draw_rect(box,WHITE if health > .3 else BLOCK)
	if probe and health > 0.:
		var mark := bar+Vector2(20.*step*maxf(0.,health-shot.hull/dummy.max_hp),6)
		draw_line(mark,mark+Vector2.DOWN*12,GOLD,2.)


func _trace() -> void:
	trace.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
	if comparing:
		_comparison()
		return
	if drilling:
		_drill_banner()
	if not probe and not inspecting:
		return
	if not test_result.is_empty() and not drilling:
		var origin := center + Vector2(-122,-183)
		trace.draw_rect(Rect2(origin,Vector2(244,40)),Color("081522f1"))
		_caption(origin+Vector2(0,27),test_result.to_upper(),20,GOLD,244)
	if inspecting:
		_caption(center+Vector2(-120,157),aim.to_upper()+"    /    INSPECT",18,ICE,240)
		return
	if layer != 0:
		for key in Model.CENTERS:
			var pos := _pos(Vector2(Model.CENTERS[key],0.))
			var left := float(Model.LIMIT[key])-float(dummy.trauma.get(key,0.))
			var ink := BLOCK if left <= 0. else (ICE if key == aim else DIM)
			var label_box := _tag(key)
			var end_label := label_box.get_center()
			var edge := pos.direction_to(end_label)
			trace.draw_line(pos+edge*20.,end_label,Color(ink,.67),1.5,true)
			var text := str(key).to_upper()+"  "+(str(ceili(left)) if left > 0. else "OFF")
			trace.draw_rect(label_box,Color("04121ff0"))
			trace.draw_rect(label_box,Color(ink,.67 if key == aim else .28),false,1.4)
			trace.draw_rect(Rect2(label_box.position,Vector2(3,26)),ink)
			trace.draw_rect(Rect2(label_box.position+Vector2(3,24),Vector2(99*left/Model.LIMIT[key],2)),ink)
			_caption(end_label+Vector2(-51,5),text,17 if tall else 15,ink,102)
	var handle := center+Vector2.from_angle(bearing+yaw)*radius
	var path := fired_path if pulse > 0. and not fired_path.is_empty() else shot
	var entry := _pos(path.entry)
	var end := _pos(path.stop)
	var tint := _color(path)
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
		if phase > .5:
			var t := (phase-.5)*2.
			var axis := (handle-entry).normalized()
			for i in 13:
				var ray := axis.rotated(sin(i*4.26)*1.32)
				var tip := entry + ray*t*(32.+35.*absf(sin(i*7.43)))
				trace.draw_line(tip-ray*10.*(1.-t),tip,Color(GOLD,1.-t),2.,true)
		var hue: Color = Fire.COLORS[weapon]
		if phase > .5:
			var life := (1.-phase)*2.
			var r := 28.+(1.-life)*52.
			Silhouette.light(trace,Rect2(entry-Vector2.ONE*r,Vector2.ONE*r*2.),Color(hue,life))
			trace.draw_arc(entry,r*.65,0,TAU,48,Color(hue,life),2.,true)
			for j in 9:
				var ray := Vector2.from_angle(j*2.4)
				var tip := entry+ray*r*(.53+.45*sin(j*2.))
				trace.draw_line(tip,tip-ray*life*14.,Color(hue,life),2.4,true)
		trace.draw_circle(at,12., Color(hue,.42))
		trace.draw_circle(at,4., WHITE)


func _power(index: int) -> float:
	if index == 5:
		return Salvo.flak_damage(RANGES[range_index],dummy.max_hp)
	if index == 3:
		return Model.arc_damage(charge)
	if index != 0:
		return Model.STRIKE[index]
	if not fit_damage.has(fit):
		var parts := [] if fit == 0 else [LOADOUT[fit]]
		fit_damage[fit] = Fit.stats(Game.defs,{"class_id":"kestrel","modules":parts}).gun.damage
	return fit_damage[fit]


func _forecast(index: int) -> Dictionary:
	return Model.solve(ship,bearing,Model.ROUNDS[index],_power(index),kit,aim)


func _color(s: Dictionary) -> Color:
	if dummy.hp <= 0. or (s.module > 0. and Model.disabled(dummy,s.system)):
		return SPENT
	if s.module <= 0.:
		return BLOCK
	return CLEAR if s.system == aim else GOLD


func _outcome() -> String:
	if dummy.hp <= 0.:
		return "DESTROYED"
	if shot.module > 0.:
		if Model.disabled(dummy,shot.system):
			return "OFFLINE"
		if shot.system != aim:
			return "MASKED"
	return shot.result


func _snapshot() -> Dictionary:
	return {"weapon":weapon,"bearing":bearing,"charge":charge,"fit":fit,"range_index":range_index,"dummy":dummy.duplicate(true),"hits":hits,"receipt":receipt,"stage":stage,"reason":reason,"failed":failed,"aim":aim}


func _resume(state: Dictionary, setup := true) -> void:
	if setup:
		weapon = state.get("weapon",weapon)
		bearing = state.get("bearing",bearing)
		charge = state.get("charge",charge)
		fit = state.get("fit",fit)
		range_index = state.get("range_index",range_index)
	dummy = state.dummy.duplicate(true)
	hits = state.hits
	receipt = state.receipt
	stage = state.stage
	failed = state.failed
	reason = state.get("reason","")
	aim = state.aim


func _tool(index: int) -> void:
	comparing = index == 2 and not comparing
	match index:
		0:
			# Prefer a direct path, then the largest penetration reserve.
			# Break ties by shortest turn, including across the zero seam.
			var best := -INF
			var chosen := bearing
			for i in SAMPLES:
				var a := TAU*i/SAMPLES
				var solution := Model.solve(ship,a,Model.ROUNDS[weapon],power,kit,aim)
				if solution.system != aim:
					continue
				var score: float = solution.depth-solution.armor-absf(angle_difference(bearing,a))*.00001
				if score > best:
					best = score
					chosen = a
			bearing = chosen
			probe = true
		1:
			bearing = wrapf(bearing+PI,0.,TAU)
			probe = true
		3:
			if not history.is_empty():
				_resume(history.pop_back())
		4:
			drilling = not drilling
			_reset_target()


func _finished() -> bool:
	return drilling and (failed or stage == ORDER.size())


func _tag(key: String) -> Rect2:
	var pos := _pos(Vector2(Model.CENTERS[key],0.))
	var axis := _pos(Vector2(.30,0.))-center
	var side := -1. if key == "Core" else 1.
	var delta := Vector2(0.,side*68.)
	if absf(axis.x) < 62.:
		delta = Vector2(side*92.,0.)
	var anchor := pos+delta
	anchor.y = clampf(anchor.y,center.y-126.,center.y+164.)
	return Rect2(anchor-Vector2(51,13),Vector2(102,26))


func _over_label(point: Vector2) -> bool:
	if probe and not comparing and not inspecting and layer != 0:
		for key in Model.CENTERS:
			if _tag(key).has_point(point):
				return true
	return false


func _caption(at: Vector2, content: String, px: int, ink: Color, width := -1) -> void:
	trace.draw_set_transform(Vector2.ZERO)
	var alignment := HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_CENTER
	trace.draw_string(ThemeKit.CONSOLE,(at*unit).round(),content,alignment,width*unit,roundi(px*unit),ink)
	trace.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)


func _drill_banner() -> void:
	var message := "3 / 3    •    DRILL COMPLETE"
	if failed:
		message = reason+"   /   Undo or retry"
	elif stage < ORDER.size():
		message = "%d / 3    •    Disable %s in one shot" % [stage+1,ORDER[stage]]
	var rect := Rect2(center+Vector2(-166,-193),Vector2(332,52))
	var ink := BLOCK if failed else (CLEAR if _finished() else GOLD)
	Art.plate(trace,rect,ink)
	_caption(rect.position+Vector2(0,23),message,17,ink,332)
	for i in 3:
		var tone := CLEAR if i < stage else (ink if i == stage else DIM)
		var start := rect.position+Vector2(10+i*105,30)
		trace.draw_rect(Rect2(start,Vector2(101,19)),Color(tone,.16))
		_caption(start+Vector2(0,15),ORDER[i].to_upper(),14,tone,101)


func _comparison() -> void:
	var origin := center-Vector2(210,155)
	var panel := Rect2(origin,Vector2(420,310))
	trace.draw_rect(panel,Color("040e19"))
	Art.plate(trace,panel,ICE)
	_caption(origin+Vector2(17,31),"DAMAGE    /    %s    ·    %03d°" % [aim.to_upper(),posmod(roundi(rad_to_deg(bearing)),360)],20,ICE)
	for i in 4:
		_caption(origin+Vector2([18,168,250,340][i],59),["WEAPON","HULL","HIT","SYSTEM"][i],16,DIM)
	for i in NAMES.size():
		var s := _forecast(i)
		var hp := minf(dummy.hp,s.hull)
		var damage := minf(s.module,Model.LIMIT[s.system]-dummy.trauma.get(s.system,0.)) if dummy.hp > 0. else 0.
		var ink := _color(s)
		var pos := origin+Vector2(18,88+35*i)
		if i == weapon:
			trace.draw_rect(Rect2(pos-Vector2(8,22),Vector2(400,31)),Color(ink,.18))
		for stat in [[150.,hp/32.,WHITE],[322.,damage/Model.LIMIT[s.system],ink]]:
			var meter := Rect2(pos+Vector2(stat[0],4),Vector2(62,3))
			trace.draw_rect(meter,Color(stat[2],.2))
			meter.size.x *= stat[1]
			trace.draw_rect(meter,stat[2])
		var name_text: String = NAMES[i] if i != 3 else "Arc  %d%%" % roundi(charge*100.)
		_caption(pos,name_text,18,Fire.COLORS[i])
		_caption(pos+Vector2(150,0),"%.1f"%hp,18,WHITE)
		_caption(pos+Vector2(232,0),s.system if damage > 0. else "—",18,ink)
		_caption(pos+Vector2(322,0),"%.1f"%damage,18,ink)
	_caption(origin+Vector2(18,292),"Tap a row to equip   /   Compare to close",17,DIM)
