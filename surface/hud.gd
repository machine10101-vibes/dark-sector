extends Control

const WHITE := Color("f0f6ff")
const CYAN := Color("76efff")
const GOLD := Color("ffc562")
const MINT := Color("75ffae")
const RED := Color("ff725c")
const INK := Color("090e20e6")
const DIM := Color("a4bcd2")
var trip
var drawn_screen := ""
var k := 1.
var w: float
var h: float
var zones := {}
var scope_center := Vector2.ZERO
var scope_radius := 1.
var chart := Rect2()
var tall := false


func pick(p: Vector2) -> String:
	var closest := ""
	var distance := INF
	for id in zones:
		if not zones[id].has_point(p/k):
			continue
		if id.begins_with("dot_") or id=="home_dot":
			var d: float = (p/k).distance_squared_to(zones[id].get_center())
			if d<distance:
				closest = "home" if id=="home_dot" else "pin_"+id.trim_prefix("dot_")
				distance = d
		elif id=="log":
			return "pause"
		elif id=="resume_btn":
			return "resume"
		else:
			return id
	return closest


func _text(s: String, p: Vector2, px := 18, col := WHITE, center := true, title := false) -> void:
	var f := ThemeKit.DISPLAY if title else ThemeKit.CONSOLE
	# Rasterize at canvas resolution, particularly on portrait displays.
	draw_set_transform(Vector2.ZERO)
	p *= k
	px = roundi(px*k)
	if center:
		p.x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string_outline(f,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,roundi(4*k),Color("040817dd"))
	draw_string(f,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)


func _button(id: String, label: String, r: Rect2, active := false) -> void:
	zones[id] = r
	draw_rect(r,Color("154560") if active else Color("10192c"))
	draw_rect(r,CYAN if active else Color("47617b"),false,1.5)
	if active:
		draw_rect(Rect2(r.position,Vector2(4,r.size.y)),CYAN)
	_text(label,r.get_center()+Vector2(0,7),22,WHITE if active else DIM)


func _draw() -> void:
	if trip == null or trip.body.is_empty() or size.x < 10:
		return
	zones.clear()
	drawn_screen = trip.screen
	tall = size.aspect() <= 1.24
	k = minf(size.x/568.,size.y/870.) if tall else size.y/720.
	w = size.x/k
	h = size.y/k
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
	match trip.screen:
		"map": _map()
		"survey": _survey()
		"descent":
			draw_rect(Rect2(0,0,w,h),Color(WHITE,smoothstep(.88,1.,trip.descent)))
			_text("JUMPER    /    "+trip.body.name.to_upper(),Vector2(w*.5,h-121),18,CYAN,true,true)
			_text("%s KM    ·    DESCENDING" % snappedf(trip.altitude,.1),Vector2(w*.5,h-86),25)
			draw_rect(Rect2(w*.5-168,h-64,336,3),INK)
			draw_rect(Rect2(w*.5-168,h-64,336*trip.descent,3),GOLD)
			_button("skip","Skip",Rect2(w-112,22,90,47))
		"landing","ascent":
			var returning: bool = trip.screen=="ascent"
			var stage := "Landing" if trip.deployment < .52 else "Opening service bay"
			if returning:
				stage = "Liftoff" if trip.deployment<.52 else "Securing cargo"
			var progress: float = 1.-trip.deployment if returning else trip.deployment
			draw_rect(Rect2(w*.5-199,h-108,398,67),INK)
			_text(stage.to_upper(),Vector2(w*.5,h-66),21,CYAN,true,true)
			draw_rect(Rect2(w*.5-199,h-43,398*progress,3),GOLD)
			_button("skip","Skip",Rect2(w-112,22,90,47))
		"jumper": _jumper()
		"walk","pause","down":
			_walk()
			if trip.screen != "walk":
				zones.clear()
				_pause()


func _map() -> void:
	var width := 458. if not tall else minf(534.,w-34.)
	var x := w-width-50. if not tall else (w-width)*.5
	var y := (h-624.)*.5 if not tall else h-660.
	_plate(Rect2(x,y,width,624),CYAN,"",true)
	x += 24
	width -= 48
	var center := x+width*.5
	_text("PLANETFALL",Vector2(x,y+45),27,WHITE,false,true)
	_text("PRACTICE" if trip.practice else "CAMPAIGN",Vector2(x+width-46,y+43),17,GOLD)
	if trip.practice:
		var span := (width+6.)/float(Game.defs.system.planets.size())
		for i in Game.defs.system.planets.size():
			var item: Dictionary = Game.defs.system.planets[i]
			_button(item.id,item.name,Rect2(x+i*span,y+66,span-6.,48),trip.body.id == item.id)
	else:
		_text(trip.body.name.to_upper()+"    /    JUMPER",Vector2(x,y+99),24,CYAN,false,true)
	var selected: Dictionary = trip.atlas.at_pin(trip.pin)
	var place: String = trip.Sortie.SITES[trip.body.id] if trip.pin == Vector2.ZERO else "%.2f°   %.2f°" % [trip.pin.y,trip.pin.x]
	_text(place,Vector2(x,y+142),18,CYAN,false)
	_text("%d km radius" % trip.body.radius_km,Vector2(x+width-102,y+142),17,DIM,false)
	chart = Rect2(x,y+155,width,155)
	zones.pin = chart
	draw_texture_rect(trip.chart.texture,chart,false)
	draw_rect(chart,Color("0813242b"))
	for i in range(1,8):
		draw_line(chart.position+Vector2(width*i/8.,0),chart.position+Vector2(width*i/8.,155),Color(WHITE,.22))
	for i in range(1,4):
		draw_line(chart.position+Vector2(0,i*155./4.),chart.position+Vector2(width,i*155./4.),Color(WHITE,.22))
	var pin: Vector2 = chart.get_center()+trip.pin*chart.size/Vector2(360,-180)
	draw_line(Vector2(chart.position.x,pin.y),Vector2(chart.end.x,pin.y),Color(CYAN,.68),1.)
	draw_line(Vector2(pin.x,chart.position.y),Vector2(pin.x,chart.end.y),Color(CYAN,.68),1.)
	_brackets(Rect2(pin-Vector2(16,16),Vector2(32,32)),WHITE)
	draw_circle(pin,11,INK)
	draw_circle(pin,9,WHITE,false,2,true)
	draw_circle(pin,3,GOLD)
	for i in 4:
		var zone: Dictionary = trip.Sortie.Atlas.WORLDS[trip.body.id][i]
		var active: bool = zone.id == selected.id
		var cell := Vector2(x+(i%2)*(width*.5+3.),y+319+58*(i/2))
		var box := Rect2(cell,Vector2(width*.5-3.,52))
		zones["biome_"+str(i)] = box
		draw_rect(box,Color("163e51") if active else Color("101e30"))
		draw_rect(box,CYAN if active else Color("31465f"),false,1.25)
		draw_rect(Rect2(cell+Vector2(6,7),Vector2(5,38)),Color(zone.color))
		draw_texture_rect(SectorArt.texture(zone.id),Rect2(cell+Vector2(13,6),Vector2(40,40)),false)
		_text(zone.label,cell+Vector2(56,21),17,WHITE,false)
		var key: String = trip.Sortie.Atlas.stock_key(trip.body.id,zone.id)
		var amount := "" if trip.practice else "  ×%d" % Game.sim.deposits.get(key,0)
		_text(zone.name+amount,cell+Vector2(56,42),16,GOLD if active else DIM,false)
	# Give the selected landing target its own readout over the globe.
	if not tall or h>1030.:
		var card := Rect2(32,h-153,minf(498.,x-91.),119) if not tall else Rect2(x,y-111,width,100)
		var at := card.position
		var tone := Color(selected.color).lightened(.4)
		_plate(card,tone,"",true)
		draw_texture_rect(SectorArt.texture(selected.id),Rect2(at+Vector2(13,15),Vector2(68,68)),false)
		_text("LANDING ZONE    /    "+trip.body.name.to_upper(),at+Vector2(93,26),15,tone,false)
		_text(selected.label.to_upper(),at+Vector2(93,54),20,WHITE,false,true)
		_text(selected.name+"    ·    "+place,at+Vector2(93,78),16,DIM,false)
		if not tall:
			draw_line(at+Vector2(16,88),card.end-Vector2(16,31),Color(tone,.36))
			_text("SELECT A BIOME OR PLACE A PIN ON THE MAP",at+Vector2(19,108),15,tone,false)
	var warning: bool = trip.body.protected and not trip.practice
	var species: Dictionary = trip.Sortie.Fauna.SPECIES[trip.body.id]
	var extras: Array = trip.Sortie.Atlas.EXTRAS[trip.body.id]
	_text("Green marker   /   "+extras[0].name,Vector2(center,y+448),16,MINT)
	var hint: String = "Protected   /   Samples raise Compact heat" if warning else species.hunter+"   ·   "+extras[1].name
	_text(hint,Vector2(center,y+469),16,GOLD if warning else DIM)
	zones.land = Rect2(x,y+480,width,57)
	draw_rect(zones.land,CYAN)
	draw_colored_polygon([Vector2(x+22,y+517),Vector2(x+34,y+495),Vector2(x+46,y+517),Vector2(x+34,y+512)],INK)
	draw_string(ThemeKit.CONSOLE,Vector2(x+54,y+516),"Land in "+selected.label,HORIZONTAL_ALIGNMENT_LEFT,width-82,22,INK)
	draw_polyline([Vector2(x+width-29,y+500),Vector2(x+width-21,y+508),Vector2(x+width-29,y+516)],INK,2.)
	_button("reset","Default pad",Rect2(x,y+547,width*.57,51))
	_button("exit","Back",Rect2(x+width*.57+9,y+547,width*.43-9,51))


