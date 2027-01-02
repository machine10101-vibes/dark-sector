extends RefCounted
## Surface coordinates are metres in the XZ plane. The renderer and navigation
## share the same container footprints. A sortie never owns campaign state.

const Fauna := preload("res://surface/fauna.gd")
const Atlas := preload("res://surface/atlas.gd")
const TILE := 32
const LAYERS := {"cache":"biosign","ridge":"crust","relay":"orbit","garden":"biosign","ruin":"ruins","vent":"atmosphere"}
const CLIPS := [30, 8]
const GUN_RANGE := [26., 10.]
const SNAP_START := .46
const SNAP_END := .72
const PULSE_RANGE := 12.
const PULSE_DURATION := .5
const STUN_TIME := 3.
const COUNTER_TIME := 3.
const BEACON_RADIUS := 4.
const BEACON_LIFE := 12.
const SURVEY_GOAL := 3
const REACH := 2100.
const SITES := {"cinder":"Kiln Nine", "mire":"Floodworks", "vellum":"Pale Relay"}

var site: String
var blocks: Array[Rect2] = []
var pos := Vector2(0, 5)
var face := Vector2.UP
var velocity := Vector2.ZERO
var hp := 100.
var shield := 60.
var hurt := 0.
var dash := 0.
var drift := Vector2.ZERO
var dash_cd := 0.
var grenade_cd := 0.
var meds := 2
var magazine := [30, 8]
var reserve := [120,32]
var bay := preload("res://surface/jumper.gd").new()
var weapon := 0
var cooldown := 0.
var loading := 0.
var snap_attempted := false
var counter := 0.
var pulses := 0
var field_types := {}
var survey_paid := false
# Field orders and their bonuses last for one landing, including a trip to the bay.
const ORDERS := [
	["Cartographer","Map 4 sites",4,"+1 shield beacon"],
	["Pathfinder","Travel 180 m",180,"+2 stun pulses"],
	["Vanguard","Defeat 3 hostiles",3,"+30 s sprint"]
]
var assignment := -1
var order_start := 0.
var completed := false
var defeats := 0
var courier_ready := true
var charged := -1
var drops := []
const SUPPLY_LIFE := 45.
const THROW_RANGE := 10.75
var beacons := 0
var beacon_at := Vector2.ZERO
var beacon_time := 0.
var overdrive := 0.
var pulse_at := Vector2.ZERO
var pulse_time := 0.
# One pending trophy per available unit of planetary stock. Never settled as cargo.
var caches := {}
var elapsed := 0.
var radius: float
var landing: Vector2
var origin := Vector2i.ZERO
var base := Vector2.ZERO
var atlas: Atlas
var regions := {}
var surveyed := {}
var mapped := {}
var cleared := {}
var samples := 0
var stocks := {}
var pack := {}
var room := 99
var traveled := 0.
var nearby := {}
var message := ""
var message_time := 0.
var last_tile := Vector2i(99999,99999)
var pad := true
var units := []
var herd := []
var outcrops := {}
var events := []
var result := ""
var settled := false
var serial := 0
var landing_level := 0.


static func in_range(sim, body: Dictionary) -> bool:
	return sim.player.pos.distance_to(body.pos) <= float(body.radius) + REACH


func _init(body: Dictionary, pin := Vector2.ZERO) -> void:
	site = body.id
	radius = float(body.radius_km)*1000.
	landing = Vector2(wrapf(pin.x,-180.,180.),clampf(pin.y,-90.,90.))
	if absf(landing.y) == 90.:
		landing.x = 0.
	atlas = Atlas.new(body,landing)
	Atlas.seed_stocks(body,stocks)
	pad = landing == Vector2.ZERO
	var ground := atlas.point(bay.PAD)
	landing_level = atlas.elevation(ground,Atlas.weights(atlas.field(ground)))
	blocks.append(Rect2(-3.62,8.55,7.24,5.68))
	# Keep a walkable corridor between the two extended cabinets.
	blocks.append(Rect2(-3.68,7.03,2.22,1.58))
	blocks.append(Rect2(1.46,7.03,2.22,1.58))
	_stream()
	if not pad:
		return
	for side in [-1, 1]:
		for pair in [[4.6, 5.], [7.9, -2.5], [4.8, -9.3]]:
			var center := Vector2(pair[0]*side, pair[1])
			if site == "mire":
				center.y += side*1.4
			if site == "vellum":
				center.x *= .81
			blocks.append(Rect2(center-Vector2(1.25, 1.7), Vector2(2.5, 3.4)))


