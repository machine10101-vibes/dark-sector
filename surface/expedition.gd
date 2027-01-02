extends CanvasLayer

signal finished
const Sortie := preload("res://surface/sortie.gd")
const Yard := preload("res://surface/yard.gd")
const DESCENT := 3.25
var practice := true
var screen := "map"
var body: Dictionary
var pin := Vector2.ZERO
var run
var atlas: Sortie.Atlas
var chart: Dictionary
var yard
var audio
var view := SubViewport.new()
var host := SubViewportContainer.new()
var cam := Camera3D.new()
var overlay := preload("res://surface/hud.gd").new()
var planet: MeshInstance3D
var descent := 0.
var deployment := 0.
var shuttle: Node3D
var rails: Node3D
var altitude := 0.
var move_id := -5
var fire_id := -5
var orbit_id := -5
var pinch_id := -5
var chart_id := -5
var orbit_at := Vector2.ZERO
var pinch_at := Vector2.ZERO
var move_from := Vector2.ZERO
var stick := Vector2.ZERO
var pointer := Vector2.ZERO
var touch := false
var hits := []
var gear_log := false
var orders_open := false
var nav := preload("res://surface/field_nav.gd").new()


func open(id: String, tones: Node) -> void:
	layer = 45
	practice = id == ""
	audio = tones
	touch = ScreenKit.wants_touch()
	var sky := TextureRect.new()
	sky.texture = SectorArt.texture("reach")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.modulate = Color(.49,.58,.69)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stretch = true
	view.own_world_3d = true
	view.transparent_bg = true
	# Keep the same color-buffer format from orbit to the ground. WebGL
	# cannot resolve a multisample buffer across the alpha format switch.
	view.msaa_3d = Viewport.MSAA_DISABLED if touch or OS.has_feature("web") else Viewport.MSAA_2X
	host.add_child(view)
	view.add_child(cam)
	cam.fov = 48
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.trip = self
	overlay.resized.connect(_resize)
	for item in Game.defs.system.planets:
		if practice or item.id == id:
			select(item)
			break


func select(item: Dictionary) -> void:
	body = item if practice else Game.sim.planet(item.id)
	atlas = Sortie.Atlas.new(body)
	chart = atlas.chart()
	pin = Vector2.ZERO
	if is_instance_valid(planet):
		planet.queue_free()
	var r := float(body.radius_km)
	planet = SectorArt.globe(r)
	var sun := Vector3(-.53,.44,.62).normalized()
	SectorArt.light_globe(planet,body.id,sun)
	if body.ring:
		var ring := SectorArt.orbit_band(Vector3(-.17,1.,.26),sun,false)
		planet.add_child(ring)
		ring.scale = Vector3.ONE*r
		SectorArt.cast_rings(planet,ring)
	view.add_child(planet)
	cam.near = 1.
	cam.far = 90000.
	_fly(0.)


func _fly(t: float) -> void:
	var r := float(body.radius_km)
	var aspect := maxf(.26,overlay.size.aspect())
	altitude = lerpf(r*(2.24/minf(1.,aspect)),14.,1.-pow(1.-t,3.))
	planet.basis = Basis(Vector3.RIGHT,deg_to_rad(pin.y))*Basis(Vector3.UP,-deg_to_rad(pin.x))
	cam.position = Vector3(0,0,r+altitude)
	var limb := asin(r/(r+altitude))
	cam.rotation = Vector3(smoothstep(.1,.97,t)*(limb-.12),0,.11*sin(PI*t))
	cam.h_offset = 0.
	cam.v_offset = 0.
	if aspect <= 1.24:
		cam.v_offset = -(r+altitude)*.21*(1.-smoothstep(0,.5,t))
	if aspect > 1.24:
		cam.h_offset = (r+altitude)*.18*(1.-smoothstep(0,.5,t))


