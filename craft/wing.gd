class_name Wing
extends RefCounted

## Standing orders for the armed boats. An order outlives the sortie: a boat
## that runs short comes home, rearms, and goes back out under the same order.
const ROLES := ["fighter", "picket", "maul", "mender"]
const REARM := 5.0
const LEASH := 950.0
const POST := 620.0
const FORMATIONS := ["Vee", "Vanguard", "Orbit", "Trail", "Broadside", "Bow arc", "Diamond"]
const PRIORITIES := ["Nearest", "Heavy first", "Finish off", "Keel guard", "Strip screens", "Intercept"]
const RETREATS := [25, 50, 0]
const HEAL_RATE := .09


static func fresh() -> Dictionary:
	return {"order": "escort", "target": "", "post": Vector2.ZERO,
		"formation": FORMATIONS[0], "priority": PRIORITIES[0], "retreat": RETREATS[0], "preset": {}}


static func is_combat(def_id: String) -> bool:
	return def_id in ROLES


static func boats(sim) -> Array:
	return sim.craft.filter(func(item): return is_combat(str(item.def_id)))


static func flying(sim) -> Array:
	return boats(sim).filter(func(item): return str(item.state) not in ["docked", "lost"])


static func can_attack(sim) -> bool:
	for item in sim.craft:
		if item.def_id in ["fighter","picket","maul"] and item.hp>0 and item.state!="lost":
			if ready(item) or item.state=="escort" or item.get("sortie",false):
				return true
	return false


# Keep eligibility identical for the live counts and execution. No retained
# roster indices, so a craft arriving mid-command cannot be ordered twice.
static func eligible(item: Dictionary, group: String) -> bool:
	if item.state=="lost" or item.hp<=0:
		return false
	match group:
		"strike": return item.def_id in ["fighter","maul"] and ready(item)
		"guard": return item.def_id in ["picket","mender"] and ready(item)
		"service": return is_combat(item.def_id) and item.state=="docked" and item.get("rearm",0.)>0. and not item.get("sortie",false)
		"low": return item.state not in ["docked","returning"] and item.battery<=item.max_battery*.25
	return false


static func dispatch(sim, group: String) -> int:
	if not sim.player.alive:
		return 0
	var count := 0
	for item in sim.craft:
		if not eligible(item,group):
			continue
		match group:
			"strike","guard":
				if sim.wing.order=="recall":
					sim.wing.order = "escort"
				launch(sim,item)
			"service":
				if not queue_launch(sim,item,false):
					continue
			"low":
				item.erase("mission")
				item.sortie = false
				item.state = "returning"
		count += 1
	if count:
		var action: String = {"strike":"Strike craft launched","guard":"Guard craft launched","service":"Launches queued","low":"Low-charge craft recalled"}[group]
		sim.say("%s  /  %d" % [action,count])
		sim.sfx("launch" if group in ["strike","guard"] else "order")
	return count


static func queue_launch(sim, item: Dictionary, sound := true) -> bool:
	if not sim.player.alive or not is_combat(item.def_id) or item.state!="docked" or item.get("rearm",0.)<=0. or item.hp<=0.:
		return false
	if sim.wing.order=="recall":
		sim.wing.order = "escort"
	item.sortie = true
	if sim.wing.retreat>0:
		item.rearm = maxf(item.rearm,_repair_delay(sim,item))
	item.service_time = maxf(item.rearm,item.get("service_time",0.))
	if sound:
		sim.sfx("order")
	return true


static func recallable(item: Dictionary, damaged: bool) -> bool:
	if is_combat(item.def_id)!=damaged or item.state=="lost":
		return false
	if damaged and item.hp>=item.max_hp:
		return false
	return item.state not in ["docked","returning"] or item.get("sortie",false) or item.has("mission")


static func recall_group(sim, damaged: bool) -> int:
	if not sim.player.alive:
		return 0
	var count := 0
	for item in sim.craft:
		if not recallable(item,damaged):
			continue
		item.erase("mission")
		item.sortie = false
		if item.state!="docked":
			item.state = "returning"
		count += 1
	if count:
		sim.sfx("order")
	sim.say("%s recalled: %d." % ["Damaged escorts" if damaged else "Civilian craft",count])
	return count