func settle(sim) -> String:
	if settled or result != "orbit" or sim.planet(site) == null:
		return ""
	settled = true
	sim.reveal_layer(site, "surface")
	for layer in surveyed:
		sim.reveal_layer(site,layer)
	var status := bay.settle(self,sim)
	if status in ["full","empty"]:
		return status
	# Older single-resource field packs record only the total.
	if pack.is_empty() and bay.locker.is_empty() and samples > 0:
		for i in samples:
			status = sim.try_extract(site,1)
			if status != "ok":
				break
	return status


func use_hold(sim) -> void:
	bay.load_ship(sim)
	shield = bay.shield_cap()
	stocks = sim.deposits.duplicate()
	room = maxi(0,int(Fit.stats(sim.defs,sim.player).cargo_cap)-Fit.cargo_used(sim.player))


func remaining(id: String) -> int:
	return maxi(0,int(stocks.get(Atlas.stock_key(site,id),0))-int(pack.get(id,0))-int(bay.locker.get(id,0))-int(bay.used.get(id,0)))


func coordinates() -> Vector2:
	var n := atlas.point(pos-base)
	return Vector2(wrapf(rad_to_deg(atan2(n.x,n.z)),-180.,180.),rad_to_deg(atan2(n.y,Vector2(n.x,n.z).length())))


func vertex_height(d: Vector2, n: Vector3, blend: Color) -> float:
	var hills := atlas.elevation(n,blend)
	if pad:
		return hills*smoothstep(14.,32.,d.length())
	return lerpf(landing_level,hills,smoothstep(4.8,9.,d.distance_to(bay.PAD)))


func _corner(d: Vector2) -> float:
	var n := atlas.point(d)
	return vertex_height(d,n,Atlas.weights(atlas.field(n)))


# Match the diagonal of each rendered terrain quad even on sharp ridges.
func height(p: Vector2) -> float:
	var d := p-base
	var a := d.floor()
	var uv := d-a
	if uv == Vector2.ZERO:
		return _corner(a)
	var b := _corner(a+Vector2.RIGHT)
	var c := _corner(a+Vector2.DOWN)
	if uv.x+uv.y <= 1.:
		return _corner(a)*(1.-uv.x-uv.y)+b*uv.x+c*uv.y
	return _corner(a+Vector2.ONE)*(uv.x+uv.y-1.)+b*(1.-uv.y)+c*(1.-uv.x)


func signals() -> Array:
	return regions.values()+outcrops.values()+caches.values()


