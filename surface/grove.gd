extends RefCounted
## One shared mesh per species, one instanced draw per tile and size class.
const Parts := preload("res://surface/parts.gd")
const COVER := {
	"mire_peat":["587b34","93ad49","adc558",.53],
	"blue_resin":["498763","66ab74","a6ece4",.46],
	"lamp_lichen":["216945","67a85b","84f9bd",.49],
	"glasswheat":["a86e26","dba449","ffda80",.87],
	"ember_kale":["8c2235","db3c27","ff9428",.45],
	"rime_reed":["347878","60b495","bdfbf1",.57]
}
const SPACING := {
	"cinder_ore":9,"obsidian":5,"sulfur":9,"ember_kale":12,
	"mire_peat":11,"blue_resin":8,"lamp_lichen":17,"glasswheat":13,
	"vellum_rime":8,"cryosalt":7,"rime_reed":10,"aurora_quartz":12
}
var meshes := {}
var organic: ShaderMaterial
var material := ShaderMaterial.new()


func _init() -> void:
	material.shader = preload("res://surface/metal.gdshader")
	material.set_shader_parameter("grain",SectorArt.vapor())
	material.set_shader_parameter("wild",true)
	organic = material.duplicate()
	organic.set_shader_parameter("organic",true)


func _tuft(m, id: String) -> void:
	var palette: Array = COVER[id]
	var size: float = palette[3]
	for i in 9:
		var a := i*2.4
		var foot := Vector3(sin(a),0,cos(a))*.123
		var h := size*(.88+.28*sin(i*1.82))
		var rot := Vector3(.14+i*.088,a,.09)
		m.reed(foot,h,rot,palette[i%2])
		if i%4==1:
			var bud := foot+Basis.from_euler(rot)*Vector3(0,h,.31*h)
			m.crystal(bud,Vector3(.042,.133,.04),palette[2],rot)


func _mire(m, id: String) -> void:
	if id=="glasswheat":
		for i in 16:
			var angle := 2.4*i
			var foot := Vector3(sin(angle),0,cos(angle))*.47
			var top := foot+Vector3(.16,1.27+.42*cos(i),.14)
			m.pipe(foot,top,.032,"84722a")
			m.leaf(foot,.17,1.13,"cf9836",Vector3(.67,angle,0))
			m.crystal(top,Vector3(.112,.46,.095),"ffd470a8",Vector3(.32,angle,.04))
		return
	var fungus := id=="lamp_lichen"
	var delta := id=="blue_resin"
	var crown := Vector3(.34,5.46 if fungus else (3.4 if delta else 4.17),-.17)
	var fork := crown*.54+Vector3(.38,0,.17)
	m.pipe(Vector3(0,-.42,0),fork,.61 if fungus else .39,"624c45")
	m.pipe(fork,crown,.42 if fungus else .28,"635448")
	for i in 8:
		var a := i*2.399
		var dir := Vector3(sin(a),0,cos(a))
		var knee := dir*.78+Vector3.UP*(.66+.31*sin(i))
		m.pipe(Vector3(.2,1.42,0),knee,.21,"574738")
		m.pipe(knee,dir*(1.13+.38*cos(i))-Vector3.UP*.39,.139,"403631")
		if i%2==0:
			var branch := fork+dir*1.13+Vector3.UP*(.53+.27*cos(i))
			m.pipe(fork,branch,.11,"644433")
			for k in 3:
				var node := branch+Vector3(.16*sin(k),.09*k,.14*cos(k))
				m.leaf(node,.24,.73,"427959" if not fungus else "6d5298",Vector3(1.4,k+a,.21))
				m.rock(node-Vector3.UP*.07,Vector3(.13,.24,.14),"64e9ffaa" if delta else "d1964c",Vector3(0,a,.27))
		if fungus:
			var cap := crown if i==0 else fork+dir*.47+Vector3.UP*(.85+.64*sin(i))
			var r := 1.98 if i==0 else .56
			if i>0:
				m.pipe(fork,cap,.13,"745463")
			m.rock(cap,Vector3(2.,.52,1.93)*r,"674482",Vector3(0,a,.064))
			m.rock(cap-Vector3.UP*.16*r,Vector3(1.9,.26,1.87)*r,"5cefcb81",Vector3(0,a,.064))
			for j in (18 if i==0 else 5):
				var spoke := Vector3(sin(j*2.4),0,cos(j*2.4))
				var edge := cap+spoke*.8*r-Vector3.UP*.17*r
				m.pipe(cap-Vector3.UP*.39*r,edge,.04*r,"aaecce7f")
				m.pipe(edge,edge-Vector3.UP*(.32+.24*sin(j*4.))*r,.022*r,"77e9ca8e")
			continue
		var branch := crown+dir*1.13+Vector3.UP*(.51*sin(i*1.4))
		m.pipe(fork,branch,.154,"534537")
		m.pipe(crown,branch,.079,"634b32")
		for j in 6:
			var tilt := Vector3(.91+.24*j,a+1.31*j,.14)
			m.leaf(branch,.57,1.58+.48*sin(j+i),"35856a" if delta else ("517b33" if j%2 else "7a9f41"),tilt)
		for j in 3:
			var end := branch+dir*(.23*j)-Vector3.UP*(.74+.49*sin(i+j))
			m.pipe(branch,end,.026,"51844f")
			m.oval(end,Vector3(.108,.24,.11),"5be7f57a" if delta else "b3c85e")