func _pause() -> void:
	draw_rect(Rect2(0,0,w,h),Color("030914b8"))
	var run = trip.run
	var down: bool = trip.screen=="down"
	var frame := Rect2(w*.5-265,h*.5-322,530,644)
	_plate(frame,RED if down else CYAN,"",true)
	var a := frame.position+Vector2(20,0)
	var mid := a+Vector2(245,0)
	_text("SIGNAL LOST" if down else "FIELD LOG",a+Vector2(0,41),24,WHITE,false,true)
	_text(trip.body.name.to_upper()+"    /    %d sites" % run.mapped.size(),a+Vector2(397,39),18,CYAN)
	var coords: Vector2 = run.coordinates()
	_text("%.5f°     %.5f°     ·     %d m traveled" % [coords.y,coords.x,run.traveled],mid+Vector2(0,75),18,DIM)
	var gear: bool = trip.gear_log
	var orders: bool = trip.orders_open and not down
	for i in (2 if down else 4):
		var active: bool = (i==0 and not gear and not orders) or (i==1 and gear and not orders) or (i==2 and orders)
		var label: String = ["Cargo","Loadout","Orders","Scanner"][i]
		_button(["cargo_log","gear_log","missions","survey"][i],label,Rect2(a+Vector2(124*i,92),Vector2(118,48)),active)
	if orders:
		_orders(run,a)
	elif gear:
		var gear_rows := [
			["Suit",("Heavy" if run.bay.plans.get("rig",0)==1 else "Scout")+"    /    %.1f m/s" % run.bay.speed()],
			["Protection","%d HP    /    %d shield" % [run.hp,run.shield]],
			["Medical","%d carried    /    %d stored" % [run.meds,run.bay.kits]]]
		for i in 2:
			var label := "Carbine" if i==0 else "Scattergun"
			var status := "Racked" if run.bay.stowed[i] else "%d + %d" % [run.magazine[i],run.reserve[i]]
			gear_rows.append([label,status+"    /    %d stored" % run.bay.ammo[i]])
		var upgrades := 0
		for site in run.bay.TECH:
			for suffix in ["","_2","_3"]:
				upgrades += int(run.bay.plans.has(site+suffix))
		gear_rows.append(["Research","%d / 9 installed" % upgrades])
		for j in gear_rows.size():
			var row := a+Vector2(0,152+j*44)
			draw_rect(Rect2(row,Vector2(490,41)),Color("102238"))
			_text(gear_rows[j][0],row+Vector2(15,28),19,CYAN,false)
			_text(gear_rows[j][1],row+Vector2(326,28),19,WHITE)
		_text("Service gear at the jumper    /    %d m" % ceili(run.bay.distance(run)),mid+Vector2(0,439),17,MINT)
	else:
		_text("MATERIAL   /   SOURCE",a+Vector2(9,164),14,DIM,false)
		for j in 4:
			_text(["PACK","BAY","HOLD","TRACK"][j],a+Vector2([228,285,343,433][j],164),14,DIM)
		var list: Array = run.bay.items(run.site)
		for i in list.size():
			var row := a+Vector2(0,171+i*41)
			var item: Dictionary = list[i]
			var selected: bool = trip.nav.tracking==item.id
			var target: Dictionary = {} if down else trip.nav.source(run,item.id)
			var enabled: bool = not down and (selected or not target.is_empty())
			var ink := RED if i==5 else MINT
			var rect := Rect2(row,Vector2(490,39))
			var hover: bool = enabled and not trip.touch and rect.has_point(trip.pointer/k)
			draw_rect(rect,Color("17415a") if hover or selected else Color("102238"))
			draw_texture_rect(SectorArt.texture(item.id),Rect2(row+Vector2(5,1),Vector2(37,37)),false)
			_text(item.name,row+Vector2(48,17),17,WHITE,false)
			var origin: String = item.get("label","Outcrops" if i==4 else run.Fauna.SPECIES[run.site].hunter)
			_text(origin,row+Vector2(48,33),14,ink if enabled else DIM,false)
			for j in 3:
				var count := int([run.pack,run.bay.locker,run.bay.cargo][j].get(item.id,0))
				_text(str(count),row+Vector2(228+j*57,26),18,MINT if count else DIM)
			var cue := "Empty" if run.remaining(item.id)==0 else "No signal"
			if down:
				cue = "—"
			elif enabled:
				zones["track_"+item.id] = rect
				cue = "Stop" if selected else "%d m" % ceili(trip.nav.delta(run,target).length())
				draw_rect(Rect2(row+Vector2(379,3),Vector2(108,33)),Color(ink,.13))
				draw_rect(Rect2(row+Vector2(379,3),Vector2(108,33)),Color(ink,.68),false,1.)
				if not selected:
					_diamond(row+Vector2(395,20),5.,ink)
			_text(cue,row+Vector2(441 if enabled and not selected else 433,25),16,ink if enabled else DIM)
		var used: int = run.bay.pack_size(run)
		_text("PACK   %d / %d    ·    %d HOLD FREE" % [used,run.bay.capacity(),maxi(0,run.room-run.samples)],a+Vector2(6,437),16,CYAN,false)
		_gauge(Rect2(a+Vector2(6,445),Vector2(238,6)),float(used)/run.bay.capacity(),MINT,run.bay.capacity())
		if not down:
			var tag := "Send to locker  ×1" if run.courier_ready else "Courier used"
			if used<=0 and run.courier_ready:
				tag = "Pack empty"
			_scanner_button("courier",tag,Rect2(a+Vector2(259,418),Vector2(231,40)),used>0 and run.courier_ready,true)
	var info := "Practice only   /   Campaign unchanged" if trip.practice else "Return to orbit to keep survey data and samples"
	if down:
		info = "Rescue complete   /   Field pack lost"
	elif trip.body.protected and run.samples>0 and not trip.practice:
		info = "Protected samples will raise Compact heat"
	_text(info,mid+Vector2(0,473),18,GOLD)
	_button("retry" if down else "resume","Redeploy" if down else "Resume",Rect2(a+Vector2(0,495),Vector2(227,56)),true)
	if not down and not trip.practice:
		_button("return","Return to orbit",Rect2(a+Vector2(239,495),Vector2(251,56)))
		_button("exit","Abort and discard field pack",Rect2(a+Vector2(0,565),Vector2(490,53)))
	else:
		_button("exit","Back to title" if trip.practice else "Back to ship",Rect2(a+Vector2(239,495),Vector2(251,56)))
		if not down:
			var tip := "Tap a distance to track the nearest source"
			if gear:
				tip = "Time a green reload for +50% on the next shot"
			elif orders:
				tip = "One field order per landing"
			_text(tip,mid+Vector2(0,599),18,DIM)


func _orders(run, a: Vector2) -> void:
	for i in run.ORDERS.size():
		var job: Array = run.ORDERS[i]
		var point := a+Vector2(0,156+i*92)
		var active: bool = run.assignment==i
		var ink := MINT if active else (CYAN if run.assignment<0 else DIM)
		_plate(Rect2(point,Vector2(490,84)),ink)
		_text(job[0].to_upper(),point+Vector2(15,26),17,ink,false,true)
		_text(job[1]+"    /    "+job[3],point+Vector2(15,54),17,WHITE,false)
		if run.assignment<0:
			_button("take_"+str(i),"Accept",Rect2(point+Vector2(366,16),Vector2(110,52)))
		elif active:
			_gauge(Rect2(point+Vector2(15,65),Vector2(456,6)),float(run.progress())/job[2],ink,mini(15,job[2]))
			_text("PAID" if run.completed else "%d / %d" % [run.progress(),job[2]],point+Vector2(420,36),18,ink)
		else:
			_text("LOCKED",point+Vector2(419,40),16,DIM)
	_text("Progress starts on acceptance. Rewards apply automatically.",a+Vector2(245,448),16,GOLD)


func _circle(p: Vector2, r: float, id: String, glyph: String, key: String, col: Color, wait := 0.) -> void:
	zones[id] = Rect2(p-Vector2.ONE*(r+6),Vector2.ONE*(r+6)*2)
	draw_circle(p,r,INK)
	draw_circle(p,r,col if wait<=0 else DIM,false,2.,true)
	var duration: float = trip.run.bay.grenade_delay() if id=="grenade" else (1.8 if trip.run.bay.plans.has("vellum_2") else 2.7)
	var fill := clampf(1.-wait/duration,0.,1.)
	draw_arc(p,r-5,-PI/2.,-PI/2.+TAU*fill,40,Color(col,.44 if wait<=0 else 1.),2.4,true)
	if wait > 0:
		_text("%.1f" % wait,p+Vector2(0,7),22,DIM)
	else:
		match glyph:
			"dash":
				for i in [-1,0,1]:
					var a := p+Vector2(i*9,0)
					draw_polyline(PackedVector2Array([a+Vector2(-3,-9),a+Vector2(3,0),a+Vector2(-3,9)]),col,3.,true)
			"+":
				draw_rect(Rect2(p-Vector2(10,3),Vector2(20,6)),col)
				draw_rect(Rect2(p-Vector2(3,10),Vector2(6,20)),col)
			"view":
				draw_circle(p-Vector2(3,3),12,col,false,2.5,true)
				draw_line(p+Vector2(6,6),p+Vector2(16,16),col,3.5,true)
				draw_line(p-Vector2(9,3),p+Vector2(3,-3),col,2.)
				if trip.yard.distance>=1.3:
					draw_line(p-Vector2(3,9),p+Vector2(-3,3),col,2.)
			"fire","scan":
				draw_circle(p,r*.4,col,false,2.,true)
				for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					draw_line(p+v*r*.27,p+v*r*.6,col,2.)
				draw_circle(p,3,col)
			"frag":
				for i in 6:
					draw_circle(p+Vector2.from_angle(i*PI/3.)*8.,3.6,col)
				draw_circle(p,3.6,col)
			_: _text(glyph,p+Vector2(0,6),19,col)
	if id == "med" and (trip.touch or tall):
		_text(str(trip.run.meds),p+Vector2(19,23),19)
	if key != "" and not trip.touch and not tall:
		_text(key,p+Vector2(0,r+17),15)