func _stream() -> void:
	# Work in small local coordinates. Rebase all active actors together.
	var shift := Vector2i((pos/TILE).round())
	if shift != Vector2i.ZERO:
		var offset := Vector2(shift*TILE)
		pos -= offset
		origin += shift
		base -= offset
		for rect in blocks.size():
			blocks[rect].position -= offset
		for u in units+herd:
			if u.has("target"):
				u.target -= offset
			u.pos -= offset
			u.home -= offset
		for entry in signals():
			entry.pos -= offset
	if last_tile == origin:
		return
	last_tile = origin
	for key in regions.keys():
		if (key-origin).length_squared() > 2:
			regions.erase(key)
			outcrops.erase(key)
	for animal in herd.duplicate():
		if not regions.has(animal.tile):
			herd.erase(animal)
	for u in units.duplicate():
		if not regions.has(u.tile):
			units.erase(u)
	for z in range(-1,2):
		for x in range(-1,2):
			var key := origin + Vector2i(x,z)
			if regions.has(key):
				continue
			var rng := RandomNumberGenerator.new()
			var globe := atlas.point(Vector2(key*TILE))*radius
			rng.seed = hash([site,Vector3i((globe/8.).round())])
			# Split garden seeds without moving existing ruins, animals or relays.
			var kind: String = ["cache","ridge","relay","garden","ruin"][rng.randi_range(0,4)]
			if kind=="garden" and rng.seed%2!=0:
				kind = "vent"
			var center := Vector2(x,z)*TILE+Vector2(rng.randf_range(-8.,8.),rng.randf_range(-8.,8.))
			if key == Vector2i.ZERO:
				center = base+Vector2(0,-5)
				kind = "ridge"
			elif key == Vector2i.UP:
				kind = "relay"
			var guarded := kind=="ruin"
			regions[key] = {"kind":kind,"pos":center,"seed":rng.seed,"done":mapped.has(key),"tile":key,"guarded":guarded}
			if kind in ["ridge","garden","vent"]:
				regions[key].resource = atlas.biome(center-base)
			Fauna.populate(self,regions[key])
			if guarded and cleared.has([key,0]) and cleared.has([key,1]):
				regions[key].guarded = false
			if kind!="ruin" and (key != Vector2i.ZERO or not pad):
				var extra := center+Vector2(-5.7,3.8)
				var token := [key,"outcrop"]
				outcrops[key] = {"kind":"outcrop","pos":extra,"tile":token,"guarded":false,
					"done":mapped.has(token),"resource":Atlas.EXTRAS[site][0]}
			if guarded:
				for i in 2:
					if cleared.has([key,i]):
						continue
					serial += 1
					var home := center + Vector2(-2+i*4,1)
					var health := 105 if i == 0 else 57
					units.append({"id":serial,"slot":i,"tile":key,"pos":home,"home":home,"hp":health,
						"max":health,"heavy":i == 0,"speed":1.68+i*.75,"wind":0.,"wait":.4,
						"flash":0.,"stride":0.,"face":Vector2.DOWN})


func scan() -> void:
	if nearby.is_empty():
		notify("Move within 3 m of a signal")
		return
	if nearby.done:
		notify("Already mapped")
		return
	if nearby.get("guarded",false):
		notify("Defeat both guards to salvage the ruin")
		return
	var item: Dictionary = nearby.get("resource",{})
	if not item.is_empty() and remaining(item.id) > 0 and samples >= room:
		notify("Cargo hold full   /   Return to the Spindle")
		return
	if not item.is_empty() and remaining(item.id)>0 and bay.pack_size(self)>=bay.capacity():
		notify("Pack full   /   Store samples at the jumper")
		return
	nearby.done = true
	mapped[nearby.tile] = true
	var layer: String = LAYERS.get(nearby.kind,"biosign" if site=="mire" else "crust")
	surveyed[layer] = true
	events.append(["scan",nearby.pos])
	if nearby.kind == "cache":
		caches.erase(nearby.tile)
	if nearby.kind=="ruin":
		var issued := 0
		for i in 2:
			if not bay.stowed[i]:
				var take := mini(CLIPS[i],bay.reserve_cap(i)-reserve[i])
				reserve[i] += take
				issued += take
		meds += 1
		notify("Ruin salvaged   /   +1 medkit   +%d rounds" % issued)
	elif nearby.kind == "relay":
		pulses += 1
		notify("Relay mapped   /   +1 stun pulse")
	elif item.is_empty():
		notify("%s mapped   /   %s" % [nearby.kind.capitalize(),layer.capitalize()])
	elif remaining(item.id) == 0:
		notify("%s depleted   /   Site mapped" % item.name)
	else:
		_pack(item)
	if nearby.kind=="vent":
		overdrive = 20.
		dash_cd = 0.
		notify(message+"   /   Sprint 20 s")
	field_types[nearby.kind] = true
	if field_types.size()==SURVEY_GOAL and not survey_paid:
		survey_paid = true
		pulses += 1
		beacons += 1
		notify("Survey complete   /   +1 pulse   +1 beacon")
	_check_order()


