extends Node3D
## Local forward is -Z. Each articulated part reuses its species mesh.
const Parts := preload("res://surface/parts.gd")
static var cache := {}
var site: String
var hunter: bool
var torso: MeshInstance3D
var limbs: Array[MeshInstance3D] = []
var rest := 0.


func assemble(world: String, hostile: bool) -> void:
	site = world
	hunter = hostile
	var key := [site,hunter]
	if not cache.has(key):
		var body := Parts.new()
		var left := Parts.new()
		var right := Parts.new()
		var front := Parts.new()
		for section in [body,left,right,front]:
			section.hide_type = {"cinder":1,"mire":2,"vellum":3}[site]
		match site:
			"cinder":
				if hunter:
					_ram(body,front)
				else:
					_newt(body,front)
			"mire":
				if hunter:
					_mantis(body,front)
				else:
					_moth(body,front)
			"vellum":
				if hunter:
					_wolf(body,front)
				else:
					_hare(body,front)
		for side in [-1,1]:
			var limb := left if side == -1 else right
			if site == "mire" and not hunter:
				_wing(limb,side)
			else:
				_legs(limb,side)
		cache[key] = [body.draft.commit(),left.draft.commit(),right.draft.commit(),front.draft.commit()]
	for mesh in cache[key]:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		add_child(part)
		limbs.append(part)
	torso = limbs.pop_front()
	rest = {"cinder":.72,"mire":.92,"vellum":.82}[site] if hunter else {"cinder":.19,"mire":1.17,"vellum":.28}[site]
	if hunter:
		scale = Vector3.ONE*1.12


func _ram(m, head) -> void:
	m.oval(Vector3.ZERO,Vector3(1.46,1.1,2.26),"392735")
	for i in 6:
		var p := Vector3(0,.28,.79-i*.31)
		var w := 1.57-.13*absf(i-3)
		m.oval(p,Vector3(w,.96,.59),"502d30")
		m.oval(p+Vector3(0,.046,.057),Vector3(w*.98,.86,.51),"fc53139e")
		for s in [-1,1]:
			m.crystal(p+Vector3(s*.38,.23,0),Vector3(.31,.48,.32),"824138",Vector3(.63,0,-s*.63))
	m.oval(Vector3(0,.4,0),Vector3(.41,.88,1.43),"382236")
	for s in [-1,1]:
		for j in 6:
			var at := Vector3(s*.47,.34,-.76+.29*j)
			m.crystal(at,Vector3(.21,.37+.13*sin(j),.24),"af6137",Vector3(.62,j*.12,-s*.56))
		head.oval(Vector3(s*.34,.26,-1.556),Vector3(.049,.073,.079),"fff6b8")
	head.oval(Vector3(0,.14,-1.08),Vector3(1.03,.89,1.06),"952f1d")
	head.oval(Vector3(0,-.06,-1.52),Vector3(.69,.45,.49),"261d27")
	for s in [-1,1]:
		var a := Vector3(s*.35,.33,-.96)
		var b := Vector3(s*.89,.58,-.85)
		var c := Vector3(s*1.09,.32,-1.31)
		# Swept horn rings, eye socket and split lower jaw.
		head.oval(Vector3(s*.32,.245,-1.418),Vector3(.31,.24,.24),"2c1823")
		head.oval(Vector3(s*.32,.37,-1.395),Vector3(.43,.137,.29),"79352a",Vector3(0,0,.24*s))
		head.crystal(Vector3(s*.25,-.13,-1.6),Vector3(.16,.42,.17),"efc588",Vector3(-.67,0,-s*.34))
		head.oval(Vector3(s*.136,-.03,-1.742),Vector3(.096,.07,.07),"120f1b")
		for j in 7:
			var t := j/7.
			head.pipe(b.lerp(c,t),b.lerp(c,t+.065),.39-.061*t,"794333")
		head.pipe(a,b,.38,"bd7a45")
		head.pipe(b,c,.31,"dda45a")
		head.oval(b,Vector3.ONE*.37,"9b582a")
		# A tapered horn hooks down around the cheek and curls up at the tip.
		var last := c
		for j in 12:
			var t := (j+1)/12.
			var angle := t*PI*1.22
			var next := c+Vector3(s*(.12*sin(angle)-.18*t),.46*(cos(angle)-1.),-.42*sin(angle))
			var width := .34-.23*t
			head.pipe(last,next,width,"cd7633" if j<7 else "f4b852")
			head.pipe(last,last.lerp(next,.26),width+.018,"632624")
			head.pipe(last.lerp(next,.26),last.lerp(next,.41),width+.013,"ff82135c")
			last = next
		head.crystal(last,Vector3(.13,.38,.13),"ffe6ad",Vector3(.45,0,s*.37))
		for j in 3:
			head.crystal(Vector3(s*(.07+.16*j),.52,-1.23),Vector3(.2,.49-.09*j,.2),"ff772348",Vector3(.44,0,-s*.36))
		head.oval(Vector3(s*.34,.24,-1.52),Vector3(.17,.115,.13),"ffb02342")