static func save_preset(wing: Dictionary) -> void:
	wing.preset = {"formation":wing.formation,"priority":wing.priority,"retreat":wing.retreat}


static func apply_preset(wing: Dictionary) -> bool:
	var p: Dictionary = wing.get("preset",{})
	if p.get("formation") not in FORMATIONS or p.get("priority") not in PRIORITIES or p.get("retreat") not in RETREATS:
		return false
	wing.formation = p.formation
	wing.priority = p.priority
	wing.retreat = int(p.retreat)
	return true


static func command(sim, order: String, target_id := "") -> String:
	if not bool(sim.player.get("alive", false)):
		return "dead"
	match order:
		"formation", "priority", "retreat":
			var choices: Array = {"formation":FORMATIONS, "priority":PRIORITIES, "retreat":RETREATS}[order]
			sim.wing[order] = choices[(choices.find(sim.wing[order])+1)%choices.size()]
		"scramble":
			if boats(sim).is_empty():
				return _say(sim, "No armed boats aboard. The yard under the keel can lay one.", "none")
			var sent := scramble(sim)
			if sent == 0:
				return _say(sim, "No escorts ready. Check the hangar for service times.", "out")
			_say(sim, "Wing away. %d %s off the rack." % [sent, "boat" if sent == 1 else "boats"])
		"attack":
			var foe = _foe_by_id(sim, target_id)
			if foe == null and str(sim.focus.get("kind", "")) == "actor":
				foe = _foe_by_id(sim, str(sim.focus.id))
			if foe == null:
				foe = sim.nearest_hostile(sim.player.pos, 1500.0)
			if foe == null:
				return _say(sim, "No target for the wing. Lock a contact first.", "none")
			if not can_attack(sim):
				return _say(sim, "No attack craft ready. Previous order retained.", "none")
			sim.wing.order = "attack"
			sim.wing.target = str(foe.id)
			scramble(sim)
			_say(sim, "Wing: attack %s." % foe.name)
		"escort":
			sim.wing.order = "escort"
			sim.wing.target = ""
			_say(sim, "Wing: form on the keel.")
		"hold":
			sim.wing.order = "hold"
			sim.wing.target = ""
			sim.wing.post = sim.player.pos
			_say(sim, "Wing: hold this ground.")
		"recall", "wing_home":
			sim.wing.order = "recall"
			sim.wing.target = ""
			var back := 0
			for item in sim.craft:
				if order == "wing_home" and not is_combat(item.def_id):
					continue
				if str(item.state) not in ["docked", "lost", "returning"]:
					item.state = "returning"
					back += 1
				item.sortie = false
				item.erase("mission")
			var group := "Escorts" if order == "wing_home" else "All craft"
			_say(sim, "%s recalled. %d turning home." % [group,back])
		_:
			return "missing"
	sim.sfx("order")
	return ""


static func scramble(sim) -> int:
	var sent := 0
	for item in boats(sim):
		if ready(item):
			if sim.wing.order == "recall":
				sim.wing.order = "escort"
			launch(sim, item)
			sent += 1
	if sent > 0:
		sim.sfx("launch")
	return sent


static func ready(item: Dictionary) -> bool:
	return str(item.state) == "docked" and item.hp > 0 and float(item.get("rearm", 0.0)) <= 0.0


static func launch(sim, item: Dictionary) -> void:
	CraftOrders._depart(sim, item, "")
	# Throats alternate sides so a scramble fans out instead of stacking.
	var side := 1.0 if flying(sim).size() % 2 == 0 else -1.0
	var beam: Vector2 = Vector2.from_angle(float(sim.player.rot)).orthogonal() * side
	item.pos += beam * 14.0
	item.vel = sim.player.vel + beam * 70.0 + Vector2.from_angle(float(sim.player.rot)) * 90.0
	item.state = "escort"
	item.sortie = true
	item.ammo = 2
	item.leg = "run"
	item.leg_t = 0.0


