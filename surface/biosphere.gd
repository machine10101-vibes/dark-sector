extends Node3D
const Parts := preload("res://surface/parts.gd")
const STONES := {"cinder":["393344","603c39"],"mire":["283932","535337"],"vellum":["467393","a3c5dc"]}
var grove := preload("res://surface/grove.gd").new()
var tiles := {}
var ground := {}
var harvest := {}
var prints := PackedVector4Array()
var footprint := 0
var step := 0
var previous_base := Vector2.ZERO
var material := ShaderMaterial.new()
var last := Vector2i(99999,99999)


func setup(run, palette: Array) -> void:
	prints.resize(8)
	prints.fill(Vector4(0,0,-100.,0))
	material.shader = preload("res://surface/soil.gdshader")
	material.set_shader_parameter("grain",SectorArt.vapor())
	material.set_shader_parameter("dust",Color(palette[0]))
	material.set_shader_parameter("mineral",Color(palette[1]))
	material.set_shader_parameter("hot",run.site == "cinder")
	material.set_shader_parameter("wet",run.site == "mire")


func update(run) -> void:
	if previous_base!=run.base:
		var delta: Vector2 = run.base-previous_base
		for i in prints.size():
			prints[i] += Vector4(delta.x,delta.y,0.,0.)
		previous_base = run.base
	var stride := floori(run.traveled*3.6/PI)
	if stride!=step:
		step = stride
		var along: Vector2 = run.velocity.normalized()
		var p: Vector2 = run.pos+along.orthogonal()*(.147 if step%2 else -.147)
		prints[footprint] = Vector4(p.x,p.y,run.elapsed,along.angle())
		footprint = (footprint+1)%prints.size()
	material.set_shader_parameter("tracks",prints)
	material.set_shader_parameter("clock",run.elapsed)
	material.set_shader_parameter("walker",run.pos)
	for batch in harvest.values():
		for sample in batch:
			sample.mesh.visible = not sample.site.done and run.remaining(sample.site.resource.id)>0


func sync(run) -> void:
	if last == run.origin:
		return
	last = run.origin
	# A wider, undecorated terrain ring keeps the horizon filled while
	# the camera swings around or the player crosses a streaming seam.
	for key in ground.keys():
		if (key-run.origin).length_squared() > 8:
			ground[key].queue_free()
			ground.erase(key)
	for z in range(-2,3):
		for x in range(-2,3):
			var key: Vector2i = run.origin+Vector2i(x,z)
			var center := Vector2(x,z)*float(run.TILE)
			if not ground.has(key):
				var patch := Node3D.new()
				add_child(patch)
				ground[key] = patch
				_land(run,patch,center)
			ground[key].position = Vector3(center.x,0,center.y)
	for key in tiles.keys():
		if not run.regions.has(key):
			tiles[key].queue_free()
			tiles.erase(key)
			harvest.erase(key)
	for key in run.regions:
		var local := Vector2((key-run.origin)*run.TILE)
		if not tiles.has(key):
			var node := Node3D.new()
			add_child(node)
			tiles[key] = node
			harvest[key] = []
			_scatter(run,node,local,run.regions[key])
		tiles[key].position = Vector3(local.x,0,local.y)


