extends Node3D
## Articulated pressure suit. Local forward is -Z.
const Parts := preload("res://surface/parts.gd")
const RUBBER := "242336"
const STEEL := "596074"
const EDGE := "a8adb5"
const BLUE := "36faff00"
static var models := {}
var body: MeshInstance3D
var thighs := []
var shins := []
var rifle: MeshInstance3D
var armor: MeshInstance3D
var shotgun: MeshInstance3D
var soldier := false
var step := 0.


func assemble(role: String) -> void:
	soldier = role == "pilot"
	var heavy := role == "guard"
	if heavy:
		scale = Vector3(1.22,1.18,1.22)
	var plate := "bbb5a6" if soldier else ("c58b4c" if heavy else "ac3434")
	var light := BLUE if soldier else "ff452000"
	if models.has(role):
		body = _copy(models[role][0],self,Vector3.ZERO)
		if soldier:
			rifle = _copy(models[role][3],body,Vector3(.25,.33,-.44))
	else:
		var m := Parts.new(true)
		m.oval(Vector3(0,.2,0),Vector3(.53,.68,.38),RUBBER)
		m.oval(Vector3(0,.42,-.04),Vector3(.66,.49,.47),STEEL)
		m.box(Vector3(0,.43,-.225),Vector3(.38,.26,.14),plate,Vector3(-.22,0,0))
		m.box(Vector3(0,.46,-.304),Vector3(.14,.036,.024),light)
		for side in [-1,1]:
			var x: float = side*.31
			m.oval(Vector3(x,.4,-.08),Vector3(.27,.35,.35),RUBBER)
			m.oval(Vector3(x*1.04,.48,-.08),Vector3(.302,.275,.38),plate)
			m.box(Vector3(x*1.39,.46,-.08),Vector3(.044,.122,.204),STEEL,Vector3(0,0,-side*.2))
			m.box(Vector3(x*1.47,.475,-.08),Vector3(.02,.034,.16),light)
			var elbow := Vector3(x*1.25,.13,-.22)
			var hand := Vector3(.21,.32,-.46 if side > 0 else -.76) if soldier else Vector3(x,.26,-.53)
			m.pipe(Vector3(x,.37,-.09),elbow,.18,STEEL)
			m.oval(elbow,Vector3.ONE*.19,RUBBER)
			m.pipe(elbow,hand,.153,plate)
			m.oval(hand,Vector3(.16,.17,.22),RUBBER)
			m.box(Vector3(side*.244,.015,.07),Vector3(.13,.2,.24),STEEL)
			for i in 3:
				m.box(Vector3(side*.15,.085+i*.05,.174),Vector3(.125,.033,.072),RUBBER)
		# Collar, ceramic helmet, visor, comms and life support.
		m.oval(Vector3(0,.602,-.07),Vector3(.49,.17,.41),RUBBER)
		m.oval(Vector3(0,.769,-.122),Vector3(.354,.39,.386),STEEL)
		m.oval(Vector3(0,.827,-.114),Vector3(.37,.29,.396),plate)
		m.oval(Vector3(0,.774,-.223),Vector3(.34,.155,.25),"151628")
		m.oval(Vector3(0,.774,-.25),Vector3(.332,.06,.217),light)
		for sign_x in [-1,1]:
			var x := .198*float(sign_x)
			m.pipe(Vector3(x,.75,-.094),Vector3(x*1.09,.75,-.094),.105,EDGE)
			m.box(Vector3(.081*sign_x,.952,-.13),Vector3(.039,.037,.148),STEEL)
			# Helmet umbilicals attach to the backpack manifold.
			var port := Vector3(x*.78,.746,.002)
			var bend := Vector3(x*.93,.68,.164)
			m.pipe(port,bend,.043,RUBBER)
			m.pipe(bend,Vector3(x*.88,.548,.219),.046,EDGE)
			m.box(Vector3(x,.366,.246),Vector3(.065,.35,.154),STEEL)
			for j in 3:
				m.box(Vector3(x,.25+.096*j,.323),Vector3(.068,.039,.033),plate)
			m.box(Vector3(x*1.58,.476,.095),Vector3(.176,.093,.037),RUBBER)
			m.box(Vector3(x*1.58,.478,.117),Vector3(.132,.028,.018),EDGE)
			m.box(Vector3(.172*sign_x,.75,-.093),Vector3(.058,.146,.123),RUBBER)
			m.pipe(Vector3(.127*sign_x,.24,.24),Vector3(.127*sign_x,.56,.24),.126,STEEL)
		m.box(Vector3(0,.387,.21),Vector3(.375,.38,.224),RUBBER)
		m.box(Vector3(0,.411,.315),Vector3(.284,.305,.062),plate)
		m.box(Vector3(0,.47,.352),Vector3(.309,.135,.035),RUBBER)
		m.box(Vector3(0,.474,.377),Vector3(.235,.059,.025),light)
		for i in 4:
			m.box(Vector3(0,.28+.032*i,.351),Vector3(.18,.017,.027),STEEL)
		# Independent breather tanks with guard rails and a segmented charge strip.
		for side in [-1,1]:
			var x: float = .224*side
			m.pipe(Vector3(x,.18,.31),Vector3(x,.56,.31),.114,plate)
			for y in [.21,.31,.5]:
				m.pipe(Vector3(x,y,.31),Vector3(x,y+.034,.31),.127,STEEL)
			m.pipe(Vector3(x,.55,.31),Vector3(x,.58,.31),.078,light)
			m.box(Vector3(x*.54,.812,.052),Vector3(.052,.067,.042),RUBBER)
			m.box(Vector3(x*.54,.817,.076),Vector3(.042,.024,.017),light)
			m.box(Vector3(side*.335,.542,.111),Vector3(.042,.126,.037),"e9853e",Vector3(0,0,-.4*side))
		for j in 5:
			m.box(Vector3((j-2)*.048,.474,.39),Vector3(.009,.063,.008),RUBBER)
		# Collar locks, segmented abdominal webbing and a twin intake manifold.
		for s in [-1.,1.]:
			var x: float = .151*s
			m.box(Vector3(x,.48,-.294),Vector3(.052,.18,.037),STEEL,Vector3(-.24,0,.21*s))
			m.box(Vector3(x,.4,-.319),Vector3(.052,.043,.031),"da7e34")
			for j in 4:
				m.box(Vector3(x*.61,.272-.049*j,-.195),Vector3(.174,.041,.063),plate,Vector3(.12,0,.075*s))
			m.pipe(Vector3(x,.71,-.153),Vector3(x*1.18,.68,-.238),.102,STEEL)
			m.pipe(Vector3(x*1.18,.68,-.238),Vector3(x*1.2,.671,-.256),.081,RUBBER)
			for k in 3:
				m.box(Vector3(x*1.2,.646+k*.022,-.259),Vector3(.066,.007,.014),EDGE)
			m.box(Vector3(x*.91,.09,.239),Vector3(.122,.134,.105),"635748")
			m.box(Vector3(x*.91,.108,.295),Vector3(.053,.092,.021),STEEL)
		m.pipe(Vector3(.198,.78,-.055),Vector3(.217,1.048,-.079),.018,RUBBER)
		m.oval(Vector3(.217,1.048,-.079),Vector3.ONE*.027,light)
		body = m.build(self)
		if soldier:
			m = Parts.new(true)
			m.box(Vector3(0,.066,-.18),Vector3(.15,.185,.82),RUBBER)
			m.box(Vector3(0,.151,-.236),Vector3(.144,.09,.57),plate)
			m.box(Vector3(0,.23,-.16),Vector3(.1,.119,.18),STEEL)
			m.box(Vector3(0,.23,-.065),Vector3(.071,.065,.02),BLUE)
			m.pipe(Vector3(0,.09,-.52),Vector3(0,.09,-.99),.085,EDGE)
			m.pipe(Vector3(0,.09,-.91),Vector3(0,.09,-1.034),.115,STEEL)
			m.box(Vector3(0,.108,.214),Vector3(.14,.181,.193),STEEL)
			m.pipe(Vector3(.086,.073,-.26),Vector3(.086,.073,-.56),.045,RUBBER)
			for j in 6:
				m.box(Vector3(0,.093,-.48-j*.052),Vector3(.146,.152,.031),STEEL)
			m.box(Vector3(0,-.079,-.21),Vector3(.108,.193,.129),STEEL,Vector3(.28,0,0))
			for i in 4:
				m.box(Vector3(0,.211,-.31-.049*i),Vector3(.117,.038,.029),RUBBER)
			m.pipe(Vector3(0,.09,-1.033),Vector3(0,.09,-1.043),.078,RUBBER)
			for sign_x in [-1.,1.]:
				m.box(Vector3(sign_x*.078,.11,-.16),Vector3(.02,.075,.27),STEEL)
				for j in 3:
					m.box(Vector3(sign_x*.09,.11,-.09-j*.046),Vector3(.007,.037,.021),BLUE)
			m.pipe(Vector3(0,.23,-.25),Vector3(0,.23,-.33),.105,RUBBER)
			m.pipe(Vector3(0,.23,-.33),Vector3(0,.23,-.335),.082,BLUE)
			rifle = m.build(body,Vector3(.25,.33,-.44))
	for side in [-1,1]:
		var hip := Vector3(.153*side,.91,0)
		var knee := Vector3(0,-.42,0)
		if models.has(role):
			thighs.append(_copy(models[role][1],self,hip))
			shins.append(_copy(models[role][2],thighs[-1],knee))
			continue
		var leg := Parts.new(true)
		leg.oval(Vector3(0,-.18,0),Vector3(.242,.57,.27),RUBBER)
		leg.box(Vector3(0,-.192,-.06),Vector3(.238,.229,.207),STEEL)
		leg.box(Vector3(0,-.23,.049),Vector3(.252,.08,.15),plate)
		thighs.append(leg.build(self,hip))
		leg = Parts.new(true)
		leg.oval(Vector3(0,-.175,.025),Vector3(.19,.438,.232),RUBBER)
		leg.box(Vector3(0,-.204,-.056),Vector3(.184,.255,.144),STEEL)
		leg.oval(Vector3(0,-.041,-.086),Vector3(.21,.22,.166),plate)
		leg.box(Vector3(0,-.377,-.048),Vector3(.203,.166,.343),RUBBER)
		leg.box(Vector3(0,-.448,-.048),Vector3(.22,.067,.371),"191926")
		leg.box(Vector3(0,-.18,.119),Vector3(.148,.226,.043),STEEL)
		leg.box(Vector3(0,-.12,.144),Vector3(.134,.034,.024),light)
		for j in 3:
			leg.box(Vector3(0,-.32-.044*j,.125),Vector3(.217,.02,.051),plate)
		shins.append(leg.build(thighs[-1],knee))
	if not models.has(role):
		models[role] = [body.mesh,thighs[0].mesh,shins[0].mesh,rifle.mesh if soldier else null]