func beacon_duration() -> float:
	return BEACON_LIFE + (6. if bay.plans.has("anchor") else 0.)


func deploy() -> void:
	if beacons<=0 or beacon_time>0. or result!="" or hp<=0.:
		return
	beacons -= 1
	beacon_at = pos-base
	beacon_time = beacon_duration()
	events.append(["scan",pos])
	notify("Shield beacon   /   Stay within 4 m")


func _pack(item: Dictionary) -> void:
	if remaining(item.id) <= 0:
		notify(item.name+" depleted")
	elif bay.pack_size(self)>=bay.capacity():
		notify("Pack full   /   "+item.name+" left behind")
	elif samples >= room:
		notify("Cargo full   /   "+item.name+" left behind")
	else:
		pack[item.id] = int(pack.get(item.id,0))+1
		samples += 1
		notify("+1 %s   /   %d in pack" % [item.name,bay.pack_size(self)])


func notify(text: String) -> void:
	message = text
	message_time = 2.3


func _move(p: Vector2, d: Vector2) -> Vector2:
	for axis in 2:
		var dest := p
		dest[axis] += d[axis]
		var blocked := false
		for box in blocks:
			if box.grow(.38).has_point(dest):
				blocked = true
				break
		if not blocked:
			p = dest
	return p


func _distance(p: Vector2, dir: Vector2, length: float, margin := 0.) -> float:
	for box in blocks:
		var hit = _hit(box.grow(margin),p, p+dir*length)
		if hit != null:
			length = p.distance_to(hit)
	return length


func nearest(reach := 32.) -> Vector2:
	var best := reach+.001
	var aim := Vector2.ZERO
	for u in units:
		var line: Vector2 = u.pos-pos
		var dist := line.length()
		if dist < best and _distance(pos, line.normalized(), dist) >= dist-.01:
			best = dist
			aim = line.normalized()
	return aim


func order_stat(index: int) -> float:
	return [float(mapped.size()), traveled, float(defeats)][index]


func take_order(index: int) -> void:
	if assignment != -1 or index<0 or index>=ORDERS.size() or result!="":
		return
	assignment = index
	order_start = order_stat(index)
	notify("Order accepted   /   "+ORDERS[index][1])


func progress() -> int:
	return 0 if assignment<0 else clampi(floori(order_stat(assignment)-order_start),0,ORDERS[assignment][2])


func _check_order() -> void:
	if assignment<0 or completed or result!="" or progress()<ORDERS[assignment][2]:
		return
	completed = true
	match assignment:
		0: beacons += 1
		1: pulses += 2
		2: overdrive += 30.
	events.append(["scan",pos])
	notify("Order complete   /   "+ORDERS[assignment][3])


func send_pack() -> bool:
	if not courier_ready or pack.is_empty() or result!="" or hp<=0.:
		return false
	courier_ready = false
	bay.store_pack(self)
	notify("Courier delivered samples to the jumper locker")
	return true


func _collect_supplies(dt: float) -> void:
	var pickup := 3.6 if bay.plans.has("magnet") else 1.8
	for i in range(drops.size()-1,-1,-1):
		var drop: Dictionary = drops[i]
		drop.life -= dt
		if drop.life<=0.:
			drops.remove_at(i)
			continue
		var offset: Vector2 = drop.at+base-pos
		if offset.length()>pickup or _distance(pos,offset.normalized(),offset.length())<offset.length()-.01:
			continue
		var total := 0
		for slot in 2:
			if not bay.stowed[slot]:
				var take := clampi(bay.reserve_cap(slot)-reserve[slot],0,drop.ammo[slot])
				reserve[slot] += take
				drop.ammo[slot] -= take
				total += take
		if total>0:
			notify("Guard supplies   /   +%d rounds" % total)
			events.append(["scan",pos])
		if drop.ammo==[0,0]:
			drops.remove_at(i)