func _project(pos: Vector2, up: float) -> Vector2:
	var point := Vector3(pos.x,trip.run.height(pos)+up,pos.y)
	if trip.cam.is_position_behind(point):
		return Vector2(-1000,-1000)
	return trip.cam.unproject_position(point)*Vector2(w,h)/Vector2(trip.view.size)


func _walk() -> void:
	var run = trip.run
	if run.hurt > 2.51:
		draw_rect(Rect2(0,0,w,h),Color(RED,(run.hurt-2.51)*.5))
	var goal: Dictionary = trip.nav.objective(run)
	for region in run.signals():
		var dist: float = run.pos.distance_to(region.pos)
		if dist > 25 or region.done:
			continue
		var p := _project(region.pos,1.8)
		# Keep the first harvest cue clear of the controls on uphill landings.
		if dist <= 12. and p.x > 105. and p.x < w-105. and p.y > -180.:
			p.y = maxf(p.y,320. if tall else 148.)
		if absf(p.x-w*.5)<103. and p.y>h*.42 and p.y<h*.69:
			p.y = h*.42
		if p.y < (320 if tall else 147) or p.y > h-125 or p.x < 0 or p.x > w:
			continue
		if p.x>w-205 and p.y<292 or (p.x<241 and p.y<194):
			continue
		var col := RED if region.guarded else _tint(region.kind)
		var label: String = region.kind
		if region.has("resource"):
			label = ("Recover " if region.kind=="cache" else "")+region.resource.name
			if run.remaining(region.resource.id) == 0:
				label += "  ·  empty"
				col = DIM
		if region.kind=="vent":
			label = "Vent · "+label
		var caption := "%s   %d m" % [label.to_upper(),ceili(dist)]
		var margin := ThemeKit.CONSOLE.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x*.5+8.
		var selected: bool = typeof(goal.get("tile"))==typeof(region.tile) and goal.tile==region.tile
		var icon: bool = selected and region.has("resource")
		margin += 17. if icon else 0.
		var left := 222. if not tall and p.y<204 else 0.
		var right := w-185. if p.y<301 else w
		p.x = clampf(p.x,left+margin+5,right-margin-5)
		var tag := Rect2(p-Vector2(margin,22),Vector2(margin*2,28))
		draw_rect(tag,Color("04111ee0") if selected else Color("04111e80"))
		if selected:
			_brackets(tag,col)
		if icon:
			draw_texture_rect(SectorArt.texture(region.resource.id),Rect2(tag.position+Vector2(3,-1),Vector2(30,30)),false)
		_text(caption,p+Vector2(15 if icon else 0,0),18,col)
		draw_polyline(PackedVector2Array([p+Vector2(-6,7),p+Vector2(0,13),p+Vector2(6,7)]),col,2,true)
	for drop in run.drops:
		var at: Vector2 = run.base+drop.at
		var dist: float = run.pos.distance_to(at)
		var mark := _project(at,1.35)
		if dist<20. and Rect2(106,155,w-212,h-290).has_point(mark):
			_plate(Rect2(mark-Vector2(95,22),Vector2(190,31)),GOLD)
			_text("AMMO   /   %d m    ·    %ds" % [ceili(dist),ceili(drop.life)],mark,16,GOLD)
	var threat := ""
	var urgency := INF
	for u in run.units:
		if run.pos.distance_squared_to(u.pos)>576.:
			continue
		var height := 2.26 if u.heavy else 2.
		if u.has("species"):
			height = (3.17 if run.site=="mire" else 2.38)+u.leap
		var p := _project(u.pos,height)
		if u.get("stun",0.)>0.:
			_text("STUN   %.1f s" % u.stun,p-Vector2(0,8),17,CYAN)
		elif u.has("species"):
			if u.wind>0. or u.travel>0.:
				_warning(u)
				var source: Vector2 = (u.pos-run.pos).rotated(trip.yard.yaw)
				var bearing := source.angle()
				var pulse := .68+.3*cos(run.elapsed*16.)
				draw_arc(Vector2(w*.5,h*.61),76,bearing-.37,bearing+.37,20,Color(RED,pulse),4.,true)
				var windup: float = u.wind
				if windup<urgency:
					urgency = windup
					var side: String = ["RIGHT","BEHIND","LEFT","AHEAD"][posmod(roundi(bearing/(PI*.5)),4)]
					var alert := "DODGE" if windup<=0. else "%.1f s" % windup
					threat = "%s    /    %s    /    %s" % [u.species.attack.to_upper(),side,alert]
			if p.y>=70. and p.y<h-85. and p.x>64. and p.x<w-64.:
				var metres := ceili(run.pos.distance_to(u.pos))
				var cue: String = u.species.hunter+"   /   %d m" % metres
				var reach: bool = metres<=run.GUN_RANGE[run.weapon]
				draw_rect(Rect2(p-Vector2(92,28),Vector2(184,34)),Color("081121ec"))
				draw_rect(Rect2(p-Vector2(92,28),Vector2(4,34)),RED if u.wind>0. else (GOLD if reach else DIM))
				if goal.get("hunt")==u.tile:
					_brackets(Rect2(p-Vector2(77,28),Vector2(154,36)),RED)
				_text(cue.to_upper(),p-Vector2(0,7),16,RED if u.wind>0. else WHITE)
		elif u.wind > 0:
			_text("!",p+Vector2(0,-10),25,RED)
		var span := 164. if u.has("species") else 70.
		_gauge(Rect2(p.x-span*.5,p.y,span,5),float(u.hp)/u.max,RED,10 if u.has("species") else 5)
	for item in trip.hits:
		_text(str(item[1]),_project(item[0]+run.base,2.52-item[2]),23,WHITE)
	_location(run)
	if run.beacons>0 or run.beacon_time>0.:
		var at := Vector2(16,315) if tall else Vector2(16,241)
		var active: bool = run.beacon_time>0.
		_plate(Rect2(at,Vector2(158,49)),MINT,"" if active else "deploy")
		var key := "" if tall or trip.touch else "B   "
		var caption := "FIELD  %.1f s" % run.beacon_time if active else key+"BEACON ×%d" % run.beacons
		_text(caption,at+Vector2(79,30),17,MINT)
	if run.overdrive>0.:
		_text("SPRINT  %.1f s" % run.overdrive,Vector2(104,h-(226 if tall else 132)),17,GOLD)
	if run.pulses>0:
		var anchor := Vector2(226,216) if tall else Vector2(16,183)
		_plate(Rect2(anchor,Vector2(158,49)),CYAN,"pulse")
		for r in [5.,10.,15.]:
			draw_arc(anchor+Vector2(24,24),r,-2.45,2.45,18,CYAN,1.6,true)
		var key := "" if tall or trip.touch else "F   "
		_text(key+"PULSE  ×%d" % run.pulses,anchor+Vector2(98,30),18,CYAN)
	_heading(run,goal)
	var mobile: bool = trip.touch or tall
	_circle(Vector2(w-52,50),34 if mobile else 28,"pause","II","ESC",WHITE)
	_circle(Vector2(w-136 if mobile else w-127,50),34 if mobile else 28,"zoom","view" if mobile else "Z","VIEW",CYAN)
	_radar(Vector2(w-99,183),70.)
	_suit(run)
	_weapons(run)
	var row := Vector2(w-56 if mobile else w-53,h-158 if tall else h-64)
	var spacing := 86. if mobile else 76.
	var radius := 36. if mobile else 30.
	_circle(row,radius,"med","+","Q   ×%d" % run.meds,MINT if run.meds else DIM)
	_circle(row-Vector2(spacing,0),radius,"grenade","frag","G",GOLD,run.grenade_cd)
	_circle(row-Vector2(spacing*2,0),radius,"dash","dash","SHIFT",WHITE,run.dash_cd)
	if mobile:
		var pad := row-Vector2(25,117)
		_circle(pad,51,"fire","fire","",WHITE)
		if trip.fire_id>=0:
			draw_circle(pad,55,GOLD,false,3.,true)
		_text("FIRE",pad+Vector2(0,35),14,GOLD if trip.fire_id>=0 else WHITE)
		var base: Vector2 = trip.move_from/k if trip.move_id >= 0 else Vector2(99,h-310 if tall else h-215)
		draw_circle(base,60,Color(INK,.38))
		draw_circle(base,60,Color(WHITE,.48),false,2,true)
		for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(base+axis*49,base+axis*59,CYAN,2.5,true)
		draw_circle(base+trip.stick*44,21,Color(WHITE,.55))
	if not run.nearby.is_empty() and not run.nearby.done:
		var box := Rect2(w*.5-142,h-452 if tall else (h-185 if mobile else h-167),284,70 if mobile else 54)
		var prompt: String = "Scan "+run.nearby.kind.capitalize()
		if run.nearby.kind=="ruin":
			prompt = "Clear both guards" if run.nearby.guarded else "Salvage ruin"
		if run.nearby.has("resource") and run.remaining(run.nearby.resource.id)>0:
			prompt = ("Recover " if run.nearby.kind=="cache" else "Gather ")+run.nearby.resource.name
		if run.nearby.kind=="vent":
			prompt = "Tap vent + sprint"
		_button("scan",("" if mobile else "E   /   ")+prompt,box,true)
	var label := ""
	var ink := CYAN
	if threat!="":
		label = threat
		ink = RED
	elif run.message_time>0:
		label = run.message
	elif run.hp<=30.:
		label = "Critical health   /   "+("Use a medkit" if run.meds else "Return to jumper")
		ink = RED
	elif run.magazine[run.weapon]==0 and run.reserve[run.weapon]==0:
		label = "Empty   /   Switch weapon or resupply"
		ink = GOLD
	elif trip.nav.detour:
		label = "Jumper detour   /   Guidance resumes on arrival"
	elif trip.nav.tracking!="":
		var id: String = trip.nav.tracking
		var strip := Rect2(w*.5-170,274. if tall else 96.,340,38)
		_plate(strip,MINT)
		zones["stop_tracking"] = Rect2(strip.position+Vector2(245,0),Vector2(95,38))
		draw_rect(zones["stop_tracking"],Color(MINT,.11))
		draw_texture_rect(SectorArt.texture(id),Rect2(strip.position+Vector2(5,1),Vector2(36,36)),false)
		var status := "Pack  %d    /    Stock  %d" % [run.pack.get(id,0),run.remaining(id)]
		if goal.kind=="home":
			status = "Hold full" if run.samples>=run.room else "Pack full"
		_text(status,strip.position+Vector2(136,25),17,WHITE)
		_text("STOP   ×",strip.position+Vector2(292,25),16,MINT)
	elif not trip.nav.route.is_empty():
		var left: int = trip.nav.route.size()-1
		label = "Route complete   /   Return to jumper" if left==0 else "Route   /   %d stops left" % left
		if left>0 and goal.kind=="home":
			label = "Route paused   /   Make cargo space"
	elif run.assignment>=0 and not run.completed:
		label = "%s    /    %d of %d" % [run.ORDERS[run.assignment][1],run.progress(),run.ORDERS[run.assignment][2]]
	elif run.elapsed<6. and run.nearby.is_empty():
		label = "Drag left to move   ·   Drag right to look" if mobile else "WASD   Move     /     Right drag   Look     /     Space   Fire"
		if mobile and run.elapsed>3.:
			label = "Pinch on the right to zoom   ·   Hold Fire to shoot"
	if label!="":
		var y := 291. if tall else 121.
		var width := minf(w-26.,ThemeKit.CONSOLE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+32)
		draw_rect(Rect2(w*.5-width*.5,y-19,width,29),Color("04101dcd"))
		_text(label,Vector2(w*.5,y+1),17,ink)