func _copy(mesh: Mesh, parent: Node3D, origin: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	part.position = origin
	return part


func pose(at: Vector2, face: Vector2, stride: float, running: bool, recoil: float, wind: float) -> void:
	position = Vector3(at.x,0,at.y)
	rotation.y = atan2(-face.x,-face.y)
	var swing := sin(stride) if running else .13
	var rise := absf(swing)*.071
	body.position.y = .907-rise
	body.rotation.x = -.13 + recoil*.17 + minf(wind,.32)
	body.rotation.y = swing*.083 + wind*.49
	if soldier:
		rifle.position.z = -.44+recoil*.127
		rifle.rotation.x = recoil*.16
	for i in 2:
		var angle := swing*(1 if i == 1 else -1)
		thighs[i].rotation.x = .18+angle*.59
		thighs[i].position.y = .91-rise
		shins[i].rotation.x = -.32-maxf(0,-angle)*.63


func loadout(heavy: bool, scatter: bool) -> void:
	if armor==null:
		var m := Parts.new(true)
		for side in [-1,1]:
			m.box(Vector3(.37*side,.51,-.052),Vector3(.315,.216,.49),"354358",Vector3(0,0,-side*.33))
			m.box(Vector3(.381*side,.59,-.057),Vector3(.275,.094,.413),"d9832e",Vector3(0,0,-side*.33))
			m.box(Vector3(.194*side,.338,.32),Vector3(.104,.424,.15),STEEL)
			m.box(Vector3(.194*side,.413,.404),Vector3(.055,.17,.026),BLUE)
		m.box(Vector3(0,.23,.351),Vector3(.412,.191,.176),RUBBER)
		for s in [-1.,1.]:
			for j in 4:
				m.box(Vector3(s*.46,.535,.119-j*.095),Vector3(.172,.053,.043),"a0a8ae",Vector3(0,0,-.29*s))
			m.box(Vector3(.175*s,.418,-.319),Vector3(.224,.291,.067),"354358",Vector3(-.24,.41*s,.08*s))
			m.box(Vector3(.175*s,.44,-.364),Vector3(.182,.043,.032),"e58933",Vector3(-.24,.41*s,.08*s))
			# Layered shoulder guards and exposed shield cells.
			var joint := Vector3(.396*s,.486,-.316)
			for spec in [[0.,.033,.236,RUBBER],[.033,.052,.192,EDGE],[.052,.061,.144,"334661"],[.061,.069,.105,BLUE]]:
				m.pipe(joint+Vector3.FORWARD*spec[0],joint+Vector3.FORWARD*spec[1],spec[2],spec[3])
			for i in 6:
				var axis := Vector3(cos(i*PI/3.),sin(i*PI/3.),0.)
				m.box(joint+axis*.096+Vector3.FORWARD*.06,Vector3(.024,.022,.021),"ff9638")
			for i in 3:
				var plate := Vector3(.529*s,.538-.067*i,-.04)
				m.box(plate,Vector3(.071,.086,.37-.043*i),EDGE if i==0 else STEEL,Vector3(0,0,-s*.26))
				m.box(plate+Vector3.RIGHT*.039*s,Vector3(.02,.029,.217),BLUE if i==1 else RUBBER)
			m.box(Vector3(s*.185,.094,-.154),Vector3(.13,.178,.09),STEEL)
			m.box(Vector3(s*.185,.117,-.209),Vector3(.093,.04,.026),"fa9b46")
		armor = m.build(body)
		m = Parts.new(true)
		m.box(Vector3(0,.086,-.172),Vector3(.186,.206,.932),RUBBER)
		m.box(Vector3(0,.156,-.297),Vector3(.194,.096,.543),"e08732")
		for s in [-1,1]:
			m.pipe(Vector3(s*.063,.1,-.53),Vector3(s*.063,.1,-.87),.118,STEEL)
			m.pipe(Vector3(s*.063,.1,-.791),Vector3(s*.063,.1,-.915),.126,RUBBER)
		m.pipe(Vector3(-.14,-.041,-.187),Vector3(.14,-.041,-.187),.245,STEEL)
		for s in [-1,1]:
			m.pipe(Vector3(.063*s,.1,-.916),Vector3(.063*s,.1,-.922),.072,"070f18")
			for i in 4:
				m.pipe(Vector3(.063*s,.1,-.58-.046*i),Vector3(.063*s,.1,-.6-.046*i),.136,"c87a34")
			m.pipe(Vector3(.141*s,-.041,-.187),Vector3(.16*s,-.041,-.187),.167,"ce873f")
			for i in 4:
				m.box(Vector3(.094*s,.04+i*.032,.166),Vector3(.022,.017,.149),EDGE)
			for j in 8:
				var pivot := Vector3(s*.161,cos(j*PI/4)*.056-.041,sin(j*PI/4)*.056-.187)
				m.pipe(pivot,pivot+Vector3.RIGHT*s*.009,.019,RUBBER)
			for j in 7:
				m.box(Vector3(.098*s,.155,-.19-j*.046),Vector3(.014,.045,.023),STEEL,Vector3(.3,0,0))
		shotgun = m.build(body)
	armor.visible = heavy
	rifle.visible = not scatter
	shotgun.visible = scatter
	shotgun.transform = rifle.transform