## The deck crew: mend, recharge, and send a boat straight back out.
static func rack(sim, item: Dictionary, dt: float) -> void:
	item.hp = minf(float(item.max_hp), float(item.hp) + float(item.max_hp) * HEAL_RATE * dt)
	if float(item.get("rearm", 0.0)) <= 0.0:
		return
	item.service_time = maxf(item.rearm,item.get("service_time",0.))
	item.rearm = maxf(0.0, float(item.rearm) - dt)
	# A pilot may raise the retreat threshold while a boat is already refitting.
	if item.get("sortie",false) and sim.wing.retreat > 0:
		item.rearm = maxf(item.rearm,_repair_delay(sim,item))
	if float(item.rearm) <= 0.0 and bool(item.get("sortie", false)) and str(sim.wing.order) != "recall" and bool(sim.player.alive):
		launch(sim, item)
		sim.sfx("launch")


static func dock(sim, item: Dictionary) -> void:
	var quick := float(Fit.stats(sim.defs, sim.player).get("rearm", 0.0))
	item.rearm = REARM * clampf(1.0 - quick, 0.25, 1.0)
	# Leave a margin above the withdrawal threshold, even with a Ready Rack.
	if sim.wing.retreat>0:
		item.rearm = maxf(item.rearm,_repair_delay(sim,item))
	item.service_time = item.rearm
	item.beam = ""


static func _repair_delay(sim, item: Dictionary) -> float:
	var fraction := float(item.hp)/maxf(1.,float(item.max_hp))
	return (sim.wing.retreat*.01+.2-fraction)/HEAL_RATE


static func step(sim, item: Dictionary, dt: float) -> void:
	item.beam = ""
	if item.state=="escort" and item.hp>0. and item.hp*100.<=item.max_hp*sim.wing.retreat:
		item.state = "returning"
		sim.say("%s withdrawing for hull repairs." % item.name)
	if str(item.state) == "returning":
		_home(sim, item, dt)
		return
	match str(item.def_id):
		"fighter":
			_fighter(sim, item, dt)
		"picket":
			_picket(sim, item, dt)
		"maul":
			_maul(sim, item, dt)
		"mender":
			_mender(sim, item, dt)


static func settle(sim) -> void:
	if str(sim.wing.order) != "attack":
		return
	if _foe_by_id(sim, str(sim.wing.target)) != null:
		return
	sim.wing.order = "escort"
	sim.wing.target = ""
	sim.say("Target is down. The wing forms on the keel.")


static func foe_for(sim, item: Dictionary):
	match str(sim.wing.order):
		"attack":
			var marked = _foe_by_id(sim, str(sim.wing.target))
			if marked != null:
				return marked
		"hold":
			return _near(sim, item, sim.wing.post, POST)
	return _near(sim, item, sim.player.pos, LEASH)


static func _near(sim, item: Dictionary, center: Vector2, reach: float):
	var best = null
	var best_rank := INF
	var close := INF
	for actor in sim.actors:
		if not hostile(sim, actor) or center.distance_squared_to(actor.pos)>reach*reach:
			continue
		# A nearby mite must not hide an eligible torpedo target.
		if item.def_id=="maul" and actor.max_hp<30.:
			continue
		var rank := 0.
		match sim.wing.priority:
			"Intercept":
				# Time to close on the keel. Receding contacts fall back to distance.
				var to_keel: Vector2 = sim.player.pos-actor.pos
				var closing := to_keel.normalized().dot(actor.vel-sim.player.vel)
				rank = to_keel.length()/closing if closing>0.01 else 100000000.+to_keel.length()
			"Keel guard": rank = sim.player.pos.distance_squared_to(actor.pos)
			"Strip screens": rank = -float(actor.get("screen",0.))
			"Heavy first": rank = -float(actor.max_hp)
			"Finish off": rank = float(actor.hp)+float(actor.get("screen",0.))
		var gap: float = item.pos.distance_squared_to(actor.pos)
		if rank<best_rank or (rank==best_rank and gap<close):
			best_rank = rank
			close = gap
			best = actor
	return best