func _brackets(rect: Rect2, ink: Color) -> void:
	var pulse := 2.+1.5*cos(trip.run.elapsed*4.) if trip.run else 2.
	for x in [-1.,1.]:
		for y in [-1.,1.]:
			var p := rect.get_center()+Vector2(x,y)*(rect.size*.5+Vector2.ONE*pulse)
			draw_polyline([p-Vector2(x*11,0),p,p-Vector2(0,y*7)],ink,2.,true)


func _plate(r: Rect2, edge: Color, id := "", solid := false) -> void:
	var hover: bool = not trip.touch and id!="" and r.has_point(trip.pointer/k)
	if id!="":
		zones[id] = r
	var a := r.position
	var b := r.end
	var shape := PackedVector2Array([a,Vector2(b.x-12,a.y),Vector2(b.x,a.y+12),b,Vector2(a.x+9,b.y),Vector2(a.x,b.y-9)])
	draw_colored_polygon(shape,Color("132f44f5") if hover else Color("051020fa" if solid else "061120df"))
	shape.append(a)
	draw_polyline(shape,Color(edge,1. if hover else .46),1.25,true)
	draw_rect(Rect2(a,Vector2(43,3)),edge)
	draw_line(b-Vector2(23,0),b,edge,2.)


func _gauge(r: Rect2, value: float, ink: Color, count: int) -> void:
	var step := r.size.x/count
	for i in count:
		var bar := Rect2(r.position+Vector2(i*step,0),Vector2(step-2,r.size.y))
		draw_rect(bar,Color("254055"))
		bar.size.x *= clampf(value*count-i,0.,1.)
		if bar.size.x>0.:
			draw_rect(bar,ink)


func _tint(kind: String) -> Color:
	return {"home":CYAN,"guard":RED,"outcrop":MINT,"cache":CYAN}.get(kind,GOLD)


func _diamond(p: Vector2, radius: float, ink: Color) -> void:
	draw_polyline(PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,p+Vector2.DOWN*radius,p+Vector2.LEFT*radius,p+Vector2.UP*radius]),ink,2.,true)


func _location(run) -> void:
	var zone: Dictionary = run.atlas.biome(run.pos-run.base)
	var used: int = run.bay.pack_size(run)
	var limit: int = run.bay.capacity()
	var accent := GOLD if used>=limit else CYAN
	var a := Vector2(16,15)
	_plate(Rect2(a,Vector2(256,102)),accent,"log")
	var planet := a+Vector2(31,32)
	draw_circle(planet,19,Color(zone.color).darkened(.6))
	draw_circle(planet,19,Color(zone.color).lightened(.37),false,1.6,true)
	for i in 3:
		draw_arc(planet+Vector2(0,-7+i*6),16.,.57,2.57,22,Color(WHITE,.45),1.,true)
	draw_line(planet+Vector2(-24,9),planet+Vector2(24,-9),accent,2.,true)
	_text(trip.body.name.to_upper(),a+Vector2(61,26),20,WHITE,false,true)
	_text(zone.label,a+Vector2(61,48),17,accent,false)
	_text("LOG  +",a+Vector2(219,26),14,DIM)
	draw_line(a+Vector2(12,58),a+Vector2(242,58),Color(CYAN,.23))
	_text("PACK  %d / %d" % [used,limit],a+Vector2(15,79),16,accent,false)
	_text("%d sites    %d m" % [run.mapped.size(),run.traveled],a+Vector2(141,79),16,WHITE,false)
	_gauge(Rect2(a+Vector2(15,87),Vector2(226,5)),float(used)/limit,accent,limit)
	var near: bool = run.bay.accessible(run)
	var tablet := tall and w>=696.
	var x := 287. if tablet else 16.
	var y := (26. if tablet else 216.) if tall else 126.
	var tag := "Open jumper" if near else "Jumper    %d m" % ceili(run.bay.distance(run))
	_plate(Rect2(x,y,202,49),CYAN,"jumper")
	_diamond(Vector2(x+24,y+24),10.,CYAN)
	_text(("" if tall or trip.touch else "J   ")+tag,Vector2(x+113,y+31),19,CYAN if near else WHITE)


func _heading(run, goal: Dictionary) -> void:
	var at := Vector2(16,126) if tall else Vector2(w*.5-170,15)
	var box := Rect2(at,Vector2(340,80))
	var forward := -float(trip.yard.yaw)
	var to: Vector2 = trip.nav.delta(run,goal)
	var off := wrapf(to.angle()+PI*.5-forward,-PI,PI) if to.length()>.1 else 0.
	var tint := _tint(goal.kind)
	_plate(box,CYAN,"orient")
	var origin := at+Vector2(170,0)
	var degrees := rad_to_deg(forward)
	var heading := posmod(roundi(degrees),360)
	for i in range(-7,8):
		var angle := floori(degrees/10.)*10+i*10
		var offset := (angle-degrees)*2.34
		if absf(offset)>151. or absf(offset)<49.:
			continue
		var p := origin+Vector2(offset,32)
		draw_line(p,p-Vector2(0,10 if angle%30==0 else 5),CYAN if angle%30==0 else DIM,1.5,true)
		if angle%30==0:
			var value := posmod(angle,360)
			_text(["N","E","S","W"][value/90] if value%90==0 else str(value),p-Vector2(0,14),13,WHITE)
	_text("%03d°" % heading,origin+Vector2(0,26),21,WHITE,true,true)
	draw_line(at+Vector2(11,39),at+Vector2(329,39),Color(CYAN,.38))
	_diamond(origin+Vector2(clampf(rad_to_deg(off)*2.34,-153,153),39),5.,tint)
	var dir := Vector2.UP.rotated(off)
	var arrow := at+Vector2(23,60)
	draw_colored_polygon([arrow+dir*10,arrow-dir*7+dir.orthogonal()*7,arrow-dir*3,arrow-dir*7-dir.orthogonal()*7],tint)
	_text(str(goal.name).to_upper(),at+Vector2(42,66),17,tint,false)
	_text("%d m" % ceili(to.length()),at+Vector2(298,66),18,WHITE)


