extends Node3D
## Hinged, self-contained service cabinets. Local -Z faces the ramp approach.
const Parts := preload("res://surface/parts.gd")
const DARK := "121b29"
const IRON := "38495c"
const SKIN := "8d9eaf"
const TRIM := "f78a29"
const CYAN := "68e5ff00"
const HOT := "ff6a1800"
var cabinets := []
var lids := []
var cradles := []
var projector: MeshInstance3D
var press: MeshInstance3D
var bench_light := OmniLight3D.new()
var cycle := 0.


func _init() -> void:
	for side in [-1,1]:
		var cabinet := Node3D.new()
		add_child(cabinet)
		cabinets.append(cabinet)
		var shell := Parts.new()
		shell.box(Vector3(0,1.19,0),Vector3(1.98,2.1,.48),DARK)
		shell.box(Vector3(0,.14,-.22),Vector3(2.12,.23,1.13),IRON)
		for s in [-1,1]:
			var x: float = .98*s
			shell.box(Vector3(x,1.21,-.21),Vector3(.12,2.14,.73),SKIN)
			shell.box(Vector3(x,1.21,-.59),Vector3(.076,1.4,.055),TRIM)
			shell.pipe(Vector3(x,.28,-.5),Vector3(x,.28,1.09),.098,IRON)
			shell.pipe(Vector3(x,.17,-.65),Vector3(x,.016,-.65),.28,DARK)
			for y in [.38,1.96]:
				shell.box(Vector3(x,y,-.604),Vector3(.11,.095,.048),CYAN)
		for j in 13:
			shell.box(Vector3(0,.38+j*.132,-.25),Vector3(1.84,.041,.047),IRON)
		for y in [.78,2.17]:
			shell.box(Vector3(0,y,-.38),Vector3(1.89,.072,.54),SKIN)
			shell.box(Vector3(0,y-.045,-.59),Vector3(1.67,.039,.043),CYAN)
		for j in 3:
			var x := (j-1)*.604
			shell.box(Vector3(x,.51,-.447),Vector3(.56,.412,.37),IRON)
			shell.box(Vector3(x,.53,-.637),Vector3(.227,.078,.021),DARK)
			shell.box(Vector3(x,.41,-.654),Vector3(.29,.024,.018),HOT if side>0 else CYAN)
		shell.build(cabinet)
		var strip := OmniLight3D.new()
		cabinet.add_child(strip)
		strip.position = Vector3(0,1.94,-.86)
		strip.light_color = Color("ffcf99" if side>0 else "acf4ff")
		strip.light_energy = .57
		strip.omni_range = 1.58
		var lid := Parts.new()
		lid.box(Vector3(0,-.92,0),Vector3(2.14,1.95,.087),SKIN)
		for j in 7:
			var x := (j-3)*.295
			lid.box(Vector3(x,-.93,-.052),Vector3(.259,1.76,.044),IRON)
			for k in 4:
				lid.box(Vector3(x,-.27-.43*k,-.081),Vector3(.224,.393,.02),"1e3a55")
		lid.box(Vector3(0,-1.85,0),Vector3(2.18,.135,.106),TRIM)
		lid.box(Vector3(0,-1.79,.066),Vector3(1.71,.048,.05),CYAN)
		lids.append(lid.build(cabinet,Vector3(0,2.27,-.68)))
		if side>0:
			_armory(cabinet)
		else:
			_laboratory(cabinet)
	var forge := Parts.new(true)
	for j in 5:
		forge.box(Vector3(0,1.546,-1.89+j*.078),Vector3(.81,.017,.049),HOT)
	for side in [-1,1]:
		forge.pipe(Vector3(side*.48,1.58,-1.91),Vector3(side*.48,2.44,-1.91),.083,SKIN)
		forge.box(Vector3(side*.48,1.8,-1.91),Vector3(.137,.19,.15),IRON)
	# Twin hydraulic columns, ribbed heaters and a clamped die.
	for s in [-1.,1.]:
		var x: float = s*.835
		forge.box(Vector3(x,1.91,-1.724),Vector3(.433,.76,.312),DARK)
		forge.pipe(Vector3(x,1.606,-1.942),Vector3(x,2.222,-1.942),.198,"ab5323")
		for i in 8:
			var p := Vector3(x,1.636+i*.076,-1.942)
			forge.pipe(p,p+Vector3.UP*.044,.244,HOT if i%2 else SKIN)
		forge.box(Vector3(x,2.27,-1.905),Vector3(.318,.081,.41),IRON)
		forge.pipe(Vector3(x,2.29,-1.934),Vector3(s*.497,2.389,-1.934),.071,TRIM)
		forge.pipe(Vector3(.32*s,2.46,-1.85),Vector3(.32*s,1.91,-1.85),.109,SKIN)
		forge.box(Vector3(.304*s,1.575,-1.845),Vector3(.111,.057,.3),IRON)
		for j in 5:
			forge.box(Vector3(.114*s,1.087+j*.071,-1.96),Vector3(.19,.037,.05),CYAN if j<3 else TRIM)
	forge.build(self)
	var head := Parts.new()
	head.box(Vector3.ZERO,Vector3(.86,.16,.38),IRON)
	head.box(Vector3(0,-.083,0),Vector3(.76,.042,.29),HOT)
	head.box(Vector3(0,.106,0),Vector3(.52,.098,.278),SKIN)
	for j in 9:
		head.box(Vector3((j-4)*.086,0,-.196),Vector3(.047,.133,.024),TRIM if j%2 else DARK,Vector3(0,0,.37))
	press = head.build(self,Vector3(0,1.98,-1.86))
	add_child(bench_light)
	bench_light.position = Vector3(0,1.73,-2.04)
	bench_light.light_color = Color("ff7733")
	bench_light.omni_range = 1.64


