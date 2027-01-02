extends Node3D
const Parts := preload("res://surface/parts.gd")
const Creature := preload("res://surface/creature.gd")
const Suit := preload("res://surface/suit.gd")
const IRON := "383748"
const DARK := "17172a"
const SEAM := "706475"
const AMBER := "ff863200"
const COLD := "62dcff00"
const PALETTE := {
	"cinder":["844f41","ff4826","ed7542","80caff","ce542a"],
	"mire":["40584c","5affe3","95e684","ffd385","2d7e73"],
	"vellum":["b6ccdb","499afa","bdfaff","cf87ff","d79c4c"]
}
var rng := RandomNumberGenerator.new()
var pilot := Suit.new()
var dust := MeshInstance3D.new()
var dust_material := ShaderMaterial.new()
var bay_focus := Vector3.ZERO
var bay_range := 0.
var jumper := preload("res://surface/lander.gd").new()
var actors := {}
var wave: MeshInstance3D
var dome: MeshInstance3D
var front: MeshInstance3D
var jets: MeshInstance3D
var caches := {}
var beacon: MeshInstance3D
var palette: Array
var plumes := []
var flash := OmniLight3D.new()
var blast := OmniLight3D.new()
var effects := []
var terrain := preload("res://surface/biosphere.gd").new()
var pad := Node3D.new()
var crates := []
var yaw := 0.
var distance := 1.
var stride := 0.
var shake := 0.
var env := Environment.new()
var drift := ShaderMaterial.new()
var skyline := ShaderMaterial.new()


func _horizon(run) -> void:
	var colors: Array = {
		"cinder":["db9468","482331","4c2024","ffb666"],
		"mire":["a3ccc0","294f72","15413e","ffebae"],
		"vellum":["becfea","212552","243965","fbdad4"]
	}[run.site]
	skyline.shader = preload("res://surface/horizon.gdshader")
	skyline.set_shader_parameter("grain",SectorArt.vapor())
	skyline.set_shader_parameter("world",["cinder","mire","vellum"].find(run.site))
	for i in 4:
		skyline.set_shader_parameter(["haze","zenith","rock","sunlight"][i],Color(colors[i]))
	var sphere := SphereMesh.new()
	sphere.radius = 130.
	sphere.height = 260.
	var shell := MeshInstance3D.new()
	shell.mesh = sphere
	shell.material_override = skyline
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(colors[0])
	env.fog_depth_begin = 3.
	env.fog_depth_end = 54.
	env.fog_depth_curve = 1.62
	env.fog_density = 1.