func _suit(run) -> void:
	var a := Vector2(16,h-(213 if tall else 116))
	var width := 226.
	var low: bool = run.hp<=30.
	_plate(Rect2(a,Vector2(width,100)),RED if low else CYAN,"suit_log")
	var suit := "HEAVY" if run.bay.plans.get("rig",0)==1 else "SCOUT"
	_text(suit+"   /   SUIT",a+Vector2(13,22),15,DIM,false)
	var status := "%.1f m/s" % run.velocity.length()
	if run.hurt>0.:
		status = "Regen %.1fs" % run.hurt
	elif run.shield<run.bay.shield_cap():
		status = "+%d / s" % run.bay.recovery()
	_text(status,a+Vector2(173,22),16,GOLD if run.hurt>0. else CYAN)
	for i in 2:
		var at := a+Vector2(12,30+i*32)
		var value: float = run.hp if i else run.shield
		var cap: float = 100. if i else run.bay.shield_cap()
		var col := (RED if low else MINT) if i else (CYAN if value>0. else GOLD)
		var c := at+Vector2(10,13)
		if i:
			draw_line(c-Vector2(8,0),c+Vector2(8,0),col,5.)
			draw_line(c-Vector2(0,8),c+Vector2(0,8),col,5.)
		else:
			draw_polyline([c+Vector2(-8,-7),c+Vector2(8,-7),c+Vector2(7,3),c+Vector2(0,10),c+Vector2(-7,3),c+Vector2(-8,-7)],col,2.)
		_gauge(Rect2(at+Vector2(27,7),Vector2(115,13)),value/cap,col,10)
		_text(str(ceili(value)),at+Vector2(157,20),20,WHITE)
		_text("/"+str(int(cap)),at+Vector2(190,19),14,DIM)


func _weapons(run) -> void:
	var start := Vector2(w*.5-166,h-98)
	for i in 2:
		var a := start+Vector2(i*170,0)
		var active: bool = i==run.weapon
		var low: bool = run.magazine[i]<=run.CLIPS[i]*.25
		var col := (RED if low else GOLD) if active else DIM
		if run.charged==i:
			col = MINT
		_plate(Rect2(a,Vector2(162,82)),col,"load" if active else ("one" if i==0 else "two"))
		var caption := "CARBINE" if i==0 else "SCATTERGUN"
		draw_rect(Rect2(a+Vector2(3,4),Vector2(149,22)),Color(col,.15))
		var reach := "%dm" % run.GUN_RANGE[i]
		if run.charged==i:
			reach = "+50%"
		_text(reach,a+Vector2(130,21),15,col)
		if active and run.counter>0.:
			caption = "2× HIT    %.1f s" % run.counter
			col = MINT
		_text(caption,a+Vector2(11,21),15,col,false)
		if run.bay.stowed[i]:
			_text("IN JUMPER",a+Vector2(81,55),17,DIM)
			continue
		var loading: bool = active and run.loading>0.
		if loading:
			var cue := "RELOAD    %.1fs" % run.loading
			if run.snap_ready():
				cue = "TAP NOW" if trip.touch or tall else "R   /   NOW"
			_text(cue,a+Vector2(80,54),19,MINT if run.snap_ready() else GOLD)
		else:
			_text("%02d" % run.magazine[i],a+Vector2(34,55),28,WHITE,true,true)
			_text("/  %d" % run.reserve[i],a+Vector2(84,54),17,DIM)
			if low:
				_text("LOW" if run.magazine[i]>0 else "DRY",a+Vector2(131,53),16,RED)
			var gun := a+Vector2(110,38)
			if not low:
				draw_rect(Rect2(gun,Vector2(28,8)),col)
				draw_line(gun+Vector2(18,3),gun+Vector2(41,3),col,3. if i==0 else 6.)
				draw_line(gun+Vector2(6,4),gun+Vector2(2,17),col,5.)
				draw_line(gun+Vector2(18,4),gun+Vector2(20,15),col,5.)
		var fraction: float = 1.-run.loading/run.reload_duration() if loading else float(run.magazine[i])/run.CLIPS[i]
		var bar := Rect2(a+Vector2(11,66),Vector2(141,6))
		_gauge(bar,fraction,GOLD if loading else col,10 if i==0 else 8)
		if loading and not run.snap_attempted:
			var band := Rect2(bar.position+Vector2(141*run.SNAP_START,-3),Vector2(141*(run.SNAP_END-run.SNAP_START),12))
			draw_rect(band,Color(MINT,.46))
			draw_rect(band,MINT,false,1.5)
			var cursor := bar.position+Vector2(141*fraction,-4)
			draw_line(cursor,cursor+Vector2(0,14),WHITE,2.)


func _radar(p: Vector2, radius: float, expanded := false) -> void:
	var run = trip.run
	var yaw: float = 0. if expanded and trip.nav.north_up else trip.yard.yaw
	var span: float = trip.nav.SCALES[trip.nav.scale_index] if expanded else 36.
	var scale_m := radius/span
	var dial := preload("res://ui/helm_cluster.gd")
	dial.scope(self,p,radius,run.face.rotated(yaw).angle(),run.elapsed*1.21)
	var north := Vector2.UP.rotated(yaw)
	_text("N",p+north*(radius-12)+Vector2(0,5),15,WHITE)
	for region in run.signals():
		if expanded and trip.nav.filter_index and (region.done or not trip.nav.matches(run,region)):
			continue
		var offset: Vector2 = (region.pos-run.pos).rotated(yaw)*scale_m
		if offset.length()>radius-3:
			continue
		var ink := DIM if region.done else (RED if region.guarded else _tint(region.kind))
		if region.done:
			draw_circle(p+offset,2.5,ink,false,1.,true)
		else:
			_diamond(p+offset,5. if expanded else 3.2,ink)
	if run.beacon_time>0.:
		var offset: Vector2 = (run.beacon_at+run.base-run.pos).rotated(yaw)*scale_m
		if offset.length()<radius:
			draw_circle(p+offset,run.BEACON_RADIUS*scale_m,Color(MINT,.26))
			draw_circle(p+offset,run.BEACON_RADIUS*scale_m,MINT,false,1.6,true)
	if run.pulse_time>0.:
		var epicenter: Vector2 = p+(run.pulse_at+run.base-run.pos).rotated(yaw)*scale_m
		draw_circle(epicenter,run.pulse_progress()*run.PULSE_RANGE*scale_m,Color(CYAN,1.-run.pulse_progress()),false,2.,true)
	for u in run.units:
		var offset: Vector2 = (u.pos-run.pos).rotated(yaw)*scale_m
		if offset.length()<radius:
			var q := p+offset
			draw_colored_polygon([q+Vector2.UP*5,q+Vector2(5,4),q+Vector2(-5,4)],CYAN if u.get("stun",0.)>0. else RED)
	for animal in run.herd:
		var offset: Vector2 = (animal.pos-run.pos).rotated(yaw)*scale_m
		if offset.length()<radius:
			draw_circle(p+offset,2.,CYAN)
	var home: Vector2 = (run.base+run.bay.RAMP-run.pos).rotated(yaw)*scale_m
	_diamond(p+home.normalized()*clampf(home.length(),13.,radius-7),6.5,CYAN)
	var goal: Dictionary = trip.nav.objective(run)
	if expanded and not trip.nav.planning:
		zones["home_dot"] = Rect2(p+home.normalized()*clampf(home.length(),13.,radius-7)-Vector2.ONE*10,Vector2.ONE*20)
	var target: Vector2 = trip.nav.delta(run,goal).rotated(yaw)*scale_m
	if expanded:
		for metres in [int(span/4),int(span/2),int(span*3/4)]:
			var rad: float = scale_m*metres
			draw_circle(p,rad,Color(CYAN,.26),false,1.,true)
			_text(str(metres),p+Vector2(-rad*.707,rad*.707+4),13,DIM)
	var mark := p+target.limit_length(radius-6.)
	if not expanded or not trip.nav.planning:
		draw_dashed_line(p,mark,Color(_tint(goal.kind),.84),1.6,5.)
		draw_circle(mark,9.,_tint(goal.kind),false,1.6,true)
	if expanded:
		var stops: Array = trip.nav.route
		if trip.nav.planning:
			stops = trip.nav.draft + [trip.nav.home(run)] if not trip.nav.draft.is_empty() else []
		var prev := p
		for j in stops.size():
			var place: Vector2 = p+(trip.nav.delta(run,stops[j]).rotated(yaw)*scale_m).limit_length(radius-10.)
			draw_dashed_line(prev,place,Color(CYAN if stops[j].kind=="home" else MINT,.9),2.,4.)
			if stops[j].kind!="home":
				draw_circle(place,10.,INK)
				draw_circle(place,10.,MINT,false,1.5,true)
				_text(str(j+1),place+Vector2(0,5),15,MINT)
			prev = place
		for i in trip.nav.signals.size():
			var offset: Vector2 = trip.nav.delta(run,trip.nav.signals[i]).rotated(yaw)*scale_m
			if offset.length()<=radius:
				zones["dot_"+str(i)] = Rect2(p+offset-Vector2.ONE*13,Vector2.ONE*26)
	else:
		var area := Rect2(p-Vector2.ONE*(radius+6),Vector2(radius*2+12,radius*2+34))
		zones["survey"] = area
		var legend := Rect2(p+Vector2(-59,radius-5),Vector2(118,29))
		draw_rect(legend,INK)
		draw_rect(legend,Color(CYAN,.56),false,1.)
		_text("MAP    36 m" if trip.touch or tall else "M   /   MAP   +",legend.get_center()+Vector2(0,6),16,CYAN)


func _scanner_button(id: String, label: String, rect: Rect2, enabled: bool, active := false) -> void:
	if enabled:
		_button(id,label,rect,active)
	else:
		draw_rect(rect,Color(DIM,.22),false,1.)
		_text(label,rect.get_center()+Vector2(0,7),21,Color(DIM,.55))