func swap(slot: int) -> void:
	if slot not in [0,1] or bay.stowed[slot]:
		notify("Weapon stored at the jumper")
		return
	if slot != weapon:
		weapon = slot
		loading = 0.
		cooldown = maxf(.18, cooldown)
		if magazine[slot]==0 and reserve[slot]>0:
			reload_clip()


func reload_duration() -> float:
	return (1.12 if weapon == 0 else 1.55)*(.7 if bay.plans.has("cinder") else 1.)


func snap_ready() -> bool:
	var progress := 1.-loading/reload_duration()
	return not snap_attempted and loading>0. and progress>=SNAP_START and progress<=SNAP_END


func _finish_reload() -> void:
	var take := mini(CLIPS[weapon]-magazine[weapon],reserve[weapon])
	magazine[weapon] += take
	reserve[weapon] -= take
	loading = 0.


func reload_clip() -> void:
	if loading>0.:
		if snap_ready():
			_finish_reload()
			charged = weapon
			notify("Quick reload   /   Next shot +50%")
		snap_attempted = true
		return
	if reserve[weapon]<=0:
		if message_time<=0:
			notify("Reserve empty   /   Resupply at the jumper")
	elif magazine[weapon] < CLIPS[weapon]:
		snap_attempted = false
		loading = reload_duration()


func evade(move: Vector2) -> void:
	if dash_cd <= 0:
		drift = move.normalized() if move.length() > .1 else face
		dash = .21
		dash_cd = 1.8 if bay.plans.has("vellum_2") else 2.7
		events.append(["boost",pos])


func medkit() -> void:
	if meds > 0 and hp < 100:
		var dose := 90. if bay.plans.has("mire") else 60.
		var extra := maxf(0.,dose-(100.-hp))
		hp = minf(100.,hp+dose)
		var gain := minf(bay.shield_cap()-shield,extra*.5)
		shield += gain
		if gain>0.:
			notify("Medkit   /   Surplus restored %.0f shield" % gain)
		hurt = 0.
		meds -= 1
		events.append(["heal",pos])


func _damage(u: Dictionary, amount: int) -> void:
	u.hp -= amount
	u.flash = .1
	events.append(["hit",u.pos,amount])
	if u.hp <= 0:
		units.erase(u)
		defeats += 1
		if not u.has("species") and u.slot in [0,1]:
			drops.append({"at":u.pos-base,"life":SUPPLY_LIFE,"ammo":[18,4]})
		cleared[[u.tile,u.slot]] = true
		if u.slot in [0,1] and cleared.has([u.tile,1-u.slot]) and regions.has(u.tile):
			regions[u.tile].guarded = false
			notify("Ruin secure   /   Scan for supplies")
		events.append(["kill",u.pos])
		if u.has("species"):
			surveyed["biosign"] = true
			_trophy(u)
		_check_order()


func _trophy(u: Dictionary) -> void:
	var item: Dictionary = Atlas.EXTRAS[site][1]
	if remaining(item.id)<=caches.size():
		notify(item.name+" depleted" if caches.is_empty() else "Remaining drops marked on scanner")
	elif samples>=room or bay.pack_size(self)>=bay.capacity():
		var key := [u.tile,"cache"]
		caches[key] = {"tile":key,"kind":"cache","guarded":false,"done":false,"pos":u.pos,"resource":item}
		notify(item.name+" marked   /   Recover via scanner")
	else:
		_pack(item)


func pulse_progress() -> float:
	return 1.-pulse_time/PULSE_DURATION


func pulse() -> void:
	if pulses<=0:
		notify("Scan a relay to charge a stun pulse")
		return
	var count := 0
	for u in units:
		var dist := pos.distance_to(u.pos)
		if u.get("stun",0.)>0. or dist>PULSE_RANGE or _distance(pos,pos.direction_to(u.pos),dist)<dist-.01:
			continue
		u.wind = 0.
		u.wait = .5
		u.stun = STUN_TIME
		if u.has("species"):
			u.travel = 0.
			u.leap = 0.
			u.connected = true
		count += 1
	if count==0:
		notify("No active targets within %d m" % PULSE_RANGE)
		return
	pulses -= 1
	pulse_at = pos-base
	pulse_time = PULSE_DURATION
	events.append(["scan",pos])
	notify("Pulse   /   %d stunned for %d s" % [count,STUN_TIME])