func descend() -> void:
	_release()
	screen = "descent"
	audio.play("boost")
	descent = 0.
	shuttle = preload("res://surface/lander.gd").new()
	cam.add_child(shuttle)
	rails = Node3D.new()
	cam.add_child(rails)
	var cradle := preload("res://surface/parts.gd").new()
	for side in [-1,1]:
		cradle.box(Vector3(side*4.35,-.86,0),Vector3(.72,1.22,11.),"354354")
		for j in 9:
			cradle.box(Vector3(side*4.35,-.22,-4.5+j*1.15),Vector3(.58,.07,.94),"919dae")
			cradle.box(Vector3(side*3.97,-.59,-4.5+j*1.15),Vector3(.09,.17,.67),"ff983400")
		cradle.box(Vector3(side*2.81,-1.69,0),Vector3(2.74,.48,10.),"415169")
		cradle.box(Vector3(side*1.49,-1.44,0),Vector3(.08,.06,9.9),"62dcff00")
	cradle.build(rails)
	var light := DirectionalLight3D.new()
	shuttle.add_child(light)
	light.rotation = Vector3(-.72,.42,0)
	light.light_energy = 1.35
	var fill := OmniLight3D.new()
	shuttle.add_child(fill)
	fill.position = Vector3(-1.4,3.6,-5.6)
	fill.light_color = Color("bedfff")
	fill.omni_range = 11.
	fill.light_energy = 4.8
	_flight(0.)


func _flight(t: float) -> void:
	_fly(t)
	var depth := (9.+13.*t+26.*t*t)/minf(1.,maxf(.4,overlay.size.aspect()))
	var release := smoothstep(0.,.24,t)
	rails.position = Vector3(cam.h_offset,cam.v_offset-1.76,-9.+18.*release)
	rails.visible = t<.18 and overlay.size.aspect()>1.15
	shuttle.position = Vector3(cam.h_offset-1.85*(1.-t)*release,cam.v_offset-1.6+sin(t*PI),-depth)
	shuttle.rotation = Vector3(-.39*release+.21*t,PI+.45*(1.-t)*release,.17*sin(t*TAU))
	shuttle.deploy(0.)


func touchdown(animate := false) -> void:
	if is_instance_valid(shuttle):
		rails.queue_free()
		shuttle.queue_free()
		shuttle = null
	if is_instance_valid(planet):
		planet.queue_free()
	if is_instance_valid(yard):
		view.remove_child(yard)
		yard.queue_free()
	cam.h_offset = 0.
	cam.v_offset = 0.
	cam.near = .06
	cam.far = 150.
	nav = preload("res://surface/field_nav.gd").new()
	orders_open = false
	run = Sortie.new(body,pin)
	if not practice:
		run.use_hold(Game.sim)
	yard = Yard.new()
	view.add_child(yard)
	yard.build(run)
	yard.update(run,cam,0.,overlay.size.aspect())
	screen = "landing" if animate else "walk"
	deployment = 0.
	if animate:
		yard.approach(run,cam,0.,overlay.size.aspect())
	hits.clear()
	_release()
	audio.play("aegis",0.,-7.)


func _resize() -> void:
	_release()
	overlay.drawn_screen = "resizing"
	overlay.queue_redraw()


func _release() -> void:
	move_id = -5
	orbit_id = -5
	pinch_id = -5
	chart_id = -5
	fire_id = -5
	stick = Vector2.ZERO


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_release()
		if screen == "walk":
			screen = "pause"


func _move() -> Vector2:
	var keys := Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	return (keys+stick).limit_length().rotated(-yard.yaw)