func _scanner_tools(a: Vector2) -> void:
	var run = trip.run
	var nav = trip.nav
	scope_center = a+(Vector2(265,202) if tall else Vector2(210,233))
	scope_radius = 120. if tall else 128.
	_radar(scope_center,scope_radius,true)
	var stats := a+(Vector2(265,371) if tall else Vector2(210,86))
	var used: int = run.bay.pack_size(run)
	var cap: int = run.bay.capacity()
	var free := maxi(0,run.room-run.samples)
	_text("PACK  %d / %d" % [used,cap],stats-Vector2(114,0),17,RED if used>=cap else MINT)
	_text("HOLD  %d FREE" % free,stats,17,RED if free==0 else CYAN)
	_text("FULL" if nav.free_space(run)==0 else "%d SLOTS" % nav.free_space(run),stats+Vector2(116,0),17,GOLD)
	var note: String = nav.note
	if nav.placing:
		note = "Tap a point on the radar  /  2 m minimum"
	elif note.is_empty() and nav.planning:
		note = "Choose sites or use Survey or Harvest"
	elif note.is_empty() and not nav.pin.is_empty():
		note = "%s   /   %d m" % [nav.pin.name,ceili(nav.delta(run,nav.pin).length())]
	elif note.is_empty() and not nav.route.is_empty():
		note = "Route active   /   %d m to finish" % ceili(nav.distance(run,nav.route))
	if note.is_empty():
		note = "Survey complete" if run.survey_paid else "Map 3 types for a pulse and beacon"
	_text(note,a+(Vector2(265,346) if tall else Vector2(210,385)),17,MINT)
	var keys := ["range","north","waypoint","threat","skip_stop","load_route"]
	var labels := ["%d m" % nav.SCALES[nav.scale_index],"North up" if nav.north_up else "Heading",
		"Cancel" if nav.placing else "Drop pin","Hostile","Skip","Load"]
	var disabled := {"skip_stop":nav.route.size()<2,"load_route":nav.saved.is_empty(),"save_route":nav.draft.is_empty()}
	if nav.planning:
		keys = ["range","north","survey_run","haul","save_route","load_route"]
		labels = [labels[0],labels[1],"Survey","Harvest","Save","Load"]
	for j in keys.size():
		var pos := a+Vector2(18+(j%3)*129,401+floori(j/3.)*51)
		if tall:
			pos = a+Vector2(14+(j%2)*390,99+floori(j/2.)*73)
		var active: bool = (j==1 and nav.north_up) or (j==2 and nav.placing)
		_scanner_button(keys[j],labels[j],Rect2(pos,Vector2(112,57) if tall else Vector2(120,44)),not disabled.get(keys[j],false),active)
	if not tall:
		for i in 4:
			_text(["Resources","Sites","Hostiles","Wildlife"][i],a+Vector2(70+i*94,526),16,[MINT,GOLD,RED,CYAN][i])


func _survey() -> void:
	draw_rect(Rect2(0,0,w,h),Color("030b17ae"))
	var run = trip.run
	var nav = trip.nav
	var box := Rect2(Vector2.ZERO,Vector2(530,834) if tall else Vector2(846,548))
	box.position = (Vector2(w,h)-box.size)*.5
	_plate(box,CYAN,"",true)
	var a := box.position
	_text("FIELD SCANNER",a+Vector2(23,40),24,WHITE,false,true)
	if not nav.planning:
		var rect := Rect2(a+Vector2(box.size.x-265,8),Vector2(179,44))
		_button("filter",nav.FILTERS[nav.filter_index]+"   ›",rect,nav.filter_index!=0)
	else:
		_text(trip.body.name.to_upper(),a+Vector2(box.size.x-145,39),17,CYAN)
	var pos := a+Vector2(box.size.x-46,30)
	zones["resume"] = Rect2(pos-Vector2(32,27),Vector2(64,54))
	for i in [-1.,1.]:
		draw_line(pos+Vector2(-9,-9*i),pos+Vector2(9,9*i),WHITE,2.,true)
	draw_line(a+Vector2(22,59),a+Vector2(box.size.x-22,59),Color(CYAN,.44))
	_scanner_tools(a)
	var b := a+(Vector2(22,390) if tall else Vector2(418,79))
	var width := 486. if tall else 406.
	var pages := maxi(1,ceili(nav.signals.size()/float(nav.PAGE)))
	var first := Rect2(b+Vector2(0,-10),Vector2(137,45))
	if nav.planning:
		_scanner_button("undo","Undo",first,not nav.history.is_empty())
	else:
		_button("plan","Edit route" if nav.route.size()>1 else "Plan route",first)
	var count := mini(run.SURVEY_GOAL,run.field_types.size())
	var status := "%d / %d stops" % [nav.draft.size(),nav.MAX_STOPS] if nav.planning else "%d / 3 types" % count
	_text(status,b+Vector2((width-16)*.5,18),16,MINT)
	if pages>1:
		_button("previous","‹",Rect2(b+Vector2(width-154,-10),Vector2(49,45)))
		_button("more","%d / %d  ›" % [nav.page+1,pages],Rect2(b+Vector2(width-98,-10),Vector2(98,45)))
	for j in 6:
		var i: int = nav.page*nav.PAGE+j-1
		if j>0 and i>=nav.signals.size():
			break
		var item: Dictionary = nav.home(run) if j==0 else nav.signals[i]
		var row := b+Vector2(0,44+j*53)
		if j==0 and nav.planning:
			if nav.draft.size()>=2:
				_button("optimize","Shortest",Rect2(row+Vector2(width-139,0),Vector2(139,46)))
			var metres: float = nav.distance(run,nav.draft)
			var label := "Add stops below" if nav.draft.is_empty() else "%d m   /   ~%d s walking" % [ceili(metres),ceili(metres/run.bay.speed())]
			_text(label,row+Vector2(5,20),18,CYAN,false)
			_text("Includes return to jumper",row+Vector2(5,40),15,DIM,false)
			continue
		var ink := _tint(item.kind)
		var number: int = nav.stop_index(nav.draft if nav.planning else nav.route,item)+1
		_plate(Rect2(row,Vector2(width,47)),MINT if number else ink,"home" if j==0 else "pin_"+str(i))
		if number and j>0:
			draw_circle(row+Vector2(23,23),15.,MINT)
			_text(str(number),row+Vector2(23,30),19,INK)
		elif not item.has("material"):
			_diamond(row+Vector2(23,23),7.,ink)
		else:
			draw_texture_rect(SectorArt.texture(item.material),Rect2(row+Vector2(7,5),Vector2(36,36)),false)
		var empty: bool = item.has("material") and run.remaining(item.material)==0
		var title: String = item.name.trim_suffix("  /  empty").trim_suffix("  /  case")
		var px := 19
		while px>13 and ThemeKit.CONSOLE.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width-210:
			px -= 1
		_text(title,row+Vector2(49,21 if j else 30),px,DIM if empty else WHITE,false)
		if j:
			var kind: String = "ruin" if item.kind=="guard" else item.kind
			var tag: String = kind.to_upper()+(" + SPRINT" if kind=="vent" else "")
			var badge := "NEW" if not run.field_types.has(kind) and not run.survey_paid else ""
			if empty or item.kind=="guard":
				badge = "EMPTY" if empty else "GUARD"
			_text(tag,row+Vector2(49,39),14,DIM if empty else ink,false)
			if badge!="":
				var color := RED if badge=="GUARD" else (DIM if empty else MINT)
				var chip := Rect2(row+Vector2(width-207,24),Vector2(58,19))
				draw_rect(chip,Color(color,.15))
				_text(badge,chip.get_center()+Vector2(0,5),14,color)
		var dir: Vector2 = nav.delta(run,item)
		_text("%03d°" % posmod(roundi(rad_to_deg(dir.angle())+90),360),row+Vector2(width-112,30),17,DIM)
		_text("%d m" % ceili(dir.length()),row+Vector2(width-41,30),19,DIM if empty else ink)
	if nav.signals.is_empty():
		_text("No matching signals",b+Vector2(width*.5,201),19,DIM)
		_text("Change the filter or explore farther",b+Vector2(width*.5,231),16,CYAN)
	var footer := b+Vector2(0,370)
	var left := Rect2(footer,Vector2(width*.47,51))
	var right := Rect2(footer+Vector2(width*.5,0),Vector2(width*.5,51))
	if nav.planning:
		_button("cancel_plan","Cancel",left)
		if not nav.draft.is_empty():
			_button("start_route","Start route",right,true)
	else:
		var clear := "Auto guide" if nav.pin.is_empty() else "Clear pin"
		_button("clear_pin","Clear route" if not nav.route.is_empty() else clear,left)
		_button("resume_btn","Resume",right,true)


func _warning(u: Dictionary) -> void:
	var run = trip.run
	var ring := PackedVector2Array()
	for j in 25:
		var point := _project(u.target+Vector2.from_angle(j*TAU/24.)*u.species.area,.09)
		if point.x < -900:
			return
		ring.append(point)
	var opacity: float = .47+.48*(1.-float(u.wind)/u.species.wind)
	draw_polyline(ring,Color(RED,opacity),3.,true)
	if run.site=="cinder":
		for side in [-1.,1.]:
			var edge: Vector2 = u.face.orthogonal()*u.species.area*side
			var start := _project(u.pos+edge,.09)
			var end := _project(u.target+edge,.09)
			if start.x>-900. and end.x>-900.:
				draw_line(start,end,Color(RED,opacity),2.5,true)
	elif run.site=="mire" and u.travel>0:
		var t: float = 1.-u.travel/.49
		var orb := _project(u.pos.lerp(u.target,t),1.28*(1.-t)+1.85*sin(t*PI))
		draw_circle(orb,17,Color(MINT,.25))
		draw_circle(orb,8,MINT)