func grenade() -> void:
	if grenade_cd > 0:
		return
	var dir := nearest(THROW_RANGE)
	var locked := dir != Vector2.ZERO
	if not locked:
		dir = face
	var reach := _distance(pos,dir,THROW_RANGE if locked else 7.)
	for u in units:
		if locked and dir.dot(pos.direction_to(u.pos)) > .9999:
			reach = minf(reach,pos.distance_to(u.pos)+.015)
	# Keep the detonation on the near face when a throw clips cover.
	var center := pos+dir*maxf(0.,reach-.015)
	grenade_cd = bay.grenade_delay()
	events.append(["blast",center])
	for u in units.duplicate():
		var dist := center.distance_to(u.pos)
		if dist<3.75 and _distance(center,center.direction_to(u.pos),dist)>=dist-.001:
			_damage(u,110)


func _empty_clip() -> void:
	var other := 1-weapon
	if reserve[weapon]==0 and not bay.stowed[other] and magazine[other]+reserve[other]>0:
		swap(other)
		notify("Out of ammo   /   Switched to "+("carbine" if weapon==0 else "scattergun"))
	if magazine[weapon]==0 and loading<=0.:
		reload_clip()


func _shoot() -> void:
	if magazine[weapon] <= 0:
		_empty_clip()
		return
	magazine[weapon] -= 1
	cooldown = .105 if weapon == 0 else .56
	var end := _distance(pos,face,GUN_RANGE[weapon])
	var victims := []
	for u in units:
		var line: Vector2 = u.pos-pos
		var along := face.dot(line)
		var spread := .58 + (.18 if u.heavy else 0.) + (along*.22 if weapon == 1 else 0.)
		if along >= 0 and along <= end and absf(face.cross(line)) < spread:
			if weapon == 0:
				victims.clear()
				end = along
			victims.append(u)
	events.append(["gun" if weapon == 0 else "flak",pos,pos+face*end])
	var damage: int = (24 if weapon==0 else 78) if bay.plans.has("barrel") else (19 if weapon==0 else 62)
	if charged==weapon:
		charged = -1
		damage = roundi(damage*1.5)
	if counter>0. and not victims.is_empty():
		damage *= 2
		counter = 0.
		notify("Counter hit   /   2× damage")
	for u in victims:
		_damage(u,damage)
	if magazine[weapon] <= 0:
		_empty_clip()


# Follow the shortest visible corner path around cover. Re-evaluate as the
# pilot moves, including when they double back around a container.
func _pursue(p: Vector2) -> Vector2:
	var dir := p.direction_to(pos)
	var distance := p.distance_to(pos)
	var first: Rect2
	for box in blocks:
		var hit = _hit(box.grow(.38),p,pos)
		if hit != null and p.distance_to(hit) < distance:
			distance = p.distance_to(hit)
			first = box
	if not first.has_area():
		return dir
	var best := INF
	var b := first.grow(.49)
	for goal in [b.position,b.end,Vector2(b.position.x,b.end.y),Vector2(b.end.x,b.position.y)]:
		var route := p.distance_to(goal)
		if route < .09 or _hit(first.grow(.38),p,goal) != null:
			continue
		var cost := route + pos.distance_to(goal)
		if _hit(first.grow(.38),goal,pos) != null:
			cost += 3.
		if cost < best:
			best = cost
			dir = p.direction_to(goal)
	return dir


func hurt_player(damage: float) -> void:
	# Only an impact that would have connected can charge a counter.
	if dash>0.:
		counter = COUNTER_TIME
		notify("Perfect dodge   /   Next hit deals 2×")
		return
	hp = maxf(0,hp-maxf(0,damage-shield))
	shield = maxf(0,shield-damage)
	hurt = 2.8
	events.append(["hurt",pos])