static func hostile(sim, actor: Dictionary) -> bool:
	if not bool(actor.alive) or str(actor.team) in ["captain", "pilot"]:
		return false
	return str(actor.team) != "vellum_compact" or sim.pdo_alert or float(sim.heat.get("vellum_compact", 0.0)) >= 40.0


static func _foe_by_id(sim, id: String):
	if id == "":
		return null
	for actor in sim.actors:
		if str(actor.id) == id and bool(actor.alive) and str(actor.team) not in ["captain", "pilot"]:
			return actor
	return null


static func _fighter(sim, item: Dictionary, dt: float) -> void:
	var foe = foe_for(sim, item)
	if foe == null:
		_station(sim, item, dt)
		return
	var gun: Dictionary = item.gun
	var offset: Vector2 = foe.pos - item.pos
	var dist := offset.length()
	item.leg_t = maxf(0.0, float(item.get("leg_t", 0.0)) - dt)
	if str(item.get("leg", "run")) == "break":
		# Overfly, open the range on a wide arc, then come round again.
		_nose(item, float(item.get("leg_rot", item.rot)), float(item.speed) * 1.12, dt, 3.4)
		if float(item.leg_t) <= 0.0:
			item.leg = "run"
		return
	var lead: Vector2 = offset + (foe.vel - item.vel) * minf(dist / float(gun.speed), 0.7)
	_nose(item, lead.angle(), float(item.speed) + clampf(foe.vel.length() * 0.6, 0.0, 160.0), dt, 4.2)
	if dist < float(gun.range) and absf(wrapf(lead.angle() - float(item.rot), -PI, PI)) < 0.3:
		sim.try_fire(item, gun)
	if dist < 74.0 + float(Fit.stats(sim.defs, foe).hit_radius):
		var hand := 1.0 if int(sim.time * 3.0) % 2 == 0 else -1.0
		item.leg = "break"
		item.leg_t = 1.05
		item.leg_rot = offset.angle() + hand * 0.95


static func _picket(sim, item: Dictionary, dt: float) -> void:
	var ship: Dictionary = sim.player
	var threat := Vector2.INF
	var missile: Dictionary = sim.salvo.nearest_seeker(item.pos, 420.0, "captain")
	var foe = foe_for(sim, item)
	if not missile.is_empty():
		threat = missile.pos
	elif foe != null:
		threat = foe.pos
	if not threat.is_finite():
		_station(sim, item, dt)
	elif missile.is_empty() and str(sim.wing.order) == "attack" and foe != null:
		_hover(item, foe.pos + (item.pos - foe.pos).normalized().rotated(0.35) * 150.0, foe.vel, dt, (foe.pos - item.pos).angle())
	else:
		var slot := _index(sim, item)
		var spread := (float(slot) - 0.5) * 0.7 if slot > 0 else 0.0
		var anchor: Vector2 = sim.wing.post if str(sim.wing.order) == "hold" else ship.pos
		var line: Vector2 = (threat - anchor).normalized().rotated(spread)
		_hover(item, anchor + line * 96.0, ship.vel if anchor == ship.pos else Vector2.ZERO, dt, (threat - item.pos).angle())
	if float(item.fire_cd) > 0.0:
		return
	if not missile.is_empty() and item.pos.distance_to(missile.pos) < 270.0:
		sim.salvo.shoot_down(sim, missile, item.pos)
		_spend(item, 0.55)
		return
	if sim.salvo.thin(sim, item.pos, 300.0):
		_spend(item, 0.55)
		return
	if foe != null and item.pos.distance_to(foe.pos) < float(item.gun.range):
		var lead: Vector2 = foe.pos - item.pos + (foe.vel - item.vel) * minf(item.pos.distance_to(foe.pos) / float(item.gun.speed), 0.6)
		sim.try_fire(item, item.gun, lead.normalized())