func _lamp(p: Vector3, ink: String, power: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	pad.add_child(lamp)
	lamp.position = p
	lamp.light_color = Color(ink)
	lamp.omni_range = radius
	lamp.light_energy = power
	lamp.omni_attenuation = 1.23


func _vapor(p: Vector3, size: Vector2, ink: String, glow: bool) -> void:
	var card := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = size
	card.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://surface/plume.gdshader")
	mat.set_shader_parameter("grain",SectorArt.vapor())
	mat.set_shader_parameter("tint",Color(ink))
	mat.set_shader_parameter("flare",glow)
	if not glow:
		plumes.append(mat)
	card.material_override = mat
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(card)
	card.position = p
	card.rotation.x = -.61 if glow else -.18


func _container(m, rect: Rect2, color: String) -> void:
	var center := rect.get_center()
	var p := Vector3(center.x,0,center.y)
	m.box(p+Vector3.UP*.98,Vector3(2.45,1.96,3.34),color)
	for i in 11:
		var d := p+Vector3(0,0,-1.5+i*.3)
		m.box(d+Vector3.UP*1.963,Vector3(2.33,.057,.11),color)
		for side in [-1,1]:
			m.box(d+Vector3(1.221*side,1.,0),Vector3(.057,1.84,.098),color)
	for side in [-1,1]:
		for y in [.11,1.91]:
			m.box(p+Vector3(side*1.19,y,0),Vector3(.12,.14,3.43),IRON)
			m.box(p+Vector3(0,y,1.67*side),Vector3(2.55,.15,.12),IRON)
		for x in [-1.18,-.89,-.19,.19,.89,1.18]:
			m.pipe(p+Vector3(x,.08,1.697*side),p+Vector3(x,1.85,1.697*side),.075,SEAM)
			m.box(p+Vector3(x,1.97,1.64*side),Vector3(.14,.085,.11),IRON)
		for corner in [-1.,1.]:
			var latch := p+Vector3(side*1.04,1.999,corner*1.46)
			m.box(latch,Vector3(.27,.08,.29),SEAM)
			m.box(latch+Vector3.UP*.043,Vector3(.16,.015,.083),DARK)
		for k in 6:
			m.box(p+Vector3(side*.72,2.001,.36+.15*k),Vector3(.43,.012,.068),"d7b473",Vector3(0,.28,0))
		m.box(p+Vector3(side*.59,.61,1.72),Vector3(.43,.13,.058),DARK)
		m.box(p+Vector3(side*.59,.65,1.76),Vector3(.25,.038,.02),AMBER)
	m.box(p+Vector3(-.56,1.39,1.68),Vector3(.38,.23,.02),"c2bdaa")


func build(run) -> void:
	rng.seed = run.site.hash()
	palette = PALETTE[run.site]
	var space := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("100d20")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9fb4d2")
	env.ambient_light_energy = .53
	_horizon(run)
	space.environment = env
	add_child(space)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-36,-122,0)
	sun.light_color = Color({"cinder":"ffbd89","mire":"fff1bc","vellum":"fff5ec"}[run.site])
	sun.light_energy = 1.14
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 37.
	sun.shadow_blur = 1.25
	_weather(run.site)
	add_child(terrain)
	terrain.setup(run,palette)
	add_child(jumper)
	dust_material.shader = preload("res://surface/downwash.gdshader")
	dust_material.set_shader_parameter("grain",SectorArt.vapor())
	dust_material.set_shader_parameter("tint",Color({"cinder":"dfa069","mire":"94c8ba","vellum":"d4efff"}[run.site]))
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(15,15)
	dust.mesh = sheet
	dust.material_override = dust_material
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	add_child(pad)
	if run.pad:
		_platform(run)
	for light in [flash,blast]:
		add_child(light)
		light.light_color = Color("ffad5a")
		light.light_energy = 0.
		light.omni_range = 6.5
	add_child(pilot)
	pilot.assemble("pilot")


func _platform(run) -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(19,22)
	floor_mesh.position.z = -1.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://surface/deck.gdshader")
	mat.set_shader_parameter("grain",SectorArt.vapor())
	mat.set_shader_parameter("dust",Color(palette[0]))
	mat.set_shader_parameter("wet",1. if run.site == "mire" else .42)
	plane.material = mat
	floor_mesh.mesh = plane
	pad.add_child(floor_mesh)
	var m := Parts.new()
	for i in range(3,run.blocks.size()):
		var shell := Parts.new()
		_container(shell,run.blocks[i],palette[4] if i%2 == 0 else "4d5261")
		crates.append(shell.build(pad))
	# Open approaches on all four sides of the landing apron.
	for side in [-1,1]:
		for z in [-11.,-4.,3.,7.]:
			var x: float = (3.61 if z != -4. else 7.3)*side
			var base := Vector3(x,0,z)
			m.pipe(base,base+Vector3.UP*.24,.43,IRON)
			m.pipe(base+Vector3.UP*.24,base+Vector3.UP*.29,.33,AMBER)
			_vapor(base+Vector3.UP*.34,Vector2(1.6,1.6),palette[1],true)
			if side == 1 or z < -5:
				_vapor(base+Vector3.UP*1.87,Vector2(2.03,3.96),palette[2],false)
		for j in 4:
			var prev := Vector3(3.32*side,.05,8.)
			for i in 44:
				var a := i*.25
				var p := Vector3(side*(3.18-.19*j+sin(a+j)*.54),.042+j*.016,8-i*.163+cos(a)*.64)
				m.pipe(prev,p,.059+j*.011,DARK)
				prev = p
		for i in 95:
			var p := Vector3(side*rng.randf_range(2.7,9.),.03,rng.randf_range(-13,8.))
			var size := rng.randf_range(.036,.195)
			m.box(p,Vector3(size,size*.66,size*1.6),IRON if i%2 else SEAM,Vector3(i*.7,i*.49,0))
			if i%6 == 0:
				_detail(m,p,run.site)
		_lamp(Vector3(4.15*side,3.05,4.),palette[1],4.2,9.)
		_lamp(Vector3(5.44*side,2.8,-8.),palette[1],3.6,8.)
		m.box(Vector3(3.63*side,1.74,-11.),Vector3(.095,3.46,.13),COLD)
		m.box(Vector3(1.77*side,.08,8.16),Vector3(3.45,.16,.34),IRON)
		m.box(Vector3(1.77*side,.167,8.16),Vector3(3.21,.026,.045),COLD)
	m.box(Vector3(0,3.49,-11.),Vector3(7.21,.12,.11),COLD)
	_lamp(Vector3(0,3.8,-9.),palette[3],7.,13.)
	_lamp(Vector3(.4,3.5,1.4),palette[3],4.,8.)
	m.build(pad)