func _station_button(id: String, label: String, rect: Rect2, ink := CYAN, active := false, px := 19) -> void:
	_plate(rect,ink,id)
	if active:
		draw_rect(rect.grow(-3.),Color(ink,.16))
		draw_rect(Rect2(rect.position+Vector2(0,6),Vector2(4,rect.size.y-12)),ink)
	_text(label,rect.get_center()+Vector2(0,6),px,ink if active else WHITE)


func _service_strip(run) -> void:
	var bay = run.bay
	var width := minf(526.,w-612.) if not tall else 524.
	if tall and h<995.:
		return
	var start := Vector2((w-width)*.5,16.) if tall else Vector2(590.+(w-590.-width)*.5,22.)
	_plate(Rect2(start,Vector2(width,62)),CYAN)
	var values := [run.hp,run.shield,bay.pack_size(run),run.meds]
	var limits := [100.,bay.shield_cap(),bay.capacity(),bay.kit_cap()]
	for i in 4:
		var v: float = values[i]
		var ratio := v/float(limits[i])
		var tint: Color = [MINT,CYAN,GOLD,MINT][i]
		if i!=2 and ratio<=.25:
			tint = RED
		var at := start+Vector2(i*width/4.+10,0)
		_text(["HP","SHIELD","PACK","KITS"][i],at+Vector2(0,19),14,tint,false)
		_text("%d / %d" % [ceili(v),limits[i]],at+Vector2(0,40),17,WHITE,false)
		_gauge(Rect2(at+Vector2(0,47),Vector2(width/4.-18,5)),ratio,tint,8 if i<2 else int(limits[i]))


func _research_rows(run, origin: Vector2) -> void:
	var bay = run.bay
	var site: String = run.site
	var tiers := [bay.TECH[site],bay.PROJECTS[site],bay.MASTERY[site]]
	var keys := [site,site+"_2",site+"_3"]
	for i in 3:
		var at := origin+Vector2(0,i*102)
		var done: bool = bay.plans.has(keys[i])
		var locked: bool = i>0 and not bay.plans.has(keys[i-1])
		var parts: Array = bay.recipe(site,i==2) if i>0 else [[bay.items(site)[bay.selection],1]]
		var missing := 0
		for part in parts:
			missing += maxi(0,part[1]-bay.spendable(run,part[0].id))
		var ink := MINT if done else (DIM if locked else (CYAN if missing==0 else GOLD))
		var status := "INSTALLED" if done else ("LOCKED" if locked else ("RESEARCH" if missing==0 else "NEED %d" % missing))
		if i<2:
			draw_line(at+Vector2(19,28),at+Vector2(19,129),ink if done else Color("31485e"),3.)
		draw_circle(at+Vector2(19,26),17,Color("132d41"))
		draw_arc(at+Vector2(19,26),16,0,TAU,32,ink,2.,true)
		_text(str(i+1),at+Vector2(19,32),18,ink)
		_plate(Rect2(at+Vector2(44,0),Vector2(480,96)),ink,["study","advanced","master"][i])
		_text(tiers[i][0],at+Vector2(57,26),22,WHITE,false)
		_text(status,at+Vector2(457,26),17,ink)
		_text(tiers[i][1],at+Vector2(57,49),17,DIM,false)
		if done:
			_gauge(Rect2(at+Vector2(58,69),Vector2(450,7)),1.,MINT,20)
			continue
		for j in parts.size():
			var part: Array = parts[j]
			var qty: int = bay.spendable(run,part[0].id)
			var tone := MINT if qty>=part[1] else GOLD
			var p := at+Vector2(57+j*228,57)
			draw_rect(Rect2(p,Vector2(220,31)),Color(tone,.1))
			draw_texture_rect(SectorArt.texture(part[0].id),Rect2(p,Vector2(30,30)),false)
			_text(part[0].name,p+Vector2(33,21),16,WHITE,false)
			_text("%d/%d" % [qty,part[1]],p+Vector2(192,21),16,tone)


func _work_tile(action: String, rect: Rect2, caption: String, hint: String, ink: Color, ready: bool, icon := "") -> void:
	var tone := ink if ready else DIM
	_plate(rect,tone,action)
	var p := rect.position
	if ready:
		draw_rect(rect.grow(-3.),Color(ink,.074))
	if icon != "":
		draw_texture_rect(SectorArt.texture(icon),Rect2(p+Vector2(8,9),Vector2(39,39)),false)
	else:
		draw_circle(p+Vector2(20,20),5.,tone if ready else Color("4b6477"))
	var inset := 52 if icon!="" else 33
	_text(caption,p+Vector2(inset,24),18 if caption.length()>20 else 19,WHITE if ready else DIM,false)
	_text(hint,p+Vector2(inset,46),16,tone,false)


func _operations(run, origin: Vector2) -> void:
	var bay = run.bay
	var i := 0
	for action in bay.OPS:
		var offer: Dictionary = bay.quote(run,action)
		var p := origin+Vector2((i%2)*265,floori(i/2.)*64)
		var tone: Color = [CYAN,MINT,GOLD,CYAN,MINT][floori(i/2.)]
		_work_tile(action,Rect2(p,Vector2(259,59)),bay.OPS[action],offer.label,tone,offer.ready)
		i += 1


func _forge(run, origin: Vector2, item: Dictionary, stock: int) -> void:
	var bay = run.bay
	var n: int = bay.batch_size
	var ready := stock>=n
	_station_button("batch","Batch   ×%d"%n,Rect2(origin,Vector2(145,52)),GOLD,n>1)
	var detail := "Spend %d   →   %d left" % [n,stock-n] if ready else "Need %d more   /   %d required" % [n-stock,n]
	_text(detail,origin+Vector2(337,24),18,MINT if ready else GOLD)
	_gauge(Rect2(origin+Vector2(170,36),Vector2(335,7)),float(stock)/n,MINT if ready else GOLD,n)
	var price := "Cost %d" % n if ready else "Short %d" % (n-stock)
	_work_tile("rounds",Rect2(origin+Vector2(0,65),Vector2(258,61)),"%d carbine + %d scatter" % [60*n,16*n],price,CYAN,ready)
	_work_tile("meds",Rect2(origin+Vector2(265,65),Vector2(259,61)),"%d medkits" % (3*n),price,MINT,ready)
	_work_tile("beacon",Rect2(origin+Vector2(0,134),Vector2(524,61)),"%d shield beacon%s   /   4 m   ·   %d s" % [n,"s" if n>1 else "",run.beacon_duration()],price,CYAN,ready)
	var done: bool = bay.plans.has("barrel")
	_work_tile("barrel",Rect2(origin+Vector2(0,203),Vector2(524,61)),"Barrel kit   /   +26% damage","Installed" if done else "1 × "+item.name,MINT,stock>0 and not done,item.id)
	_text("Locker   %d kits   ·   %d + %d rounds   /   %d beacons" % [bay.kits,bay.ammo[0],bay.ammo[1],run.beacons],origin+Vector2(262,293),17,CYAN)