func _process(delta: float) -> void:
	if body.is_empty():
		return
	# Bound the 3D buffer on high-density phones. The HUD stays full resolution.
	var shrink := 1
	if touch:
		shrink = clampi(ceili(sqrt(overlay.size.x*overlay.size.y/1800000.)),1,4)
	if host.stretch_shrink != shrink:
		host.stretch_shrink = shrink
	overlay.queue_redraw()
	var dt := minf(delta,.1)
	if screen == "map":
		_fly(0.)
	if screen == "descent":
		descent = minf(1.,descent+dt/DESCENT)
		_flight(descent)
		if descent >= 1.:
			touchdown(true)
		return
	if screen == "ascent":
		var last := deployment
		deployment = maxf(0.,deployment-dt/3.)
		if last>.52 and deployment<=.52:
			audio.play("boost")
		yard.approach(run,cam,deployment,overlay.size.aspect(),false,dt,true)
		if deployment<=0.:
			_extract()
		return
	if screen == "landing":
		var previous := deployment
		deployment = minf(1.,deployment+dt/3.5)
		if previous<.52 and deployment>=.52:
			audio.play("scan_done")
		yard.approach(run,cam,deployment,overlay.size.aspect(),false,dt)
		if deployment>=1.:
			_on_foot()
		return
	if screen == "jumper":
		yard.approach(run,cam,1.,overlay.size.aspect(),true,dt)
		return
	if screen != "walk":
		return
	yard.yaw += (int(Input.is_key_pressed(KEY_LEFT))-int(Input.is_key_pressed(KEY_RIGHT)))*dt*2.1
	var aim := Vector2.ZERO
	if fire_id == -1:
		var pixel := pointer*Vector2(view.size)/overlay.size
		var ray := cam.project_ray_normal(pixel)
		var point = Plane(Vector3.UP,yard.pilot.position.y+1.18).intersects_ray(cam.project_ray_origin(pixel),ray)
		if point != null:
			aim = Vector2(point.x,point.z)-run.pos
	var fire := fire_id != -5 or Input.is_key_pressed(KEY_SPACE)
	var steps := maxi(1,ceili(dt*60.))
	for i in steps:
		run.tick(dt/steps,_move(),aim,fire)
	yard.update(run,cam,dt,overlay.size.aspect())
	for e in run.events:
		match e[0]:
			"hit":
				hits.append([e[1]-run.base,e[2],.52])
			"heal","scan": audio.play("scan_done")
			"kill": audio.play("destroyed",0.,-8.)
			"hurt": audio.play("hit")
			"strike": audio.play("broadside",0.,-12.)
			"blast": audio.play("broadside")
			_: audio.play(e[0],0.,-4.)
	run.events.clear()
	for item in hits.duplicate():
		item[2] -= dt
		if item[2] <= 0:
			hits.erase(item)
	if run.result == "down":
		_release()
		screen = "down"


func _on_foot() -> void:
	cam.h_offset = 0.
	cam.v_offset = 0.
	yard.jumper.deploy(1.)
	yard.jumper.rotation = Vector3.ZERO
	var p: Vector2 = run.base+run.bay.PAD
	yard.jumper.position = Vector3(p.x,run.height(p),p.y)
	yard.pilot.visible = true
	yard.update(run,cam,0.,overlay.size.aspect())
	screen = "walk"
	_release()


func _extract() -> void:
	if screen=="closed":
		return
	run.result = "orbit"
	screen = "closed"
	finished.emit()


func _face(item: Dictionary) -> void:
	var direction := nav.delta(run,item)
	if direction.length()>.1:
		yard.yaw = -direction.angle()-PI*.5