func _enemy(u: Dictionary, dt: float) -> void:
	if u.get("stun",0.)>0.:
		u.stun = maxf(0.,u.stun-dt)
		u.flash = maxf(0.,u.flash-dt)
		return
	if u.has("species"):
		Fauna.hunt(self,u,dt)
		return
	u.flash = maxf(0,u.flash-dt)
	u.wait -= dt
	var dist := pos.distance_to(u.pos)
	if dist > 10. and u.hp == u.max:
		var goal: Vector2 = u.home+Vector2.from_angle(elapsed*.38+u.id)*1.95
		u.face = u.pos.direction_to(goal)
		u.pos = u.pos.move_toward(goal,.83*dt)
		u.stride += dt*3.
		return
	var reach := 2.3 if u.heavy else 1.55
	if u.wind > 0:
		u.wind -= dt
		if u.wind <= 0:
			if dist < reach and _distance(pos,pos.direction_to(u.pos),dist) >= dist-.01:
				hurt_player(36. if u.heavy else 14.)
			u.wait = 1.1
		return
	u.face = u.pos.direction_to(pos)
	if dist < reach-.35 and u.wait <= 0:
		u.wind = .85 if u.heavy else .45
		return
	var step := _pursue(u.pos)*float(u.speed) if dist > 1. else Vector2.ZERO
	for other in units:
		if other.id != u.id:
			var gap: Vector2 = u.pos-other.pos
			step += gap.normalized()*maxf(0.,1.05-gap.length())*4.
	var next := _move(u.pos,step*dt)
	u.stride += next.distance_to(u.pos)*4.
	u.pos = next


func tick(dt: float, move: Vector2, aim: Vector2, fire: bool) -> void:
	if result != "":
		return
	elapsed += dt
	overdrive = maxf(0.,overdrive-dt)
	if beacon_time>0.:
		var center := base+beacon_at
		var dist := center.distance_to(pos)
		if dist<=BEACON_RADIUS and _distance(center,center.direction_to(pos),dist)>=dist-.01:
			shield = minf(bay.shield_cap(),shield+minf(dt,beacon_time)*12.)
		beacon_time = maxf(0.,beacon_time-dt)
	counter = maxf(0.,counter-dt)
	pulse_time = maxf(0.,pulse_time-dt)
	cooldown -= dt
	dash_cd = maxf(0,dash_cd-dt)
	grenade_cd = maxf(0,grenade_cd-dt)
	dash = maxf(0,dash-dt)
	hurt = maxf(0,hurt-dt)
	if hurt <= 0:
		shield = minf(bay.shield_cap(),shield+dt*bay.recovery())
	if loading > 0:
		loading = maxf(0,loading-dt)
		if loading <= 0:
			_finish_reload()
	message_time -= dt
	velocity = drift*15. if dash > 0 else move.limit_length()*bay.speed()*(1.35 if overdrive>0. else 1.)
	var next := _move(pos,velocity*dt)
	traveled += next.distance_to(pos)
	pos = next
	_stream()
	nearby = {}
	var closest := 9.
	for entry in signals():
		var d := pos.distance_squared_to(entry.pos)
		if not entry.done and d<closest:
			nearby = entry
			closest = d
	if aim == Vector2.ZERO and fire:
		aim = nearest(GUN_RANGE[weapon])
	if aim != Vector2.ZERO:
		face = aim.normalized()
	elif move.length() > .1:
		face = move.normalized()
	if fire and cooldown <= 0 and loading <= 0:
		_shoot()
	for animal in herd:
		Fauna.graze(self,animal,dt)
	for unit in units:
		_enemy(unit,dt)
	if hp <= 0:
		result = "down"
		return
	if not drops.is_empty():
		_collect_supplies(dt)
	_check_order()


func _hit(rect: Rect2, from: Vector2, to: Vector2):
	var hull := AABB(Vector3(rect.position.x,rect.position.y,-1),Vector3(rect.size.x,rect.size.y,2))
	var point = hull.intersects_segment(Vector3(from.x,from.y,0),Vector3(to.x,to.y,0))
	return Vector2(point.x,point.y) if point != null else null