func _jumper() -> void:
	var run = trip.run
	var bay = run.bay
	var x := (w-524.)*.5 if tall else 38.
	var y := h-647. if tall else (h-626.)*.5
	var list: Array = bay.items(run.site)
	var item: Dictionary = list[bay.selection]
	var id: String = item.id
	var stock: int = bay.spendable(run,id)
	_service_strip(run)
	_plate(Rect2(x-14,y-8,552,638),CYAN,"",true)
	_text("JUMPER",Vector2(x,y+32),26,WHITE,false,true)
	_text("0%d   /   0%d" % [bay.page+1,bay.TABS.size()],Vector2(x+190,y+30),17,CYAN)
	_text(trip.body.name.to_upper()+"   /   "+("PRACTICE" if trip.practice else "CAMPAIGN"),Vector2(x+382,y+30),17,GOLD)
	for i in bay.TABS.size():
		var tab := Rect2(x+i*88,y+52,84,51)
		var key: String = bay.TABS[i]
		zones[key] = tab
		draw_rect(tab,Color("194562") if bay.page==i else Color("101f34"))
		if bay.page==i:
			draw_rect(Rect2(tab.position,Vector2(84,3)),CYAN)
		_text(["Storage","Gear","Armory","Forge","R&D","Ops"][i],tab.get_center()+Vector2(0,6),18,WHITE if bay.page==i else DIM)
	var mid := x+262.
	match bay.page:
		0:
			_text("MATERIAL",Vector2(x+8,y+139),16,DIM,false)
			var inks := [CYAN,MINT,GOLD,WHITE]
			for j in 4:
				_text(["PACK","LOCKER","HOLD","USABLE"][j],Vector2(x+274+j*70,y+139),15,inks[j])
			for i in list.size():
				var r := Rect2(x,y+150+43*i,524,40)
				var key: String = list[i].id
				zones["item_"+str(i)] = r
				draw_rect(r,Color("174357") if i==bay.selection else Color("122036"))
				draw_texture_rect(SectorArt.texture(key),Rect2(x+8,r.position.y+1,38,38),false)
				if i==bay.selection:
					draw_rect(Rect2(x,r.position.y,4,40),CYAN)
				_text(list[i].name,Vector2(x+53,r.position.y+26),19,WHITE,false)
				for j in 4:
					var count: int = bay.spendable(run,key) if j==3 else int([run.pack,bay.locker,bay.cargo][j].get(key,0))
					var slot := r.position+Vector2(274+j*70,20)
					if count:
						draw_rect(Rect2(slot-Vector2(31,14),Vector2(62,28)),Color(inks[j],.12))
					_text(str(count) if count else "–",slot+Vector2(0,6),19,inks[j] if count else DIM)
				if bay.protected_ids.has(key):
					_text("KEEP",r.position+Vector2(216,25),14,GOLD)
			_station_button("stack","Stack" if bay.stack else "Single",Rect2(x,y+420,94,52),GOLD,bay.stack)
			_station_button("store","Store",Rect2(x+102,y+420,94,52))
			_station_button("withdraw","Take",Rect2(x+204,y+420,86,52))
			_station_button("store_all","Store all",Rect2(x+298,y+420,106,52))
			var keep: bool = bay.protected_ids.has(id)
			_station_button("protect","Release" if keep else "Keep 1",Rect2(x+412,y+420,112,52),GOLD,keep)
			var used: int = bay.pack_size(run)
			_text("Pack  %d / %d" % [used,bay.capacity()],Vector2(x+4,y+501),17,CYAN,false)
			_gauge(Rect2(x+129,y+490,175,10),float(used)/bay.capacity(),GOLD if used==bay.capacity() else CYAN,bay.capacity())
			_text("%d free in hold" % (run.room-run.samples),Vector2(x+424,y+501),17,DIM)
		1:
			for i in 2:
				var active: bool = bay.plans.get("rig",0)==i
				var card := Rect2(x+268*i,y+125,256,155)
				var origin := card.position
				var ink := CYAN if active else DIM
				_plate(card,ink,"scout" if i==0 else "guard")
				if active:
					draw_rect(card,Color(CYAN,.08))
				_text("SCOUT" if i==0 else "HEAVY",origin+Vector2(17,34),19,WHITE,false,true)
				_text("EQUIPPED" if active else "EQUIP",origin+Vector2(195,32),15,ink)
				var cap: float = bay.shield_cap()-25*int(bay.plans.get("rig",0))+25*i
				_text("%.1f m/s" % bay.speed(i),origin+Vector2(17,71),19,WHITE,false)
				if not active:
					_text("%+.1f m/s"%(bay.speed(i)-bay.speed()),origin+Vector2(193,71),18,MINT if i==0 else GOLD)
					_text("%+d"%(cap-bay.shield_cap()),origin+Vector2(194,119),18,MINT if i==1 else GOLD)
				_gauge(Rect2(origin+Vector2(17,80),Vector2(222,7)),bay.speed(i)/5.6,ink,16)
				_text("%d max shield" % cap,origin+Vector2(17,119),19,WHITE,false)
				_gauge(Rect2(origin+Vector2(17,128),Vector2(222,7)),cap/105.,ink,16)
			for i in 2:
				var yy := y+319.+i*34
				var value: float = run.hp if i==0 else run.shield
				var cap: float = 100. if i==0 else bay.shield_cap()
				var ink := MINT if i==0 else CYAN
				_text("HEALTH" if i==0 else "SHIELD",Vector2(x+4,yy),17,ink,false)
				_gauge(Rect2(x+97,yy-12,286,11),value/cap,ink,20)
				_text("%d / %d" % [ceili(value),cap],Vector2(x+456,yy),18,WHITE)
			var take := mini(bay.kits,maxi(0,bay.kit_cap()-run.meds))
			_text("Medkits   %d / %d carried   ·   %d in locker" % [run.meds,bay.kit_cap(),bay.kits],Vector2(mid,y+390),18,MINT)
			_work_tile("treat",Rect2(x,y+406,258,62),"Treat   ·   Kits +%d" % take,"+%d HP   /   +%d shield" % [roundi(100.-run.hp),roundi(bay.shield_cap()-run.shield)],MINT,true)
			_work_tile("prep",Rect2(x+265,y+406,259,62),"Full service","Treat + load both" if true not in bay.stowed else "Treat + load carried gun",CYAN,true)
			_text("Shield recovery   /   %.1f s delay" % run.hurt if run.hurt>0. else "Shield recovery online   /   %d per second" % bay.recovery(),Vector2(mid,y+496),17,GOLD if run.hurt>0. else CYAN)
		2:
			var state := "Single weapon   ·   +0.4 m/s" if true in bay.stowed else "Two weapons"
			if run.loading>0.:
				state = "Reload   %.1f s" % run.loading
			_text(state,Vector2(x+5,y+137),17,CYAN,false)
			_text("ACTIVE   /   "+["CARBINE","SCATTER"][run.weapon],Vector2(x+421,y+137),17,GOLD)
			for i in 2:
				var yy := y+158.+i*116.
				var gun: String = ["Carbine","Scattergun"][i]
				var tag := "   /   In rack" if bay.stowed[i] else ("   /   Active" if run.weapon==i else "   /   Ready")
				if not bay.stowed[i] and run.magazine[i]==0:
					tag = "   /   Reload" if run.reserve[i]>0 else "   /   Empty"
				_station_button("carbine" if i==0 else "scatter",gun+tag,Rect2(x,yy,337,52),GOLD if run.magazine[i]==0 and not bay.stowed[i] else CYAN,run.weapon==i)
				_station_button("rack"+str(i),"Retrieve" if bay.stowed[i] else "Store",Rect2(x+349,yy,175,52))
				var data := [run.magazine[i],run.reserve[i],bay.ammo[i]]
				var limits := [run.CLIPS[i],bay.reserve_cap(i)]
				for j in 3:
					var xx := x+j*175.
					var caption: String = ["Clip","Reserve","Locker"][j]+"  "+str(data[j])
					if j<2:
						caption += "/"+str(limits[j])
						var fraction: float = float(data[j])/limits[j]
						_gauge(Rect2(xx+4,yy+89,160,6),fraction,GOLD if fraction<=.25 else CYAN,12)
					_text(caption,Vector2(xx+83,yy+81),16,DIM if bay.stowed[i] else WHITE)
			var gun_id: int = run.weapon
			var clip: int = run.CLIPS[gun_id]
			var issue := mini(clip,mini(bay.ammo[gun_id],clip-run.magazine[gun_id]+bay.reserve_cap(gun_id)-run.reserve[gun_id]))
			var reserve_load := mini(run.reserve[gun_id],maxi(0,clip-run.magazine[gun_id]-issue))
			var final_clip := mini(clip,run.magazine[gun_id]+issue+reserve_load)
			var extra := mini(clip,run.reserve[gun_id])
			_work_tile("unload",Rect2(x,y+383,144,61),"Store %d" % extra,"To locker",CYAN,extra>0)
			var label := "Take %d" % issue if issue>0 else ("Reload %d" % reserve_load if reserve_load>0 else "Top up")
			_work_tile("top_up",Rect2(x+150,y+383,155,61),label,"Clip → %d" % final_clip,CYAN,issue+reserve_load>0)
			_work_tile("convert",Rect2(x+311,y+383,213,61),"Convert %d → %d" % [run.CLIPS[1-gun_id],clip],"Locker only",GOLD,bay.ammo[1-gun_id]>=run.CLIPS[1-gun_id])
			_station_button("supply","Resupply carried weapons",Rect2(x,y+452,524,52),CYAN,true)
		3,4,5:
			_station_button("previous","‹",Rect2(x,y+121,65,63),CYAN,false,30)
			_station_button("next","›",Rect2(x+459,y+121,65,63),CYAN,false,30)
			draw_texture_rect(SectorArt.texture(id),Rect2(x+93,y+124,54,54),false)
			_text("%s   ×%d" % [item.name,stock],Vector2(x+291,y+149),22,MINT if stock else GOLD)
			var source := "pack" if bay.pack_size(run)>=bay.capacity() and run.pack.get(id,0)>0 else ("locker" if bay.locker.get(id,0)>0 else ("pack" if run.pack.get(id,0)>0 else "hold"))
			var detail := "Usable   /   "+source+" first" if stock else "No usable stock"
			if bay.protected_ids.has(id):
				detail += "    ·    1 reserved"
			if bay.page==5:
				detail = "Material cost uses this stock"
			_text(detail,Vector2(x+291,y+174),16,DIM)
			if bay.page==3:
				_forge(run,Vector2(x,y+204),item,stock)
			elif bay.page==4:
				_research_rows(run,Vector2(x,y+204))
			else:
				_operations(run,Vector2(x,y+194))
	var hint: String = "Practice only   /   No campaign changes" if trip.practice else "Return to orbit to save upgrades and cargo."
	if bay.page==5:
		hint = "Locker kits  %d    ·    Pulses  %d    ·    Beacons  %d" % [bay.kits,run.pulses,run.beacons]
	var feedback: String = bay.note if bay.note!="" else hint
	var font_px := 18
	while font_px>13 and ThemeKit.CONSOLE.get_string_size(feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x>515.:
		font_px -= 1
	_text(feedback,Vector2(mid,y+538),font_px,MINT if feedback.begins_with("Ready") else GOLD)
	_button("leave","Back outside",Rect2(x,y+559,252,55),true)
	_button("return","End practice" if trip.practice else "Return to orbit",Rect2(x+264,y+559,260,55))
