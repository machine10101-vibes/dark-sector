extends Node3D
const Parts := preload("res://surface/parts.gd")
const STONES := {"cinder":["393344","603c39"],"mire":["283932","535337"],"vellum":["467393","a3c5dc"]}
var tiles := {}
var ground := {}
var material := ShaderMaterial.new()
var last := Vector2i(99999,99999)


func setup(run, palette: Array) -> void:
	material.shader = preload("res://surface/soil.gdshader")
	material.set_shader_parameter("grain",SectorArt.vapor())
	material.set_shader_parameter("dust",Color(palette[0]))
	material.set_shader_parameter("mineral",Color(palette[1]))
	material.set_shader_parameter("hot",run.site == "cinder")
	material.set_shader_parameter("wet",run.site == "mire")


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
	for key in run.regions:
		var local := Vector2((key-run.origin)*run.TILE)
		if not tiles.has(key):
			var node := Node3D.new()
			add_child(node)
			tiles[key] = node
			_scatter(run,node,local,run.regions[key])
		tiles[key].position = Vector3(local.x,0,local.y)


func _land(run, node: Node3D, local: Vector2) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var n: int = run.TILE
	for z in n+1:
		for x in n+1:
			var p := Vector2(x,z)-Vector2.ONE*n*.5
			var h: float = run.height(local+p)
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
	arrays[Mesh.ARRAY_INDEX] = indices
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var terrain := MeshInstance3D.new()
	terrain.mesh = surface
	terrain.material_override = material
	node.add_child(terrain)


func _scatter(run, node: Node3D, local: Vector2, region: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = region.seed
	var m := Parts.new()
	for i in 139:
		var point: Vector2 = Vector2(rng.randf()-.5,rng.randf()-.5)*run.TILE
		var p := point+local
		if run.pad and (p-run.base).abs().x < 10. and absf(p.y-run.base.y)<12.:
			continue
		if p.distance_to(region.pos)<2. or p.distance_to(run.base+Vector2(0,5))<1.3:
			continue
		var at := Vector3(point.x,run.height(p)-.08,point.y)
		var size := rng.randf_range(.14,.62)
		if i%6 == 0:
			size *= 2.45
		var rot := Vector3(rng.randf_range(-.4,.4),rng.randf()*TAU,rng.randf_range(-.46,.46))
		m.rock(at,Vector3(1.45,.93,1.)*size,STONES[run.site][i%2],rot)
		# Reeds and low ground cover gather at the foot of larger stones.
		if run.site == "mire" and size > .41:
			for k in 3:
				var angle := rot.y+2.09*k
				var clump := at+Vector3(sin(angle),0,cos(angle))*.52*size
				for j in 4:
					var tilt := Vector3(.26+.23*j,angle+j*2.39,.24)
					var length := size*(.62+.18*sin(point.x+j))
					m.reed(clump,length,tilt)
		if i%4 != 0:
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
	_landmark(m,root,region.kind,run.site)
	m.build(node)


func _landmark(m, p: Vector3, kind: String, site: String) -> void:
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
		"garden":
			for i in 10:
				var q := p+Vector3(sin(i*2.4),.4,cos(i*2.4))
				m.pipe(p,q,.095,"758e70")
				m.oval(q,Vector3(.45,.73,.43),"c1ee5d33")
		"vent":
			for i in 4:
				var q := p+Vector3(.5*sin(i*1.57),0,.5*cos(i*1.57))
				m.pipe(q-Vector3.UP*.32,q+Vector3.UP*.74,.54,"777482")
				m.pipe(q+Vector3.UP*.74,q+Vector3.UP*.8,.39,"ffd56c00")
		"ridge":
			var color: String = {"cinder":"ff92469e","mire":"92f15c99","vellum":"77f6ff99"}[site]
			for i in 9:
				m.oval(p+Vector3(.58*sin(i),0,.63*cos(i)),Vector3(.8,.66,.64),STONES[site][i%2])
				m.crystal(p+Vector3(.38*sin(i),-.05,.35*cos(i)),Vector3(.35,1.02+.67*absf(sin(i)),.34),color,Vector3(.54*sin(i),i,.69*cos(i)))