func _mantis(m, claws) -> void:
	m.oval(Vector3(0,.06,.44),Vector3(.94,.83,1.74),"173d3b",Vector3(-.34,0,0))
	for j in 5:
		m.oval(Vector3(0,.17+j*.096,j*.234),Vector3(1.02-.09*j,.68,.46),"47884a" if j%2 else "215949")
	m.oval(Vector3(0,.36,-.36),Vector3(.51,1.37,.51),"508456",Vector3(-.48,0,0))
	m.oval(Vector3(0,.93,-.66),Vector3(.97,.43,.61),"759837")
	for s in [-1,1]:
		for i in 5:
			var base := Vector3(s*(.42-.04*i),.17+.1*i,.23*i)
			m.leaf(base,.17,.45,"a8cca3",Vector3(1.21,s*.59,-s*.6))
		m.pipe(Vector3(s*.14,.86,-.83),Vector3(s*.19,.71,-1.08),.057,"393125")
		m.pipe(Vector3(s*.19,.71,-1.08),Vector3(s*.045,.63,-1.04),.029,"dda876")
		m.oval(Vector3(s*.39,.99,-.79),Vector3(.31,.35,.39),"b4d73aa0")
		m.oval(Vector3(s*.41,.99,-.96),Vector3(.09,.22,.067),"192e33")
		m.crystal(Vector3(s*.18,.83,-.88),Vector3(.16,.37,.15),"ffce84",Vector3(-2.5,0,-.42*s))
		for j in 4:
			m.leaf(Vector3(s*.34,.36+j*.059,j*.24),.29,.82,"327268",Vector3(1.27,0,-s*.84))
		m.oval(Vector3(s*.58,1.58,-1.21),Vector3.ONE*.084,"d1f6836a")
		m.pipe(Vector3(s*.18,1.,-.73),Vector3(s*.58,1.58,-1.21),.04,"a4ce7d")
		m.leaf(Vector3(s*.16,.19,-.12),.66,1.73,"644079",Vector3(1.11,0,-s*.43))
		# Serrated petal crown and a folding outer blade on the moving arm.
		for k in 4:
			m.leaf(Vector3(s*(.06+.084*k),1.04,-.59),.2,.67-.055*k,"4ab88c" if k%2 else "b9f371",Vector3(.47,0,-s*(.14+.21*k)))
		var wrist := Vector3(s*.94,.84,-.85)
		for k in 7:
			var t := k/7.
			var point := wrist+Vector3(s*(.09*sin(t*PI)-.17*t*t),-.71*t,-.91*t)
			claws.crystal(point,Vector3(.14-.07*t,.43-.22*t,.17),"eeb557" if k%2 else "fff3bb",Vector3(-2.85,0,s*.82))
			claws.oval(point,Vector3(.21-.13*t,.24-.11*t,.3-.11*t),"286856",Vector3(.8,0,0))
		var elbow := Vector3(s*.94,.84,-.85)
		claws.pipe(Vector3(s*.18,.29,-.38),elbow,.16,"83aa52")
		claws.oval(elbow,Vector3.ONE*.29,"a8d745")
		claws.crystal(elbow,Vector3(.25,1.24,.36),"c7f698",Vector3(-2.22,0,s*.28))
		for j in 4:
			claws.crystal(elbow+Vector3(-s*.068*j,-.13*j,-.18*j),Vector3(.08,.21,.1),"f5e299",Vector3(-2.6,0,s*.41))