func _detail(m, at: Vector3, site: String) -> void:
	if site == "cinder":
		m.box(at,Vector3(.39,.05,.09),"ff501566",Vector3(0,at.x,0))
		return
	for i in 7:
		var s := rng.randf_range(.22,.85)
		var rot := Vector3(rng.randf_range(-.76,.76),i,rng.randf_range(-.94,.94))
		if site == "mire":
			m.oval(at+Vector3.UP*s*.23,Vector3(.12,s,.25),"598739" if i%2 else "45c59ea5",rot)
		else:
			m.box(at+Vector3.UP*s*.26,Vector3(.147,s,.134),"8edbffb0",rot)


func _effect(e: Array, terrain_height: float) -> void:
	var p := Vector3(e[1].x,1.22+terrain_height,e[1].y)
	var m := Parts.new()
	var duration := .095
	match e[0]:
		"gun","flak":
			var target := Vector3(e[2].x,1.1+terrain_height,e[2].y)
			flash.position = p + p.direction_to(target)*1.13 + pilot.basis.x*.225
			flash.light_energy = 8.
			shake = .04 if e[0] == "gun" else .092
			if e[0]=="flak":
				duration = .145
				var line := target-flash.position
				var lateral := line.normalized().cross(Vector3.UP)
				for i in range(-4,5):
					var tip := target+lateral*line.length()*i*.055+Vector3.UP*.24*sin(4.*i)
					var start := flash.position.lerp(tip,.11+.09*absf(sin(i)))
					m.pipe(start,tip,.027,"ffe29619" if i%2 else "ff853400")
					m.pipe(flash.position,start,.048,"fff5c800")
			else:
				m.pipe(flash.position,target,.022,"ffca6c00")
			m.oval(flash.position,Vector3(.2,.18,.22),"fffbd800")
			for i in 6:
				m.pipe(flash.position,flash.position+Vector3(rng.randf_range(-.24,.24),rng.randf_range(-.23,.23),-.33),.03,AMBER)
		"strike":
			duration = .23
			shake = .11
			for j in 16:
				var dir := Vector3(sin(j*2.4),0,cos(j*2.4))
				var root := p+dir*.72-Vector3.UP*.98
				m.crystal(root,Vector3(.11,.28+.45*absf(sin(j)),.11),palette[1]+"77",Vector3(.85,j*2.4,0))
		"blast","kill","hit":
			duration = .21 if e[0] != "hit" else .11
			if e[0] == "blast":
				blast.position = p
				blast.light_energy = 27.
				shake = .23
				duration = .36
				var ground := p-Vector3.UP*.98
				# Break the fireball into a white core, secondary bursts and an ejecta curtain.
				m.oval(p,Vector3(1.55,1.63,1.55),"fff2ac00")
				for j in 48:
					var a := TAU*j/48.
					var radial := Vector3(sin(a),0,cos(a))
					var end := Vector3(sin(a+.129),0,cos(a+.129))
					m.pipe(ground+radial*3.75,ground+end*3.75,.023,"ffad5200")
					var jet := radial*(1.18+absf(sin(j*4.))*2.1)+Vector3.UP*(.3+3.33*absf(cos(j*4.)))
					m.pipe(ground+jet*.67,ground+jet,.018,"ffbb5500")
					m.rock(ground+jet,Vector3(.11,.18,.13),"63372a",Vector3(.84,a,0))
					if j%2==0:
						var d := absf(sin(j*2.1))
						var at := ground+radial*(.56+.64*d)+Vector3.UP*(.4+1.29*absf(sin(j*1.7)))
						m.rock(at,Vector3(.94,1.32,.95),"ff541229" if d>.6 else "ffbc4110",Vector3(.42,a,.2))
						m.oval(at+radial*.28,Vector3(.48,.82,.55),"ffda6400")
					if j%3==0:
						var size := .65+.73*absf(sin(4.43*j))
						m.rock(ground+radial*2.26,Vector3(size,.46,size),"815440b3",Vector3(.1,a,.14))
						m.rock(ground+radial*1.18+Vector3.UP*(1.65+size),Vector3(size,size*.94,size),"543533bb",Vector3(.5,a,.19))
			for i in (7 if e[0] == "hit" else 23):
				var dir := Vector3(rng.randf_range(-1,1),rng.randf_range(-.7,1.),rng.randf_range(-1,1))
				dir *= duration*6.
				m.pipe(p+dir*.48,p+dir,.029,AMBER if i%2 else "ffdf9700")
		"hurt":
			shake = .16
			return
		_:
			return
	var node := m.build(self)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effects.append([node,duration,p if e[0]=="blast" else null])