func _land(run, node: Node3D, local: Vector2) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var blends := PackedColorArray()
	var indices := PackedInt32Array()
	var n: int = run.TILE
	for z in n+1:
		for x in n+1:
			var p := Vector2(x,z)-Vector2.ONE*n*.5
			var d: Vector2 = local+p-run.base
			var globe: Vector3 = run.atlas.point(d)
			var blend: Color = run.Atlas.weights(run.atlas.field(globe))
			blends.append(blend)
			var h: float = run.vertex_height(d,globe,blend)
			verts.append(Vector3(p.x,h-.055,p.y))
			if x == n or z == n:
				continue
			var a := z*(n+1)+x
			for j in [a,a+1,a+n+1,a+1,a+n+2,a+n+1]:
				indices.append(j)
	for i in verts.size():
		var x := i%(n+1)
		var dx := verts[i - int(x>0)].y - verts[i+int(x<n)].y
		var dz := verts[i-n-1 if i>n else i].y - verts[i+n+1 if i<n*(n+1) else i].y
		# Match central differences on both sides of streaming seams.
		var pos := local+Vector2(verts[i].x,verts[i].z)
		if x == 0 or x == n:
			dx = run.height(pos-Vector2.RIGHT)-run.height(pos+Vector2.RIGHT)
		if i <= n or i >= n*(n+1):
			dz = run.height(pos-Vector2.DOWN)-run.height(pos+Vector2.DOWN)
		normals.append(Vector3(dx,2.,dz).normalized())
	var surface := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = blends
	arrays[Mesh.ARRAY_INDEX] = indices
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var terrain := MeshInstance3D.new()
	terrain.mesh = surface
	terrain.material_override = material
	node.add_child(terrain)


func _scatter(run, node: Node3D, local: Vector2, region: Dictionary) -> void:
	grove.scatter(run,node,local,region)
	var rng := RandomNumberGenerator.new()
	rng.seed = region.seed
	var m := Parts.new()
	var outcrop: Dictionary = run.outcrops.get(region.tile,{})
	var den := Vector2.INF
	for unit in run.units:
		if unit.tile == region.tile and unit.has("species"):
			den = unit.home
			break
	if not outcrop.is_empty():
		var q: Vector2 = outcrop.pos-local
		var extra := Parts.new()
		_deposit(extra,Vector3(q.x,run.height(outcrop.pos),q.y),run.site)
		_collectible(node,region.tile,outcrop,extra)
	for i in 139:
		var point: Vector2 = Vector2(rng.randf()-.5,rng.randf()-.5)*run.TILE
		var p := point+local
		if p.distance_to(run.base+run.bay.PAD)<5.5:
			continue
		if run.pad and (p-run.base).abs().x < 10. and absf(p.y-run.base.y)<12.:
			continue
		if p.distance_to(region.pos)<2. or p.distance_to(run.base+Vector2(0,5))<1.3:
			continue
		if p.distance_squared_to(den)<3.25 or (not outcrop.is_empty() and p.distance_to(outcrop.pos)<1.47):
			continue
		var at := Vector3(point.x,run.height(p)-.08,point.y)
		var size := rng.randf_range(.14,.62)
		if i%6 == 0:
			size *= 2.45
		var rot := Vector3(rng.randf_range(-.4,.4),rng.randf()*TAU,rng.randf_range(-.46,.46))
		var zone: Dictionary = run.atlas.biome(p-run.base)
		if i%29 == 0 and p.distance_to(run.base+Vector2(0,5))>2. and p.distance_to(region.pos)>3.:
			_habitat(m,at,run.site,zone.id,rot.y,.71+size*.42)
		var ink_stone: String = STONES[run.site][i%2] if i%3 else zone.color
		if zone.id in ["obsidian","blue_resin","cryosalt"]:
			size *= .62
		m.rock(at,Vector3(1.45,.93,1.)*size,ink_stone,rot)
		# Reeds and low ground cover gather at the foot of larger stones.
		if run.site == "mire" and size > .41:
			for k in 3:
				var angle := rot.y+2.09*k
				var clump := at+Vector3(sin(angle),0,cos(angle))*.52*size
				for j in 4:
					var tilt := Vector3(.26+.23*j,angle+j*2.39,.24)
					var length := size*(.62+.18*sin(point.x+j))
					m.reed(clump,length,tilt)
		if i%4 != 0 and not (zone.id == "lamp_lichen" and i%9 == 1):
			continue
		if _special(m,zone.id,at,size,rot,i):
			continue
		match run.site:
			"mire":
				# Botanical variation must not advance the region scatter RNG.
				var phase := point.x*2.3+point.y
				var tall := sin(phase) > .28
				var length := size*(2.26 if tall else 1.46)
				for j in 10:
					rot.y += 2.4
					rot.x = .04+.101*j+.15*sin(j+phase)
					var blade := length*(.79+.26*sin(j*7.2+phase))
					var ink: String = ["34734a","779737","236553","a4a948"][(j+i/4)%4]
					m.leaf(at,blade*(.16 if tall else .27),blade,ink,rot)
				if cos(phase) > .44:
					var bud := at+Vector3.UP*length*1.08
					m.pipe(at,bud,size*.045,"829849")
					for j in 5:
						m.leaf(bud,size*.19,size*.41,"fa803995" if j%2 else "ffd98579",Vector3(.66,j*1.257,0))
			"vellum":
				for j in 5:
					rot.y += 1.7
					rot.x += .16
					m.crystal(at,Vector3(.37,1.36+.54*sin(j*1.65),.34)*size,"69bada" if j%2 else "c5eaff",rot)
			"cinder":
				for j in 4:
					var tip := at+Vector3(.24*j,rng.randf_range(.34,1.4),.19*j)*size
					var foot := at+Vector3(.24*j,-.12,.19*j)*size
					m.crystal(foot,Vector3(size*.59,tip.y-foot.y,size*.55),STONES.cinder[j%2],rot)
					if j%2 == 0:
						m.crystal(foot,Vector3(.26,.79,.24)*size,"ff61166a",Vector3(.62,rot.y+j,0))
	var mark: Vector2 = region.pos-local
	var root := Vector3(mark.x,run.height(region.pos),mark.y)
	if region.has("resource"):
		var crop := Parts.new()
		_landmark(crop,root,"ridge",run.site,region.resource)
		_collectible(node,region.tile,region,crop)
		# Leave a spent bed in place once the harvestable part is gone.
		for j in 6:
			var foot := root+Vector3(sin(j*2.4),0,cos(j*2.4))*.76
			m.rock(foot,Vector3(.46,.23,.39),STONES[run.site][j%2],Vector3(.12,j,.18))
		if region.kind=="vent":
			_landmark(m,root,region.kind,run.site,region.resource)
		elif region.kind=="garden":
			for j in 10:
				var a := j*2.4
				var foot := root+Vector3(sin(a),0,cos(a))*1.11
				m.leaf(foot,.34,.84,region.resource.color,Vector3(.87,a,0))
	else:
		_landmark(m,root,region.kind,run.site,{})
	m.build(node).material_override = grove.material