func _armory(cabinet: Node3D) -> void:
	var rack := Parts.new()
	for i in 2:
		var y := 1.825-i*.56
		for side in [-1,1]:
			var x: float = side*.47
			rack.box(Vector3(x,y,-.294),Vector3(.063,.34,.06),SKIN)
			rack.box(Vector3(x,y-.103,-.417),Vector3(.069,.064,.269),IRON)
			rack.box(Vector3(x,y-.073,-.554),Vector3(.071,.095,.048),TRIM)
		rack.box(Vector3(-.78,y,-.29),Vector3(.035,.12,.043),CYAN)
		var gun := Parts.new(true)
		gun.box(Vector3.ZERO,Vector3(.67,.161,.123),SKIN if i==0 else TRIM)
		gun.box(Vector3(.464,.031,0),Vector3(.32,.114,.145),IRON)
		gun.box(Vector3(.63,0,0),Vector3(.065,.228,.155),DARK)
		gun.box(Vector3(.234,-.148,0),Vector3(.097,.211,.091),DARK,Vector3(0,0,.28))
		gun.box(Vector3(-.093,-.135,.008),Vector3(.148,.146,.102),IRON)
		gun.box(Vector3(.056,.12,0),Vector3(.223,.108,.093),DARK)
		gun.box(Vector3(.051,.13,-.056),Vector3(.122,.034,.03),CYAN)
		gun.pipe(Vector3(-.295,0,0),Vector3(-.706,0,0),.079 if i==0 else .135,SKIN)
		gun.pipe(Vector3(-.63,0,0),Vector3(-.781,0,0),.107 if i==0 else .173,DARK)
		if i==1:
			gun.pipe(Vector3(-.234,-.097,0),Vector3(-.589,-.097,0),.107,IRON)
		# A long optic and finned barrel distinguish the carbine from
		# the scattergun's two tubes, wrapped pump and round magazine.
		for j in 7:
			gun.box(Vector3(-.28+j*.07,.085,-.077),Vector3(.037,.056,.032),DARK)
			gun.box(Vector3(-.278+j*.059,-.018,-.064),Vector3(.035,.053,.023),IRON)
			var ring := Vector3(-.342-j*.044,0,0)
			gun.pipe(ring,ring+Vector3.LEFT*.022,.113 if i==0 else .17,TRIM if i else IRON)
		if i==0:
			gun.pipe(Vector3(-.183,.17,0),Vector3(.197,.17,0),.098,IRON)
			gun.pipe(Vector3(-.188,.17,0),Vector3(-.093,.17,0),.136,SKIN)
			gun.pipe(Vector3(-.198,.17,0),Vector3(-.183,.17,0),.093,CYAN)
			gun.box(Vector3(-.115,-.144,-.053),Vector3(.107,.155,.048),TRIM,Vector3(0,0,-.18))
		else:
			for spec in [[0.,.104,.304,DARK],[.104,.13,.246,SKIN],[.13,.142,.192,IRON],[.142,.15,.079,HOT]]:
				gun.pipe(Vector3(-.075,-.084,-spec[0]),Vector3(-.075,-.084,-spec[1]),spec[2],spec[3])
			for j in 6:
				gun.box(Vector3(-.551+.04*j,-.1,0),Vector3(.024,.135,.145),"d59243")
		for j in 4:
			gun.box(Vector3(.342+j*.063,.037,-.082),Vector3(.026,.088,.024),SKIN,Vector3(0,0,.24))
		cradles.append(gun.build(cabinet,Vector3(0,1.825-i*.56,-.413)))
	rack.build(cabinet)
	var box := Parts.new()
	for i in 14:
		var x := (i-6.5)*.118
		box.pipe(Vector3(x,.818,-.52),Vector3(x,.966,-.52),.083,"bc8843")
		box.pipe(Vector3(x,.966,-.52),Vector3(x,1.004,-.52),.061,TRIM)
	box.build(cabinet)