func _wolf(m, head) -> void:
	m.oval(Vector3(0,.04,0),Vector3(.83,.94,2.29),"7486b5")
	m.oval(Vector3(0,.18,-.51),Vector3(1.16,1.18,1.12),"b6c6db")
	m.oval(Vector3(0,.33,1.21),Vector3(.34,.44,1.37),"d4e4f5",Vector3(-.51,.21,0))
	for j in 7:
		var p := Vector3(0,.39,-.79+j*.24)
		m.crystal(p,Vector3(.28,.96-.08*j,.39),"8ad9ff89",Vector3(.87,0,0))
		for s in [-1,1]:
			m.crystal(p+Vector3(s*.32,0,0),Vector3(.21,.77-.056*j,.41),"5573ad",Vector3(1.12,0,-s*.61))
	for s in [-1,1]:
		# Offset the two layers to leave dark facets between the pale shafts.
		for j in 7:
			var root := Vector3(s*.34,.53-.093*j,-.86+.042*j)
			var tilt := Vector3(.59+.215*j,s*.14,-s*.91)
			head.crystal(root,Vector3(.26,.93-.051*j,.31),"488dce" if j%2 else "58c2f478",tilt)
			head.crystal(root+Vector3(0,.016,-.09),Vector3(.13,.81-.045*j,.17),"c2f6ff",tilt)
		head.crystal(Vector3(.16*s,.19,-1.61),Vector3(.092,.34,.115),"d6faff",Vector3(-2.96,0,s*.11))
		head.crystal(Vector3(.21*s,.55,-1.36),Vector3(.14,.48,.12),"80ccee",Vector3(.42,0,-s*1.04))
		for j in 8:
			m.leaf(Vector3(s*.32,.49-.064*j,-.7),.25,.73,"dcebf4" if j%2 else "9ab7d1",
				Vector3(1.02+.11*j,s*.48,-s*.37))
		for i in 3:
			head.pipe(Vector3(.18*s,.28,-1.6+i*.047),Vector3(.48*s,.19+i*.04,-1.81),.009,"f8ffff")
	head.oval(Vector3(0,.41,-1.03),Vector3(.79,.81,.96),"dee5f6")
	head.oval(Vector3(0,.28,-1.49),Vector3(.46,.39,.64),"475273")
	head.oval(Vector3(0,.35,-1.74),Vector3(.33,.24,.22),"1b1a34")
	for s in [-1,1]:
		for j in 5:
			var p := Vector3(s*(.31+.04*sin(j)),.56-j*.104,-1.09)
			head.crystal(p,Vector3(.26,.56-.034*j,.29),"bed9ef" if j%2 else "859cc4",Vector3(2.09,0,-s*.73))
		head.oval(Vector3(s*.24,.49,-1.32),Vector3(.254,.151,.19),"182744",Vector3(0,0,s*.2))
		head.oval(Vector3(0,.139,-1.43),Vector3(.416,.147,.59),"c8dfee")
		head.crystal(Vector3(s*.26,.58,-.96),Vector3(.28,.63,.31),"695a93",Vector3(.32,0,-s*.24))
		head.oval(Vector3(s*.257,.48,-1.395),Vector3(.14,.09,.15),"53faff00")
		head.crystal(Vector3(s*.18,.31,-1.62),Vector3(.12,.33,.11),"e5ffff",Vector3(PI,0,0))


func _legs(m, s: int) -> void:
	var insect := site == "mire"
	var count := 3 if hunter and site != "vellum" else 2
	var ink: String = {"cinder":"532d2a","mire":"31714f","vellum":"627498"}[site]
	var len_scale := 1. if hunter else .34
	var low: float = {"cinder":.72,"mire":.92,"vellum":.82}[site] if hunter else (.19 if site=="cinder" else .28)
	var thickness := (.132 if insect else .295)*len_scale
	for i in count:
		var sign_x := s if i%2 == 0 else -s
		var z := (float(i)/(count-1)-.5)*1.23*len_scale
		var hip := Vector3(sign_x*.31*len_scale,0,z)
		var knee := Vector3(sign_x*(1.08 if insect else .51)*len_scale,low*(.34 if insect else -.45),z*1.26)
		var foot := Vector3(sign_x*(1.43 if insect else .54)*len_scale,-low+.06*len_scale,z*1.39-.1*len_scale)
		m.pipe(hip,knee,thickness,ink)
		m.oval(knee,Vector3.ONE*thickness*1.23,ink)
		m.pipe(knee,foot,thickness*.69,ink)
		if insect:
			m.crystal(knee,Vector3(.12,.29,.12),"84bf62",Vector3(.44,0,-sign_x*.84))
			m.crystal(foot,Vector3(.12,.3,.15),"1c3035",Vector3(-1.74,0,-sign_x*.47))
		else:
			m.oval(hip.lerp(knee,.45),Vector3(.42,.57,.52)*len_scale,ink)
			m.oval(foot,Vector3(.29,.17,.39)*len_scale,"273044")
			for toe in [-1,0,1]:
				m.crystal(foot+Vector3(.091*toe,0,-.095)*len_scale,Vector3(.112,.22,.11)*len_scale,
					"b9c4db" if site=="vellum" else "ac7856",Vector3(-1.72,0,-.24*toe))