static func _maul(sim, item: Dictionary, dt: float) -> void:
	var foe = foe_for(sim, item)
	if foe == null:
		_station(sim, item, dt)
		return
	var offset: Vector2 = foe.pos - item.pos
	var dist := offset.length()
	if dist > 250.0:
		_nose(item, offset.angle(), float(item.speed), dt, 2.2)
	else:
		_nose(item, offset.angle() + 1.9, float(item.speed), dt, 2.2)
	if float(item.fire_cd) <= 0.0 and dist < 540.0 and absf(wrapf(offset.angle() - float(item.rot), -PI, PI)) < 0.5:
		sim.salvo.launch_seeker(sim, item, str(foe.id), {"kind": "torpedo", "damage": 26.0, "speed": 330.0, "turn": 1.9, "ttl": 4.0})
		item.ammo = int(item.get("ammo", 2)) - 1
		_spend(item, 1.1)
		if int(item.ammo) <= 0:
			item.state = "returning"


static func _mender(sim, item: Dictionary, dt: float) -> void:
	_station(sim, item, dt)
	var ship: Dictionary = sim.player
	var can_mend: bool = ship.alive and ship.hp < ship.max_hp and ship.hurt_cd <= 0. and item.pos.distance_to(ship.pos) < 190.
	var patient := {}
	var lowest := 1.
	for other in sim.craft:
		if other.uid==item.uid or other.state in ["docked","lost"] or other.hp<=0:
			continue
		var fraction := float(other.hp)/maxf(1.,other.max_hp)
		if fraction<lowest and item.pos.distance_squared_to(other.pos)<260.*260.:
			patient = other
			lowest = fraction
	# Stabilize a critical escort first, unless the keel is in worse shape.
	if can_mend and (lowest > .35 or ship.hp/maxf(1.,ship.max_hp) <= lowest):
		ship.hp = minf(float(ship.max_hp),float(ship.hp) + 1.8 * dt)
		item.beam = "keel"
		return
	if not patient.is_empty():
		patient.hp = minf(patient.max_hp,patient.hp+3.*dt)
		item.beam = patient.uid


static func _spend(item: Dictionary, wait: float) -> void:
	item.fire_cd = wait
	item.flash = 1.0
	item.recoil = 1.0


static func _index(sim, item: Dictionary) -> int:
	var at := 0
	for other in sim.craft:
		if other.state!="escort" or not is_combat(other.def_id):
			continue
		if str(other.uid) == str(item.uid):
			return at
		at += 1
	return at


## Offsets are local to the keel. The hangar preview uses the same geometry.
static func offset_for(formation: String, index: int, count: int, keel: float, angle: float, support: bool) -> Vector2:
	var side := -1. if index%2==0 else 1.
	var row := floorf(index*.5)
	if formation=="Diamond":
		# Nose, flanks, then stern. Extra craft form a second perimeter.
		var bearing: float = [0.,-PI*.5,PI*.5,PI][index%4]
		return Vector2.from_angle(bearing)*(keel+90.+floorf(index/4.)*58.-(16. if support else 0.))
	if formation=="Bow arc":
		var theta := 0. if count<=1 else lerpf(-1.18,1.18,float(index)/(count-1))
		return Vector2.from_angle(theta)*(keel+(60. if support else 124.))
	if formation=="Trail":
		return Vector2(-keel-52.-index*42.,side*13.)
	if formation=="Broadside":
		return Vector2(-24. if support else 0.,side*(keel+50.+row*47.))
	if formation=="Orbit":
		var radius := keel+(48. if support else 94.)
		return Vector2.from_angle(angle+TAU*index/maxi(1,count))*radius
	if support:
		return Vector2(-8.,side*(keel+46.+row*16.))
	if formation=="Vanguard":
		return Vector2(keel+110.-row*28.,side*(38.+row*62.))
	return Vector2(6.-row*46.,side*(keel+58.+row*34.))


static func slot_of(sim, item: Dictionary) -> Vector2:
	var count := 0
	if sim.wing.formation in ["Orbit","Bow arc"]:
		for other in sim.craft:
			if other.state=="escort" and is_combat(other.def_id):
				count += 1
	return offset_for(sim.wing.formation,_index(sim,item),count,
		sim.defs.ships[sim.player.class_id].radius,sim.time*.48,item.def_id=="mender")