func _sample_case() -> MeshInstance3D:
	var m := Parts.new(true)
	m.box(Vector3(0,.18,0),Vector3(.68,.38,.43),DARK)
	m.box(Vector3(0,.35,0),Vector3(.7,.05,.46),COLD)
	m.box(Vector3(0,.41,0),Vector3(.72,.09,.48),IRON)
	for side in [-1.,1.]:
		m.box(Vector3(.24*side,.23,0),Vector3(.07,.47,.51),SEAM)
		m.box(Vector3(0,.21,.22*side),Vector3(.19,.08,.028),COLD)
	m.pipe(Vector3(0,.45,0),Vector3(0,.54,0),.115,DARK)
	m.pipe(Vector3(0,.54,0),Vector3(0,.71,0),.078,COLD)
	return m.build(self)


func _shell(pulse: bool) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 48
	shape.rings = 14
	shape.is_hemisphere = true
	shape.radius = 1.
	shape.height = 1.
	var node := MeshInstance3D.new()
	node.mesh = shape
	var material := ShaderMaterial.new()
	material.shader = preload("res://surface/field_energy.gdshader")
	material.set_shader_parameter("pulse",pulse)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _boost(run) -> void:
	if run.dash<=0.:
		if jets:
			jets.hide()
		return
	if not jets:
		var m := Parts.new()
		for side in [-1.,1.]:
			var p := Vector3(.27*side,1.13,.24)
			m.pipe(p,p+Vector3.BACK*.19,.18,SEAM)
			for i in 7:
				var a := TAU*i/7.
				var offset := Vector3(sin(a),cos(a),0)*.072
				var tip := p+Vector3(.19*side,-.43,1.18+sin(3.*i)*.38)
				m.pipe(p+offset,tip,.028,COLD)
				m.pipe(p+offset,p+offset+Vector3.BACK*.62,.049,"ddffff00")
				var spark := tip+Vector3(.18*sin(i),.19*cos(i),.6)
				m.pipe(spark,spark+Vector3.BACK*.33,.018,"32baff00")
		jets = m.build(self)
		jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jets.show()
	jets.position = pilot.position
	jets.rotation.y = atan2(-run.drift.x,-run.drift.y)
	jets.scale.z = .32+.78*sin(PI*run.dash/.21)


func _supplies(run) -> void:
	var active := {}
	for drop in run.drops:
		active[drop.at] = true
	for drop in caches.keys():
		if not active.has(drop) or run.pos.distance_to(run.base+drop)>32.:
			caches[drop].queue_free()
			caches.erase(drop)
	for drop in run.drops:
		var p: Vector2 = drop.at+run.base
		if p.distance_to(run.pos)>32.:
			continue
		var key: Vector2 = drop.at
		if not caches.has(key):
			var m := Parts.new()
			m.box(Vector3.ZERO,Vector3(.64,.33,.42),DARK)
			for x in [-.21,0.,.21]:
				m.box(Vector3(x,0,0),Vector3(.061,.38,.46),AMBER)
			m.pipe(Vector3.UP*.2,Vector3.UP*.92,.024,AMBER)
			caches[key] = m.build(self)
		caches[key].position = Vector3(p.x,run.height(p)+.25,p.y)