func _cinder(m, id: String) -> void:
	if id=="ember_kale":
		for j in 15:
			var a := 2.4*j
			var leaf := Vector3(.24+.089*j,a,.16)
			m.leaf(Vector3.ZERO,.51,1.19+.27*sin(j),"c33d2a" if j%2 else "781b3e",leaf)
			if j<5:
				var tip := Vector3(sin(a)*.38,1.36+.44*sin(j*4.),cos(a)*.38)
				m.pipe(Vector3.ZERO,tip,.06,"86332c")
				m.crystal(tip,Vector3(.21,.51,.22),"ff762355",leaf)
		return
	for j in 7:
		var dir := Vector3(sin(j*2.4),0,cos(j*2.4))
		var foot := dir*sqrt(j)*.48-Vector3.UP*.38
		m.rock(foot+Vector3.UP*.38,Vector3(.91,.58,.74),"422f34",Vector3(.4,j,.2))
		m.crystal(foot+Vector3.UP*.34,Vector3(.18,.84,.17),"f18634a9" if j%2 else "482932",Vector3(.4,j,.56))
		var h := (4.6-.43*j+.52*sin(j*4.))
		if id=="obsidian":
			m.crystal(foot,Vector3(.71,h*1.21,.47),"302537",Vector3(.66+.09*sin(j),.17*j,.18))
			m.crystal(foot+dir*.16,Vector3(.38,h*.81,.29),"87513e",Vector3(.72,.17*j,.1))
		elif id=="sulfur":
			var neck := foot+Vector3.UP*h*.66
			m.rock(foot,Vector3(1.31,1.89,1.19),"836438",Vector3(0,j,.26))
			m.pipe(foot,neck,.49,"644636")
			for k in 4:
				var lip := neck-Vector3.UP*k*.195
				m.pipe(lip,lip+Vector3.UP*.162,.54+.07*k,"c9a435" if k%2 else "926330")
			m.pipe(neck,neck+Vector3.UP*.18,.385,"ff971341")
		else:
			var top := foot+Vector3.UP*h
			m.pipe(foot,top,.89,"3b2c37")
			for k in 3:
				var band := top-Vector3.UP*(.18+.58*k)
				m.pipe(band,band+Vector3.UP*.087,.934,"643539" if k!=1 else "ff551977")
			m.rock(top,Vector3(.93,.31,.89),"462e31",Vector3(.15,j,.04))