static func _station(sim, item: Dictionary, dt: float) -> void:
	if str(sim.wing.order) == "hold":
		var angle: float = sim.time * 0.8 + float(_index(sim, item)) * 1.7
		var at: Vector2 = sim.wing.post + Vector2.from_angle(angle) * 130.0
		_hover(item, at, Vector2.from_angle(angle).orthogonal() * 104.0, dt, angle + PI * 0.5)
		return
	var ship: Dictionary = sim.player
	var offset := slot_of(sim,item).rotated(ship.rot)
	var drift: Vector2 = ship.vel
	if sim.wing.formation=="Orbit":
		drift += offset.rotated(PI*.5)*.48
	_hover(item,ship.pos+offset,drift,dt,ship.rot)


static func _home(sim, item: Dictionary, dt: float) -> void:
	var ship: Dictionary = sim.player
	if not bool(ship.alive):
		_hover(item, ship.pos + Vector2(80, 0).rotated(sim.time * 0.4), ship.vel, dt, float(item.rot))
		return
	var gap: Vector2 = ship.pos - item.pos
	var pace := 70.0 if float(item.battery) <= 0.0 else float(item.speed) * 1.1
	item.vel = item.vel.move_toward(ship.vel + gap.limit_length(pace), 720.0 * dt)
	item.pos += item.vel * dt
	_swing(item, gap.angle(), 4.0, dt)
	if gap.length() < 48.0:
		CraftOrders._dock(sim, item)
		sim.sfx("dock")


## Nose-led flight: the boat goes where it points, so turns are arcs.
static func _nose(item: Dictionary, heading: float, speed: float, dt: float, turn: float) -> void:
	_swing(item, heading, turn, dt)
	item.vel = item.vel.move_toward(Vector2.from_angle(float(item.rot)) * speed, speed * 2.6 * dt)
	item.pos += item.vel * dt


## Station keeping: thrusters hold a moving point and the nose is free.
static func _hover(item: Dictionary, at: Vector2, drift: Vector2, dt: float, facing: float) -> void:
	var gap: Vector2 = at - item.pos
	var wanted: Vector2 = drift + (gap * 2.4).limit_length(float(item.speed))
	item.vel = item.vel.move_toward(wanted, float(item.speed) * 2.4 * dt + drift.length() * dt)
	item.pos += item.vel * dt
	_swing(item, gap.angle() if gap.length() > 120.0 else facing, 4.2, dt)


static func _swing(item: Dictionary, heading: float, turn: float, dt: float) -> void:
	var off := wrapf(heading - float(item.rot), -PI, PI)
	var move := clampf(off, -turn * dt, turn * dt)
	item.rot = float(item.rot) + move
	item.yaw = move / maxf(dt, 0.0001)


static func out(wing: Dictionary) -> Dictionary:
	return {"order": wing.order, "target": wing.target, "post": Serde.vec_out(wing.post),
		"formation": wing.formation, "priority": wing.priority, "retreat": wing.retreat, "preset": wing.get("preset",{}).duplicate()}


static func restore(raw) -> Dictionary:
	var wing := fresh()
	if typeof(raw) != TYPE_DICTIONARY or raw.is_empty():
		return wing
	if str(raw.get("order", "")) in ["escort", "attack", "hold", "recall"]:
		wing.order = str(raw.order)
	if raw.get("formation") in FORMATIONS:
		wing.formation = raw.formation
	if raw.get("priority") in PRIORITIES:
		wing.priority = raw.priority
	# JSON numbers arrive as floats. Numeric equality also accepts older integer saves.
	if typeof(raw.get("retreat")) in [TYPE_INT,TYPE_FLOAT]:
		for limit in RETREATS:
			if raw.retreat==limit:
				wing.retreat = limit
				break
	var p = raw.get("preset")
	if p is Dictionary and p.get("formation") in FORMATIONS and p.get("priority") in PRIORITIES and typeof(p.get("retreat")) in [TYPE_INT,TYPE_FLOAT]:
		for limit in RETREATS:
			if p.retreat==limit:
				wing.preset = {"formation":p.formation,"priority":p.priority,"retreat":limit}
				break
	wing.target = str(raw.get("target", ""))
	wing.post = Serde.vec_in(raw.get("post", []))
	return wing


static func _say(sim, line: String, code := "") -> String:
	sim.say(line)
	return code