func _collectible(parent: Node, tile: Vector2i, site: Dictionary, parts) -> void:
	var mesh: MeshInstance3D = parts.build(parent)
	mesh.material_override = grove.material
	harvest[tile].append({"site":site,"mesh":mesh})


# Each habitat gets its own silhouette. Keep plants and outcrops in
# the existing tile batch. They are decorative cover, not collision walls.
func _special(m, id: String, p: Vector3, size: float, rot: Vector3, i: int) -> bool:
	match id:
		"obsidian":
			for j in 3:
				m.crystal(p,Vector3(.44,1.8+.7*sin(j*3.9),.28)*size,"282333" if j else "523847",Vector3(.86,j*.27+rot.y,.17))
		"sulfur":
			for j in 6:
				var q := p+Vector3(cos(j*1.047),0,sin(j*1.047))*size*.37
				m.rock(q,Vector3(.61,.92,.51)*size,"ae9231" if j%2 else "b9753a",rot)
			m.crystal(p,Vector3(.42,1.07,.42)*size,"ffe65b66",rot*.19)
		"ember_kale","rime_reed","glasswheat":
			var shade: String = {"ember_kale":"be3d2b","rime_reed":"4fada1","glasswheat":"ca9b40"}[id]
			var head: String = {"ember_kale":"ff863868","rime_reed":"c4fffaa9","glasswheat":"ffe68dad"}[id]
			for j in 7:
				var angle := rot.y+j*2.39
				var tilt := Vector3(.055+j*(.19 if id == "ember_kale" else .078),angle,.14)
				var h := size*(1.24+.36*cos(j*2.9))
				m.leaf(p,h*(.31 if id == "ember_kale" else .12),h,shade,tilt)
				if j%3 == 0:
					m.crystal(p+Basis.from_euler(tilt)*Vector3(0,h*.91,h*.25),Vector3(.13,.39,.13)*size,head,tilt)
		"blue_resin":
			for j in 5:
				var tip := p+Vector3(cos(j*2.4),.34,sin(j*2.4))*size
				m.pipe(p,tip,.06*size,"397967")
				m.rock(tip,Vector3(.82,.18,.79)*size,"69b77d",Vector3(0,j,.1))
			m.crystal(p,Vector3(.25,1.42,.25)*size,"59e7ff65",rot)
		"lamp_lichen":
			var cap := p+Vector3(.25,2.7+.69*cos(i),.1)*size
			m.pipe(p,cap,.27*size,"654e46")
			m.rock(cap-Vector3.UP*.34*size,Vector3(1.83,.29,1.76)*size,"76eda97d",rot*.13)
			for j in 6:
				var tendril := Vector3(cos(j*1.047),-.33,sin(j*1.047))*size*.65
				m.pipe(cap+tendril,cap+tendril-Vector3.UP*(.31+.27*sin(i+j))*size,.036*size,"9eefa694")
			m.rock(cap,Vector3(2.,.87,1.87)*size,"614079",rot*.13)
			for j in 4:
				var root := Vector3(cos(j*1.57),.0,sin(j*1.57))*size*.62
				m.pipe(p+root,p+Vector3.UP*size*.66,.13*size,"665644")
		"cryosalt":
			for j in 4:
				var axis := Vector3(sin(rot.y),0,cos(rot.y))
				m.crystal(p+axis*j*size*.4,Vector3(.59,.63+.25*j,.34)*size,"73d4f4" if j%2 else "c7eaf6",Vector3(.9,rot.y,.28))
		"aurora_quartz":
			for j in 4:
				var tilt := Vector3(.13*j,rot.y+j*2.4,.08)
				m.crystal(p,Vector3(.63,2.65-.48*j,.73)*size,"ae95fba3" if j%2 else "7162bb",tilt)
		_:
			return false
	return true