func _vellum(m, id: String) -> void:
	var spire := id=="aurora_quartz"
	var brine := id=="cryosalt"
	if id=="rime_reed":
		for i in 8:
			var dir := Vector3(sin(i*2.4),0,cos(i*2.4))
			var stem := dir*.44+Vector3.UP*(1.56+.61*cos(i))
			m.pipe(Vector3.ZERO,stem,.062,"336b72")
			for j in 6:
				var bud := stem-Vector3.UP*.13*j
				m.leaf(bud,.16,.44,"59b49f" if j%2 else "b0e7dc",Vector3(.9,j*2.4,0))
			m.crystal(stem,Vector3(.19,.49,.19),"acf7fa71",Vector3(.22,i,.14))
		return
	for j in 7:
		var foot := Vector3((j-3)*.47,-.41,.41*cos(j*4.))
		var h := (1.-.19*absf(j-3))*(7.2 if spire else (2.42 if brine else 3.95))
		var tilt := Vector3(.17+.068*sin(j),.17*j,-.31 if not brine else -.87)
		m.rock(foot+Vector3.UP*.49,Vector3(.85,.56,.96),"c6dbef",tilt)
		m.crystal(foot+Vector3(0,.3,.54),Vector3(.24,h*.35,.25),"64c3e39f",Vector3(.39,j,-.54))
		var width := .91 if spire else 1.36
		m.crystal(foot,Vector3(width,h,width*.77),"6644ae" if spire else "367da5",tilt)
		m.crystal(foot+Vector3(.14,0,.16),Vector3(width*.62,h*.92,width*.58),"9c8beba5" if spire else "afe4f7",tilt)
		m.crystal(foot-Vector3(.15,0,.21),Vector3(.27,h*.75,.25),"cdeaffb9",tilt)


func _mesh(site: String, id: String, low: bool) -> Mesh:
	var key := id+("_tuft" if low else "_crown")
	if not meshes.has(key):
		var m := Parts.new()
		if low:
			_tuft(m,id)
		elif site=="mire":
			_mire(m,id)
		elif site=="cinder":
			_cinder(m,id)
		else:
			_vellum(m,id)
		meshes[key] = m.draft.commit()
	return meshes[key]


func scatter(run, parent: Node3D, local: Vector2, region: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = region.seed+12191
	var crop: Dictionary = run.outcrops.get(region.tile,{})
	var primary: String = run.atlas.biome(local-run.base).id
	for low in [false,true]:
		if low and not COVER.has(primary) and run.site!="mire":
			continue
		var groups := {}
		var count: int = 278 if low else SPACING[primary]
		for i in count:
			var point: Vector2 = Vector2(rng.randf()-.5,rng.randf()-.5)*run.TILE
			var p := local+point
			var d: Vector2 = p-run.base
			if run.pad and d.length()<16.:
				continue
			if d.distance_to(run.bay.PAD)<(5.8 if low else 8.9):
				continue
			if not low and absf(d.x)<6.6 and absf(d.y)<8.8:
				continue
			if p.distance_to(region.pos)<(.94 if low else 3.6):
				continue
			if not crop.is_empty() and p.distance_to(crop.pos)<(.83 if low else 2.6):
				continue
			var id: String = run.atlas.biome(d).id
			if low and not COVER.has(id):
				continue
			var scale := rng.randf_range(.63,1.31)
			if low:
				var patch := sin(point.x*.57+sin(point.y*.4))+cos(point.y*.71)
				if patch<-.86:
					continue
				scale *= .87+.23*patch
			var location := Vector3(point.x,run.height(p)-(.046 if low else .19),point.y)
			var pose := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale)
			if not groups.has(id):
				groups[id] = []
			groups[id].append(Transform3D(pose,location))
		for id in groups:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = _mesh(run.site,id,low)
			batch.instance_count = groups[id].size()
			for k in batch.instance_count:
				batch.set_instance_transform(k,groups[id][k])
			var plants := MultiMeshInstance3D.new()
			plants.multimesh = batch
			plants.material_override = organic
			if low:
				plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(plants)
