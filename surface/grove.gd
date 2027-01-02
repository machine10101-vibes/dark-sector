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
# Sorted vertex ranges for small ornaments. Keep the same base geometry,
# material and instancing data when the renderer selects a lower detail level.
var trim: Array[Vector2i] = []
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
			# Alternating grain pairs run up a single bent rachis.
			var lean := Vector3(.27*sin(angle),1.,.24*cos(angle))
			var axis := Vector3(cos(angle),0,-sin(angle))
			m.crystal(top,Vector3(.077,.58,.077),"ffeeb281",Vector3(.18,angle,.07))
			var first: int = m.offset
			for j in 7:
				var side := 1. if j%2 else -1.
				var kernel := top+lean*(j*.055-.11)+axis*side*.031
				m.crystal(kernel,Vector3(.119,.195,.105),"bd762b" if j%3 else "ffe195b2",Vector3(.18,angle,-.41*side))
			for j in 2:
				m.reed(top+lean*.24,.45,Vector3(.32,angle,-.28+.56*j),"ffe6a887")
			trim.append(Vector2i(first,m.offset))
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
			m.rock(cap,Vector3(2.,.52,1.93)*r,"643f93",Vector3(0,a,.064))
			if i==0:
				var first: int = m.offset
				_bell(m,cap,r)
				trim.append(Vector2i(first,m.offset))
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
			if delta:
				var drop := end-Vector3.UP*(.41+.23*cos(i*3+j))
				m.pipe(end,drop,.027,"56b4b9")
				m.crystal(drop,Vector3(.215,.41,.225),"2ddde69f",Vector3(.07,a,.04))
				m.crystal(drop+dir*.074,Vector3(.08,.32,.08),"a4fffb51",Vector3(.16,a,.09))
			else:
				m.oval(end,Vector3(.108,.24,.11),"b3c85e")
		if delta:
			var high := branch+Vector3.UP*(.87+.34*sin(i))-dir*.28
			m.pipe(branch,high,.072,"625441")
			var first: int = m.offset
			for k in 4:
				m.leaf(high,.51,1.32+.2*sin(k),"77bf86" if k%2 else "227579",Vector3(.99+k*.16,a+k*1.54,.15))
			trim.append(Vector2i(first,m.offset))


func _bell(m, cap: Vector3, r: float) -> void:
	# A segmented, double-sided bell. Fine strands grow from its luminous rim.
	for j in 24:
		var a := j*TAU/24.
		var radial := Vector3(sin(a),0,cos(a))
		m.leaf(cap+Vector3.UP*.41,.69,2.05,"643590" if j%2 else "9855b7",Vector3(1.59,a,0))
		var rim := cap+radial*r-Vector3.UP*.24
		m.crystal(rim,Vector3(.18,.42,.19),"7cffdd5a",Vector3(2.94,a,0))
		if j%3==1:
			var bulb := rim-Vector3.UP*(1.29+.56*cos(j))
			m.pipe(rim,bulb,.033,"5dbeaf")
			m.crystal(bulb,Vector3(.24,.39,.24),"52e8c772",Vector3(PI,a,.09))
	for j in 12:
		var a := j*2.4
		m.rock(cap+Vector3(sin(a)*.67,.47,cos(a)*.67),Vector3(.22,.14,.2),"ffb9fa9d",Vector3(.16,a,.16))