func _landmark(m, p: Vector3, kind: String, site: String, resource: Dictionary) -> void:
	match kind:
		"relay":
			for side in [-1,1]:
				m.pipe(p+Vector3(side*.98,-.31,0),p+Vector3(0,5.,0),.21,"91919f")
				m.box(p+Vector3(side*.99,3.67,0),Vector3(1.9,.83,.14),"27344d",Vector3(-.28,0,0))
			m.pipe(p+Vector3.UP*4.9,p+Vector3.UP*6.,.074,"92faff00")
		"ruin":
			for i in 6:
				var q := p+Vector3(sin(i*1.047),0,cos(i*1.047))*2.55
				m.box(q+Vector3.UP,Vector3(.77,3.37,.85),"585663",Vector3(.14,i,.16))
				m.box(q+Vector3.UP*2.17,Vector3(.88,.15,.96),"ff562900")
		"vent":
			for i in 4:
				var q := p+Vector3(.5*sin(i*1.57),0,.5*cos(i*1.57))
				m.pipe(q-Vector3.UP*.32,q+Vector3.UP*.74,.54,"777482")
				m.pipe(q+Vector3.UP*.74,q+Vector3.UP*.8,.39,"ffd56c00")
		"ridge":
			if resource.id in ["ember_kale","rime_reed","glasswheat","lamp_lichen","blue_resin"]:
				_special(m,resource.id,p,1.02,Vector3.ZERO,0)
				return
			var color: String = {"cinder_ore":"ff92469e","mire_peat":"92f15c99","vellum_rime":"77f6ff99",
				"obsidian":"8864b6b2","sulfur":"ffe13899","cryosalt":"6be6ff99","aurora_quartz":"b980ff66"}[resource.id]
			for i in 9:
				m.oval(p+Vector3(.58*sin(i),0,.63*cos(i)),Vector3(.8,.66,.64),STONES[site][i%2])
				m.crystal(p+Vector3(.38*sin(i),-.05,.35*cos(i)),Vector3(.35,1.02+.67*absf(sin(i)),.34),color,Vector3(.54*sin(i),i,.69*cos(i)))