func command(action: String) -> void:
	if screen=="closed":
		return
	if screen=="pause" and action=="missions":
		orders_open = not orders_open
		return
	if screen=="pause" and orders_open and action.begins_with("take_"):
		var index := action.trim_prefix("take_")
		if index.is_valid_int():
			run.take_order(index.to_int())
		return
	if screen=="pause" and not orders_open and action=="courier":
		if run.send_pack():
			audio.play("scan_done")
		return
	if screen=="survey":
		match action:
			"filter":
				if not nav.planning:
					nav.cycle_filter(run)
			"survey","resume":
				screen = "walk"
			"range": nav.scale_index = (nav.scale_index+1)%nav.SCALES.size()
			"north": nav.north_up = not nav.north_up
			"waypoint":
				nav.placing = not nav.placing
				nav.note = ""
			"threat": nav.threat(run)
			"survey_run": nav.suggest(run,false)
			"haul": nav.suggest(run,true)
			"save_route": nav.save_route()
			"load_route": nav.load_route(run)
			"skip_stop": nav.skip_stop(run)
			"plan": nav.begin(run)
			"undo": nav.undo()
			"optimize": nav.shorten(run)
			"cancel_plan":
				nav.note = ""
				nav.planning = false
				nav.draft.clear()
			"start_route":
				if not nav.draft.is_empty():
					nav.start_route(run)
					_face(nav.objective(run))
					screen = "walk"
					audio.play("scan_done",0.,-9.)
			"clear_pin":
				nav.select({})
				screen = "walk"
			"more","previous":
				var pages := maxi(1,ceili(nav.signals.size()/float(nav.PAGE)))
				nav.page = posmod(nav.page+(1 if action=="more" else -1),pages)
			_:
				if action=="home":
					if nav.planning:
						return
					nav.select(nav.home(run))
				elif action.begins_with("pin_"):
					var index := action.trim_prefix("pin_").to_int()
					if index<0 or index>=nav.signals.size():
						return
					if nav.planning:
						nav.toggle_stop(nav.signals[index])
						return
					nav.select(nav.signals[index])
				else:
					return
				_face(nav.pin)
				screen = "walk"
				audio.play("scan_done",0.,-9.)
		return
	if screen=="pause" and not gear_log and action.begins_with("track_"):
		var id := action.trim_prefix("track_")
		if nav.tracking==id:
			nav.select({})
		elif nav.track(run,id):
			_face(nav.objective(run))
			audio.play("scan_done",0.,-9.)
			screen = "walk"
		return
	if screen=="walk" and action=="stop_tracking":
		nav.select({})
		return
	if screen in ["pause","down"] and action in ["gear_log","cargo_log"]:
		orders_open = false
		gear_log = action=="gear_log"
		return
	if screen in ["walk","pause"] and action=="survey":
		_release()
		nav.open(run)
		screen = "survey"
		return
	if screen=="walk" and action=="orient":
		_face(nav.objective(run))
		return
	if screen=="ascent":
		if action=="skip":
			_extract()
		return
	if screen == "jumper":
		if action == "leave":
			_on_foot()
			return
		if action=="return":
			screen = "ascent"
			deployment = 1.
			audio.play("aegis",0.,-7.)
			return
		var before: int = run.bay.used.hash()
		var prior: int = run.bay.paid.hash()
		run.bay.operate(run,action)
		if before!=run.bay.used.hash() or prior!=run.bay.paid.hash():
			yard.jumper.workshop.cycle = 1.
			audio.play("scan_done")
		elif (action in run.bay.OPS and run.bay.note.begins_with("Ready")) or action in ["supply","top_up","unload","rack0","rack1","treat","convert","prep"]:
			audio.play("aegis",.13,-10.)
		return
	if screen == "walk" and action == "jumper":
		if run.bay.accessible(run):
			screen = "jumper"
			run.bay.note = ""
			run.bay.select_stock(run)
			yard.bay_range = 0.
			_release()
		else:
			nav.detour = true
			_face(nav.home(run))
			run.notify("Facing jumper   /   Walk to the cyan diamond")
		return
	if screen == "map" and action.begins_with("biome_"):
		pin = chart.pins[int(action.trim_prefix("biome_"))]
		return
	match action:
		"exit":
			screen = "closed"
			finished.emit()
		"return":
			_extract()
		"land": descend()
		"skip":
			if screen == "landing":
				_on_foot()
			elif screen == "descent":
				touchdown()
		"retry": touchdown(true)
		"reset": pin = Vector2.ZERO
		"pause","suit_log":
			orders_open = false
			gear_log = action=="suit_log"
			_release()
			screen = "pause"
		"resume": screen = "walk"
		"scan": run.scan()
		"dash": run.evade(_move())
		"grenade": run.grenade()
		"pulse": run.pulse()
		"deploy": run.deploy()
		"med": run.medkit()
		"load": run.reload_clip()
		"one","two": run.swap(0 if action == "one" else 1)
		"zoom": yard.distance = 1.55 if yard.distance < 1.3 else 1.
		_:
			for item in Game.defs.system.planets:
				if item.id == action and practice:
					select(item)