func _beacon(run) -> void:
	if run.beacon_time<=0.:
		if beacon:
			beacon.visible = false
			dome.hide()
		return
	if not beacon:
		var m := Parts.new()
		var mint := "46ffc300"
		m.pipe(Vector3.ZERO,Vector3.UP*.23,.66,DARK)
		m.pipe(Vector3.UP*.2,Vector3.UP*.93,.18,mint)
		m.pipe(Vector3.UP*.87,Vector3.UP*1.03,.37,SEAM)
		for i in 48:
			var a := TAU*i/48.
			var b := a+TAU/55.
			var arm: Vector3 = Vector3(sin(a),0,cos(a))*run.BEACON_RADIUS
			var end: Vector3 = Vector3(sin(b),0,cos(b))*run.BEACON_RADIUS
			m.pipe(arm,end,.047,mint)
			if i%4==0:
				m.pipe(arm,arm+Vector3.UP*.32,.039,mint)
		for j in 6:
			var arm := Vector3(sin(j*PI/3),0,cos(j*PI/3))
			m.pipe(arm*.37,arm*.89+Vector3.UP*.44,.14,SEAM)
			m.pipe(arm*.89+Vector3.UP*.44,arm*.89+Vector3.UP*.75,.11,mint)
		dome = _shell(false)
		beacon = m.build(self)
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var point: Vector2 = run.base+run.beacon_at
	beacon.visible = point.distance_to(run.pos)<32.
	beacon.position = Vector3(point.x,run.height(point)+.09,point.y)
	beacon.rotation.y = run.elapsed*.42
	dome.visible = beacon.visible
	dome.position = beacon.position
	dome.scale = Vector3(run.BEACON_RADIUS,2.6,run.BEACON_RADIUS)
	dome.material_override.set_shader_parameter("phase",run.elapsed*.68)


func _pulse_wave(run) -> void:
	if run.pulse_time<=0.:
		if wave:
			wave.visible = false
			front.hide()
		return
	if not wave:
		var m := Parts.new()
		for j in 48:
			var a := TAU*j/48.
			var b := a+TAU/52.
			m.pipe(Vector3(sin(a),0,cos(a)),Vector3(sin(b),0,cos(b)),.006,COLD)
			for band in [Vector3(.82,.027,.82),Vector3(.92,-.019,.92)]:
				m.pipe(Vector3(sin(a)*band.x,band.y,cos(a)*band.z),Vector3(sin(b)*band.x,band.y,cos(b)*band.z),.003,"388dff00")
		front = _shell(true)
		wave = m.build(self)
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var point: Vector2 = run.base+run.pulse_at
	var radius: float = maxf(.1,run.pulse_progress()*run.PULSE_RANGE)
	wave.visible = true
	wave.position = Vector3(point.x,run.height(point)+.68,point.y)
	wave.scale = Vector3(radius,12.,radius)
	front.show()
	front.position = wave.position-Vector3.UP*.59
	front.scale = Vector3(radius,1.72,radius)
	front.material_override.set_shader_parameter("phase",run.pulse_progress())