func _cinder(m, id: String) -> void:
	if id=="ember_kale":
		for j in 15:
			var a := 2.4*j
			var leaf := Vector3(.24+.089*j,a,.16)
			m.leaf(Vector3.ZERO,.51,1.19+.27*sin(j),"c33d2a" if j%2 else "781b3e",leaf)
			if j<9:
				# Low rosette and curved gold bracts frame the older seed heads.
				var base := Vector3(sin(a),0,cos(a))*.19
				m.leaf(base,.66,1.47,"9c1a32" if j%2 else "da4121",Vector3(1.04,a,.24))
				m.leaf(base,.26,.96,"ff922daf",Vector3(.56,a,.08))
			if j<5:
				var tip := Vector3(sin(a)*.38,1.36+.44*sin(j*4.),cos(a)*.38)
				m.pipe(Vector3.ZERO,tip,.06,"86332c")
				m.crystal(tip,Vector3(.23,.54,.22),"ffbd508c",leaf)
				var first: int = m.offset
				for k in 5:
					m.leaf(tip-Vector3.UP*.08,.28,.52,"fd6026" if k%2 else "e72a38",Vector3(.61,k*1.257+a,.04))
				trim.append(Vector2i(first,m.offset))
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
			var first: int = m.offset
			for k in 4:
				var roll := 2.4*j+1.51*k
				var crack := foot+Vector3(sin(roll),0,cos(roll))*.37
				var tilt := Vector3(.44+.26*sin(k),roll,.13)
				var length := h*(.31+.14*k)
				m.crystal(crack,Vector3(.51,length,.44),"463551" if k%2 else "231f35",tilt)
				m.crystal(crack+Vector3(sin(roll),0,cos(roll))*.243,Vector3(.10,length*.93,.117),"ff742247" if k%2 else "bd9bee5e",tilt)
			trim.append(Vector2i(first,m.offset))
		elif id=="sulfur":
			var neck := foot+Vector3.UP*h*.66
			m.rock(foot,Vector3(1.31,1.89,1.19),"836438",Vector3(0,j,.26))
			m.pipe(foot,neck,.49,"644636")
			for k in 4:
				var lip := neck-Vector3.UP*k*.195
				m.pipe(lip,lip+Vector3.UP*.162,.54+.07*k,"c9a435" if k%2 else "926330")
			m.pipe(neck,neck+Vector3.UP*.18,.385,"ff971341")
			var first: int = m.offset
			for k in 8:
				var a := k*PI*.25+j
				var ray := Vector3(sin(a),0,cos(a))
				var lip := neck+ray*.26-Vector3.UP*.11
				m.crystal(lip,Vector3(.26,.49+.22*cos(k*4.),.27),"ddba35" if k%2 else "d78619",Vector3(.49,a,.26))
				var crust := neck-Vector3.UP*(.58+.17*sin(k))+ray*.34
				m.crystal(crust,Vector3(.34,.51,.37),"deb437",Vector3(1.08,a,.14))
			trim.append(Vector2i(first,m.offset))
		else:
			var top := foot+Vector3.UP*h
			m.pipe(foot,top,.89,"3b2c37")
			for k in 3:
				var band := top-Vector3.UP*(.18+.58*k)
				m.pipe(band,band+Vector3.UP*.087,.934,"643539" if k!=1 else "ff551977")
			m.rock(top,Vector3(.93,.31,.89),"462e31",Vector3(.15,j,.04))
			# Fractured basalt plates, gaps between them expose molten seams.
			var first: int = m.offset
			for k in 7:
				var a := k*TAU/7.+.29*j
				var ray := Vector3(sin(a),0,cos(a))
				var scale := h*(.77+.22*sin(j+4.*k))
				m.crystal(foot+ray*.44,Vector3(.51,scale,.46),"553137" if k%2 else "342536",Vector3(.087,a,.06))
				m.crystal(foot+ray*.65,Vector3(.126,scale*.88,.15),"ff651658",Vector3(.087,a+.14,.06))
				m.crystal(top+ray*.23-Vector3.UP*.16,Vector3(.17,.39+.29*cos(k*4.),.2),"ff842559" if k%2 else "763f35",Vector3(.54,a,.1))
			trim.append(Vector2i(first,m.offset))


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
			var first: int = m.offset
			for j in 5:
				var rot := Vector3(.92,i+j*1.257,.07)
				m.leaf(stem-Vector3.UP*.08,.134,.56,"9679e5" if j%2 else "3daacc",rot)
				m.reed(stem,.69,rot,"92e9f392")
				m.leaf(dir*.25,.18,1.16+.28*sin(i+j),"295b75" if j%2 else "45a9b2",Vector3(.76,i*2.4+j*.59,.13))
			trim.append(Vector2i(first,m.offset))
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
		var first: int = m.offset
		if spire:
			for k in 5:
				var a := k*1.25664+j
				var offset := Vector3(sin(a),0,cos(a))
				var shard := Vector3(.27,a,-.12)
				var base := foot+offset*.41
				var length := h*(.59+.21*sin(j+k*4.))
				m.crystal(base,Vector3(.38,length,.49),"4476ef" if k%2 else "b544ce",shard)
				m.crystal(base+offset*.13,Vector3(.123,length*.84,.16),"71e9f94d",shard)
				m.crystal(foot+offset*.53,Vector3(.32,h*.32,.32),"e683ffb4",Vector3(.79,a,.06))
		elif brine:
			# Low cubic halite steps contrast with the tall purple spires.
			for k in 5:
				var a := k*2.4+j
				var pos := foot+Vector3(.48*sin(a),.4+.23*sin(j+k),.74*cos(a))
				var rot := Vector3(.19,a,.23)
				var scale := .49+.17*cos(k*3.+j)
				for tier in 3:
					var width_t := scale*(1.-.17*tier)
					m.box(pos+Vector3.UP*scale*.32*tier,Vector3(width_t,.42*scale,width_t),["114878","2c91ae","86ddd4"][tier],rot)
		if m.offset>first:
			trim.append(Vector2i(first,m.offset))


func _mesh(site: String, id: String, low: bool) -> Mesh:
	var key := id+("_tuft" if low else "_crown")
	if not meshes.has(key):
		trim.clear()
		var m := Parts.new()
		if low:
			_tuft(m,id)
		elif site=="mire":
			_mire(m,id)
		elif site=="cinder":
			_cinder(m,id)
		else:
			_vellum(m,id)
		if trim.is_empty():
			meshes[key] = m.draft.commit()
		else:
			var arrays: Array = m.draft.commit_to_arrays()
			var lod := PackedInt32Array()
			var span := 0
			# Whole primitives use contiguous vertex blocks in Parts.
			for v in arrays[Mesh.ARRAY_INDEX]:
				while span < trim.size() and v >= trim[span].y:
					span += 1
				if span == trim.size() or v < trim[span].x:
					lod.append(v)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.05:lod})
			mesh.surface_set_material(0,Parts.finish)
			meshes[key] = mesh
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