func _key(code: Key) -> void:
	if screen=="survey":
		if code in [KEY_M,KEY_ESCAPE,KEY_TAB]:
			command("resume")
		return
	if screen == "jumper":
		if code>=KEY_1 and code<=KEY_6:
			command(run.bay.TABS[code-KEY_1])
		elif code in [KEY_ESCAPE,KEY_J]:
			command("leave")
		return
	if code == KEY_ESCAPE:
		if screen == "map" or screen == "down":
			command("exit")
		elif screen == "walk" or screen == "pause":
			command("pause" if screen == "walk" else "resume")
	elif code == KEY_ENTER and screen in ["map","descent","landing","ascent"]:
		command("land" if screen == "map" else "skip")
	elif screen == "walk":
		var actions := {KEY_M:"survey",KEY_J:"jumper",KEY_E:"scan",KEY_SHIFT:"dash",KEY_G:"grenade",KEY_F:"pulse",KEY_B:"deploy",KEY_Q:"med",
			KEY_R:"load",KEY_1:"one",KEY_2:"two",KEY_Z:"zoom",KEY_TAB:"pause"}
		if actions.has(code):
			command(actions[code])


func _press(id: int, p: Vector2) -> void:
	if not overlay.drawn_screen.is_empty() and overlay.drawn_screen != screen:
		return
	if screen=="survey" and nav.placing:
		var d: Vector2 = p/overlay.k-overlay.scope_center
		if d.length()<=overlay.scope_radius:
			var yaw: float = 0. if nav.north_up else yard.yaw
			nav.place(run,d.rotated(-yaw)*nav.SCALES[nav.scale_index]/overlay.scope_radius)
			return
	var action: String = overlay.pick(p)
	if action == "pin":
		if id>=0 and chart_id<0:
			chart_id = id
		if id<0 or id==chart_id:
			_place_pin(p)
	elif action == "fire":
		if fire_id==-5:
			fire_id = id if id >= 0 else -2
	elif action != "":
		command(action)
	elif screen == "walk":
		if id < 0:
			fire_id = id
			pointer = p
		elif p.x < overlay.size.x*.48:
			if move_id<0:
				move_id = id
				move_from = p
		elif orbit_id<0:
			orbit_id = id
			orbit_at = p
		elif pinch_id<0:
			pinch_id = id
			pinch_at = p


func _place_pin(point: Vector2) -> void:
	var uv: Vector2 = (point/overlay.k-overlay.chart.position)/overlay.chart.size
	uv = uv.clamp(Vector2.ZERO,Vector2.ONE)
	pin = Vector2((uv.x-.5)*360,(.5-uv.y)*180).snapped(Vector2.ONE*.01)


func _lift(id: int) -> void:
	if id==chart_id:
		chart_id = -5
	if id==move_id:
		move_id = -5
		stick = Vector2.ZERO
	if id==orbit_id:
		orbit_id = pinch_id
		orbit_at = pinch_at
		pinch_id = -5
	elif id==pinch_id:
		pinch_id = -5
	if id==fire_id:
		fire_id = -5


func _drag(event: InputEventScreenDrag) -> void:
	if screen=="map" and event.index==chart_id:
		_place_pin(event.position)
	if screen!="walk":
		return
	if event.index==move_id:
		stick = ((event.position-move_from)/(68.*overlay.k)).limit_length()
	elif event.index==orbit_id or event.index==pinch_id:
		var before := orbit_at.distance_to(pinch_at)
		if event.index==orbit_id:
			orbit_at = event.position
		else:
			pinch_at = event.position
		if pinch_id>=0:
			var change := (before-orbit_at.distance_to(pinch_at))/overlay.k
			yard.distance = clampf(yard.distance+change*.004,.86,1.6)
		else:
			yard.yaw -= event.relative.x*.005/overlay.k
	elif event.index==fire_id and orbit_id<0:
		yard.yaw -= event.relative.x*.005/overlay.k


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or screen == "closed" or body.is_empty() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			_key(event.keycode)
	elif event is InputEventScreenTouch:
		touch = true
		if event.pressed and not event.canceled:
			_press(event.index,event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag:
		_drag(event)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(-1,event.position)
			elif fire_id < 0:
				fire_id = -5
		if screen == "walk" and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				yard.distance = minf(1.6,yard.distance+.1)
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				yard.distance = maxf(.86,yard.distance-.1)
	elif event is InputEventMouseMotion:
		pointer = event.position
		if screen == "walk" and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yard.yaw -= event.relative.x*.005
	else:
		return
	get_viewport().set_input_as_handled()