# Silhouettes are deliberately different from the central survey seam.
func _deposit(m, p: Vector3, site: String) -> void:
	for j in 7:
		var arm := Vector3(cos(j*2.4),0,sin(j*2.4))
		var foot := p+arm*(.38+.09*sin(j))
		var h := .57+.38*cos(j*7.1)
		match site:
			"cinder":
				m.rock(foot+Vector3.UP*h*.34,Vector3(.51,h+.36,.55),"978270",Vector3(.25,j,.3))
				for k in 3:
					var pore := foot+arm*.23+Vector3.UP*(.11+.15*k)
					m.oval(pore,Vector3(.105,.073,.12),"402b2a")
			"mire":
				var tip := foot+Vector3.UP*(h+.45)
				m.pipe(foot,tip,.075,"457f67")
				m.oval(tip,Vector3(.31,.56,.32),"87efbd99",Vector3(.1,j,.34))
				m.pipe(tip,p+Vector3.UP*.84,.023,"e4ffb698")
				m.leaf(foot,.32,.83,"449955",Vector3(.69,j,0))
			"vellum":
				m.crystal(foot,Vector3(.47,h+.37,.52),"2e829e",Vector3(.37,j,.13))
				m.oval(foot+Vector3.UP*(h*.6+.21),Vector3(.32,.43,.35),"a6fbff65")


func _habitat(m, p: Vector3, site: String, id: String, angle: float, size: float) -> void:
	match site:
		"cinder":
			# Fractured basalt pipes with cooling bands at the rim.
			for j in 5:
				var q := p+Vector3(sin(angle+j*2.4),-.3,cos(angle+j*2.4))*size*.42
				var h := size*(1.1+.83*cos(j*1.7+angle))*(.47 if id=="obsidian" else 1.)
				var tip := q+Vector3.UP*h
				m.pipe(q,tip,.48*size,"4b3031" if j%2 else "3d303a")
				m.pipe(tip,tip+Vector3.UP*.042,.44*size,"fac95789" if id=="sulfur" else "d957347f")
				m.pipe(tip+Vector3.UP*.042,tip+Vector3.UP*.113,.49*size,"342532")
		"mire":
			# Buttress roots spread above the waterline. Stagger the canopy.
			var crown := p+Vector3(.21*sin(angle),1.68+.36*cos(angle),.21*cos(angle))*size
			m.pipe(p,crown,.24*size,"514736")
			for j in 7:
				var a := angle+2.398*j
				var dir := Vector3(sin(a),0,cos(a))
				var arch := p+(dir*.52+Vector3.UP*.56)*size
				m.pipe(p+Vector3.UP*.86*size,arch,.13*size,"655436")
				m.pipe(arch,p+(dir*.89-Vector3.UP*.27)*size,.098*size,"3e3b33")
				var bud := crown+(dir*.57+Vector3.UP*.17*cos(j))*size
				m.pipe(crown-Vector3.UP*.39*size,bud,.088*size,"614634")
				m.leaf(bud,.51*size,1.1*size,"357851" if j%2 else "729337",Vector3(1.45,a,0))
				m.leaf(bud,.48*size,.89*size,"44956d",Vector3(.95,a+.42,0))
				m.pipe(bud,bud-Vector3.UP*.52*size,.03,"8eb455")
		"vellum":
			# Tilted bands of glacial ice with suspended mineral inclusions.
			for j in 5:
				var axis := Vector3(sin(angle),0,cos(angle))
				var q := p+axis*(j-2)*.37*size
				var h := (.79+.74*cos((j-2)*.84))*size
				var rot := Vector3(.16,angle,-.31)
				m.crystal(q,Vector3(.59,h*1.54,.48),"5686be",rot)
				m.crystal(q+axis*.065,Vector3(.51,h*1.61,.42),"c5e7ff",rot)