func _newt(m, tail) -> void:
	m.oval(Vector3.ZERO,Vector3(.36,.26,.94),"a94926")
	m.oval(Vector3(0,.02,-.39),Vector3(.4,.25,.43),"ea7331")
	for j in 6:
		m.oval(Vector3(0,.12,-.31+.12*j),Vector3(.1,.082,.09),"ffe13575")
	for s in [-1,1]:
		for j in 3:
			var gill := Vector3(.142*s,.035,-.374+.047*j)
			var end := gill+Vector3(s*(.148+.044*j),.25-.084*j,.13+.045*j)
			m.pipe(gill,end,.033,"b43134")
			for k in 5:
				var tip := gill.lerp(end,.2+.19*k)
				m.leaf(tip,.047,.097-.008*k,"ff704435",Vector3(.74,0,s*.31))
			m.oval(end,Vector3.ONE*.048,"ffda5c6a")
		for j in 6:
			m.oval(Vector3(.148*s,.061,-.27+.089*j),Vector3(.059,.048,.069),"fdc54b82" if j%2 else "61212a")
		m.oval(Vector3(.159*s,.061,-.475),Vector3(.091,.1,.11),"2d1426")
		m.oval(Vector3(.174*s,.071,-.509),Vector3(.038,.041,.067),"ffde604f")
		for j in 5:
			m.crystal(Vector3(.085*s,.08,-.28+.14*j),Vector3(.089,.146,.11),"ffae46",Vector3(.8,0,-s*.4))
	for j in 6:
		tail.leaf(Vector3(0,.048,.36+.093*j),.085,.27-.021*j,"fd6830" if j%2 else "ffb929",Vector3(.68,0,0))
	tail.crystal(Vector3(0,0,.29),Vector3(.23,.83,.21),"f89d46",Vector3(1.64,0,0))


func _moth(m, head) -> void:
	m.oval(Vector3.ZERO,Vector3(.15,.17,.54),"ffdb6c36")
	head.oval(Vector3(0,0,-.24),Vector3.ONE*.18,"332841")
	for s in [-1,1]:
		head.oval(Vector3(.062*s,0,-.301),Vector3.ONE*.087,"75cbe488")
		head.oval(Vector3(.22*s,.15,-.47),Vector3.ONE*.057,"ffcb5555")
		head.pipe(Vector3(.05*s,0,-.28),Vector3(s*.22,.15,-.47),.016,"f6de8c")