func _laboratory(cabinet: Node3D) -> void:
	var lab := Parts.new()
	for j in 4:
		var x := .34+j*.146
		lab.pipe(Vector3(x,.82,-.412),Vector3(x,1.36,-.412),.125,IRON)
		lab.pipe(Vector3(x,.91,-.412),Vector3(x,1.27,-.412),.13,"3ab59644" if j%2==0 else CYAN)
		lab.pipe(Vector3(x,1.31,-.412),Vector3(x,1.38,-.412),.133,TRIM)
	lab.box(Vector3(.555,1.74,-.394),Vector3(.503,.483,.186),"ede5dc")
	for span in [Vector3(.29,.082,.032),Vector3(.082,.29,.032)]:
		lab.box(Vector3(.555,1.74,-.51),span,"128974")
	lab.pipe(Vector3(-.32,.81,-.519),Vector3(-.32,1.02,-.519),.739,IRON)
	lab.pipe(Vector3(-.32,1.024,-.519),Vector3(-.32,1.054,-.519),.61,CYAN)
	for j in 4:
		var p := Vector3(.34+j*.146,.815,-.412)
		for lift in [.02,.091,.41,.466]:
			lab.pipe(p+Vector3.UP*lift,p+Vector3.UP*(lift+.034),.142,SKIN)
		lab.box(p+Vector3(0,.208,-.071),Vector3(.034,.152,.018),DARK)
	for i in 16:
		var a := TAU*i/16.
		var point := Vector3(-.32+.347*cos(a),.943,-.519+.347*sin(a))
		lab.box(point,Vector3(.079,.14,.081),TRIM if i%4==0 else SKIN,Vector3(0,-a,0))
		lab.box(point+Vector3.UP*.077,Vector3(.072,.025,.049),CYAN,Vector3(0,-a,0))
	lab.build(cabinet)
	var orb := Parts.new()
	for i in 5:
		var plane := Basis(Vector3.UP,i*PI/4.) if i<4 else Basis(Vector3.RIGHT,PI*.5)
		for j in 24:
			var p := TAU*j/24.
			var q := TAU*(j+1)/24.
			orb.pipe(plane*Vector3(cos(p),sin(p),0)*.352,plane*Vector3(cos(q),sin(q),0)*.352,.009,CYAN)
	# Render the globe as one rotating mesh, including orbital markers.
	orb.oval(Vector3.ZERO,Vector3.ONE*.605,"134965a4")
	for j in 5:
		var latitude := (j-2)*.415
		var radius := cos(latitude)*.334
		for i in 32:
			var p := Vector3(cos(i*TAU/32.)*radius,sin(latitude)*.334,sin(i*TAU/32.)*radius)
			orb.pipe(p,p.rotated(Vector3.UP,-TAU/32.),.007,"52bcff32")
	for i in 48:
		var axis := Vector3(cos(i*TAU/48.),0,sin(i*TAU/48.))
		if i%8!=0:
			orb.pipe(axis*.449,axis.rotated(Vector3.UP,-TAU/48.)*.449,.012,"ffc44c14")
		if i%16==0:
			orb.oval(axis*.45,Vector3.ONE*.06,HOT)
			orb.pipe(axis*.344,axis*.442,.009,TRIM)
	projector = orb.build(cabinet,Vector3(-.32,1.553,-.594))


func deploy(t: float) -> void:
	var slide := smoothstep(.52,.72,t)
	visible = slide>.01
	if not visible:
		return
	for i in 2:
		var s := -1. if i==0 else 1.
		cabinets[i].position = Vector3(s*(1.84+.72*slide),0.,-1.16-1.95*slide)
		cabinets[i].rotation.y = s*.17*slide
		lids[i].rotation.x = 1.78*smoothstep(.68,.94,t)


func refresh(bay, dt: float) -> void:
	projector.rotation.y += dt*.83
	projector.rotation.z = -.37
	cycle = maxf(0.,cycle-dt)
	press.position.y = 1.979-.287*absf(sin(cycle*TAU))
	bench_light.light_energy = .56+cycle*1.9
	for i in 2:
		cradles[i].visible = bay.stowed[i]