func update(run, cam: Camera3D, dt: float, aspect: float) -> void:
	var climate: Color = run.Atlas.weights(run.atlas.field(run.atlas.point(run.pos-run.base)))
	skyline.set_shader_parameter("habitat",Vector4(climate.r,climate.g,climate.b,climate.a))
	if terrain.last != run.origin:
		var landing: Vector2 = run.base+run.bay.PAD
		jumper.position = Vector3(landing.x,run.height(landing),landing.y)
		pad.position = Vector3(run.base.x,0,run.base.y)
		pad.visible = run.base.length() < 56.
		terrain.sync(run)
		for item in effects:
			item[1] = 0.
	terrain.update(run)
	for item in effects.duplicate():
		item[1] -= dt
		if item[1] <= 0:
			item[0].queue_free()
			effects.erase(item)
		elif item[2]!=null:
			# Let the ejecta climb as the flash cools. Scale about the impact.
			var age: float = .36-item[1]
			var scale_y := 1.+age*1.65
			item[0].scale.y = scale_y
			item[0].position.y = (1.-scale_y)*(item[2].y-.98)+age*age*2.
	for i in plumes.size():
		plumes[i].set_shader_parameter("clock",run.elapsed+i*3.)
	flash.light_energy = maxf(0,flash.light_energy-86*dt)
	blast.light_energy = maxf(0,blast.light_energy-78*dt)
	stride += run.velocity.length()*dt*3.6
	dust.visible = false
	jumper.workshop.refresh(run.bay,dt)
	pilot.pose(run.pos,run.face,stride,run.velocity.length()>.1,maxf(0.,flash.light_energy-1.32)*.12,0.)
	pilot.position.y = run.height(run.pos)
	pilot.loadout(run.bay.plans.get("rig",0)==1,run.weapon==1)
	var alive := {}
	for u in run.units+run.herd:
		if u.pos.distance_squared_to(run.pos) > 24.*24.:
			continue
		if not actors.has(u.id):
			if u.has("species") or u.has("alarm"):
				var animal := Creature.new()
				add_child(animal)
				animal.assemble(run.site,u.has("species"))
				actors[u.id] = animal
			else:
				var model := Suit.new()
				add_child(model)
				model.assemble("guard" if u.heavy else "scout")
				actors[u.id] = model
		alive[u.id] = true
		var unit = actors[u.id]
		unit.visible = true
		if unit is Creature:
			unit.animate(u,run)
		else:
			unit.pose(u.pos,u.face,u.stride,u.wind <= 0,u.flash*4.,u.wind)
			unit.position.y = run.height(u.pos)
	_boost(run)
	if not run.drops.is_empty() or not caches.is_empty():
		_supplies(run)
	_pulse_wave(run)
	_beacon(run)
	for cache in run.caches.values():
		if cache.pos.distance_squared_to(run.pos)>24.*24.:
			continue
		if not actors.has(cache.tile):
			actors[cache.tile] = _sample_case()
		alive[cache.tile] = true
		actors[cache.tile].position = Vector3(cache.pos.x,run.height(cache.pos),cache.pos.y)
	for key in actors.keys():
		if not alive.has(key):
			actors[key].queue_free()
			actors.erase(key)
	for e in run.events:
		_effect(e,run.height(e[1]))
	shake = move_toward(shake,0.,dt*.55)
	var anchor := pilot.position
	drift.set_shader_parameter("focus",anchor+Vector3.UP*1.4)
	drift.set_shader_parameter("clock",run.elapsed)
	if not run.pad or run.base.length() > 17.:
		flash.position = anchor+Vector3(.6,2.13,1.12) if flash.light_energy < 1.4 else flash.position
		flash.light_energy = maxf(1.32,flash.light_energy)
	var zoom := minf(1.66,clampf(.92/aspect,1.,1.32)*distance)
	# Pulling back raises the camera into the original tactical overview.
	var high := smoothstep(1.,1.55,distance)
	var arm := Vector3(0,lerpf(3.22,7.25,high),5.64).rotated(Vector3.UP,yaw)
	var aim := Vector3(0,1.08*(1.-high),-lerpf(2.35,3.66,high)).rotated(Vector3.UP,yaw)
	# Keep the lens above the slope behind the player, including steep caldera rims.
	for i in range(1,5):
		var t := i*.25
		var floor_y: float = run.height(run.pos+Vector2(arm.x,arm.z)*t*zoom)
		arm.y = maxf(arm.y,(floor_y+.49-anchor.y)/(zoom*t))
	cam.position = anchor + arm*zoom + Vector3(sin(run.elapsed*97.),cos(run.elapsed*81.),0)*shake
	var toward := Vector2(arm.x,arm.z).normalized()
	var clearance := lerpf(5.86*zoom,1.61,high)
	for i in crates.size():
		var blocked = run._hit(run.blocks[i+3].grow(.22),run.pos,run.pos+toward*clearance)
		crates[i].visible = blocked == null
	jumper.visible = run.pos.distance_to(run.base+run.bay.PAD)<62.
	for i in 3:
		if run._hit(run.blocks[i].grow(.28),run.pos,run.pos+toward*maxf(3.1,clearance))!=null:
			jumper.visible = false
			break
	cam.look_at(anchor+aim*zoom)
	for material in [terrain.grove.material,terrain.grove.organic]:
		material.set_shader_parameter("pilot",anchor+Vector3.UP)
		material.set_shader_parameter("protect_view",true)


func _weather(site: String) -> void:
	var wind := {"mire":Vector3(.34,.21,-.14),"cinder":Vector3(.88,.96,.18),"vellum":Vector3(-.92,-1.61,.12)}
	var colors := {"mire":"b7f893","cinder":"ff8328","vellum":"e4f7ff"}
	drift.shader = preload("res://surface/drift.gdshader")
	drift.set_shader_parameter("flow",wind[site])
	drift.set_shader_parameter("tint",Color(colors[site]))
	var quad := QuadMesh.new()
	quad.size = Vector2(.063,.096) if site!="mire" else Vector2(.093,.093)
	quad.material = drift
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = quad
	batch.instance_count = 870 if site=="vellum" else 430
	var weather := RandomNumberGenerator.new()
	weather.seed = site.hash()
	for i in batch.instance_count:
		var p := Vector3(weather.randf()*32.,weather.randf()*10.,weather.randf()*32.)
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
	var flakes := MultiMeshInstance3D.new()
	flakes.multimesh = batch
	flakes.custom_aabb = AABB(Vector3(-38,-38,-38),Vector3.ONE*76.)
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)