func _wing(m, s: int) -> void:
	# Streamers and terminal lanterns move with the hindwing.
	var last := Vector3(.31*s,0,.29)
	for j in 8:
		var t := (j+1)/8.
		var next := Vector3(s*(.31+.37*t+.077*sin(t*TAU)),.062*sin(PI*t)-.132*t,.29+.59*t)
		m.oval(last.lerp(next,.5),Vector3(.19-.12*t,.04,.23),"624288" if j%2 else "4254a0",Vector3(0,s*.5,0))
		m.pipe(last+Vector3.UP*.022,next+Vector3.UP*.022,.017,"74efc983")
		last = next
	m.oval(last,Vector3(.17,.09,.21),"341f4d")
	m.oval(last+Vector3.UP*.018,Vector3(.123,.09,.158),"ffbb425e")
	m.oval(last+Vector3.UP*.037,Vector3(.072,.071,.089),"fffdd2")
	for j in 2:
		var p := Vector3(s*(.39-j*.12),0,-.11+.36*j)
		m.oval(p,Vector3(.79-.23*j,.062,.46),"4eddb48a" if j else "bb88f38b",Vector3(0,s*.44,0))
		var eye := p+Vector3(.11*s,.035,0)
		m.oval(eye,Vector3(.268,.023,.252),"3f2364")
		m.oval(eye+Vector3.UP*.01,Vector3(.195,.022,.19),"ffe6a777")
		m.oval(eye+Vector3.UP*.02,Vector3(.119,.022,.121),"292151")
		for k in 12:
			var rim := Basis(Vector3.UP,s*.44)*Vector3(.36*s*cos(k*.23-1.25),.011,.21*sin(k*.23-1.25))
			m.oval(p+rim*(1.-j*.28),Vector3(.042,.026,.047),"925dd1" if k%2 else "f6dd8b")
		for k in 5:
			var radial := Basis(Vector3.UP,s*.44)*Vector3(s*.31*cos(k*.67-1.34),.031,.183*sin(k*.67-1.34))
			m.pipe(Vector3(0,.019,0),p+radial,.009,"502f64")
			m.oval(p+radial,Vector3(.05,.018,.043),"fbdb9895")


func _hare(m, head) -> void:
	m.oval(Vector3.ZERO,Vector3(.46,.48,.81),"e1ebf3")
	m.oval(Vector3(0,.18,.4),Vector3.ONE*.27,"ede3ff")
	head.oval(Vector3(0,.24,-.33),Vector3(.39,.42,.45),"afc8e0")
	for s in [-1,1]:
		m.oval(Vector3(s*.147,.02,.19),Vector3(.28,.48,.41),"acbfdd")
		head.oval(Vector3(s*.054,.184,-.521),Vector3(.125,.104,.123),"f2f1ee")
		head.oval(Vector3(0,.223,-.585),Vector3(.079,.053,.04),"6c5368")
		head.oval(Vector3(.11*s,.54,-.22),Vector3(.09,.47,.094),"ceacdc",Vector3(.63,0,-s*.25))
		head.oval(Vector3(.11*s,.54,-.18),Vector3(.113,.53,.12),"697aa6",Vector3(.63,0,-s*.25))
		head.oval(Vector3(.15*s,.27,-.45),Vector3.ONE*.09,"273347")
		head.oval(Vector3(.17*s,.286,-.484),Vector3.ONE*.024,"d9fafe")
		for j in 4:
			head.pipe(Vector3(.064*s,.19,-.562),Vector3(.29*s,.17+j*.021,-.61+j*.012),.006,"e7f4ff")


func animate(u: Dictionary, run) -> void:
	position = Vector3(u.pos.x,run.height(u.pos)+rest+float(u.get("leap",0.)),u.pos.y)
	rotation.y = atan2(-u.face.x,-u.face.y)
	var t: float = run.elapsed+u.id
	var step := sin(float(u.stride))
	var wind := float(u.get("wind",0.))
	# Tilt into the ground instead of balancing horizontally on a slope.
	var reach := .85 if hunter else .3
	if hunter or site!="mire":
		var rise: float = run.height(u.pos+u.face*reach)-run.height(u.pos-u.face*reach)
		rotation.x = clampf(atan2(rise,reach*2.),-.48,.48)
	if not hunter and site == "mire":
		position.y += .3*sin(t*3.3)
		limbs[0].rotation.z = sin(t*19.)*.94
		limbs[1].rotation.z = -limbs[0].rotation.z
	else:
		# Opposing diagonal leg groups alternate contact and recovery.
		var swing := step*(.13 if hunter else .05)
		for i in 2:
			var phase := swing if i == 0 else -swing
			limbs[i].position.z = phase
			limbs[i].position.y = maxf(0.,cos(u.stride)*(1. if i==0 else -1.))*absf(swing)
		if not hunter and site == "vellum":
			position.y += maxf(0.,step)*.22
	torso.position.y = .032*sin(t*3.7)+.029*absf(step)-.17*wind
	torso.rotation.z = .042*step+float(u.get("flash",0.))*2.1
	limbs[2].position.y = torso.position.y
	limbs[2].rotation.x = -.48*wind+.07*sin(t*2.2)
	if not hunter and site == "cinder":
		limbs[2].rotation.y = .56*step