func approach(run, cam: Camera3D, t: float, aspect: float, services := false, dt := 0., returning := false) -> void:
	for material in [terrain.grove.material,terrain.grove.organic]:
		material.set_shader_parameter("protect_view",false)
	var p: Vector2 = run.base+run.bay.PAD
	var floor_pos := Vector3(p.x,run.height(p),p.y)
	var lift := 1.-smoothstep(0.,.52,t)
	for unit in actors.values():
		unit.visible = false
	# The cinematic camera crosses the pad's container row.
	for crate in crates:
		crate.visible = false
	dust.visible = t>.18 and t<.84
	if dust.visible:
		dust.position = floor_pos+Vector3.UP*.13
		dust_material.set_shader_parameter("phase",t)
	jumper.visible = true
	jumper.position = floor_pos+Vector3(0,lift*11.,lift*4.)
	jumper.rotation.z = .08*lift*sin(t*12.)
	jumper.deploy(t)
	jumper.workshop.refresh(run.bay,dt)
	var dressing: bool = services and run.bay.page==1
	pilot.visible = dressing or (t>.81 and not services)
	if dressing:
		var stand := p+Vector2(-1.93,-4.94)
		pilot.pose(stand,Vector2(.61,-.79),0.,false,0.,0.)
		pilot.position.y = run.height(stand)
		pilot.loadout(run.bay.plans.get("rig",0)==1,run.weapon==1)
	elif pilot.visible:
		var progress := smoothstep(.81,1.,t)
		var pilot_pos := Vector2(p.x,lerpf(p.y-2.49,run.base.y+5.,progress))
		pilot.pose(pilot_pos,Vector2.DOWN if returning else Vector2.UP,progress*9.,true,0.,0.)
		pilot.position.y = maxf(run.height(pilot_pos),floor_pos.y+.76-.25*(p.y-pilot_pos.y-2.36))
		pilot.loadout(run.bay.plans.get("rig",0)==1,run.weapon==1)
	var zoom := maxf(1.,.97/aspect)
	var focus := jumper.position+Vector3.UP*1.26
	var angle := -.72+.56*smoothstep(.04,.91,t)
	cam.h_offset = 0.
	cam.v_offset = 0.
	if not services:
		bay_range = 0.
		cam.position = focus+Vector3(0,3.38,-11.56).rotated(Vector3.UP,angle)*zoom
		cam.look_at(focus)
		return
	# Centre each workstation in the available area beside the service panel.
	var wide := aspect>1.24
	var aims := [Vector3(0,1.36,-1.7),Vector3(-2.02,1.,-4.94),
		Vector3(2.37,1.32,-3.63),Vector3(0,1.72,-2.1),Vector3(-2.22,1.47,-3.66),Vector3(0,1.54,-2.91)]
	var target: Vector3 = aims[run.bay.page]
	var range_m: float = [12.7,3.29,4.6,3.5,4.3,7.1][run.bay.page]
	var weight := 1. if bay_range==0. or dt==0. else 1.-exp(-dt*9.)
	bay_focus = bay_focus.lerp(target,weight)
	bay_range = lerpf(bay_range,range_m,weight)
	focus = floor_pos+bay_focus
	var space := maxf(.3,aspect-.84) if wide else maxf(.23,1.-655./maxf(870.,568./aspect))
	var reach := bay_range*(maxf(1.,1.02/space) if wide else maxf(.54/space,1.05/aspect))
	var arm := Vector3(-bay_focus.x*.073,.165,-1.).normalized()
	cam.position = focus+arm*reach
	cam.look_at(focus)
	var half_height := reach*tan(deg_to_rad(cam.fov*.5))
	if wide:
		# Pivot in the aisle so the raised cabinet lids never cross the lens.
		cam.rotate_object_local(Vector3.UP,atan(.81*half_height/reach))
	else:
		cam.v_offset = -(1.-space)*half_height
