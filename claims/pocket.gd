class_name PocketRules
extends RefCounted


# Matching indices keep food, pens and their original actions together.
const BEDS := ["crop","shade","kiln","rime"]
const PENS := ["animal","moth","newt","hare"]
const SOW := ["sow","sow_shade","sow_kiln","sow_rime"]
const REAP := ["harvest","harvest_shade","harvest_kiln","harvest_rime"]
const STOCK := ["stock","stock_moth","stock_newt","stock_hare"]
const FEED := ["feed","feed_moth","feed_newt","feed_hare"]
const STORE := ["store_seed","store_shade","store_kiln","store_rime"]
const TAKE := ["take_seed","take_shade","take_kiln","take_rime"]
const AUTO := ["auto_animal","auto_moth","auto_newt","auto_hare"]


static func blank() -> Dictionary:
	return {
		"pocket_id": "hollow_latch",
		"owned": false,
		"frozen": false,
		"core": false,
		"agent_id": "",
		"surveyed": false,
		"integrity": 0.0,
		"dome": false,
		"crop": {"id": "", "growth": 0.0, "ready": false},
		"animal": {"id": "", "alive": false, "hunger": 0.0, "warned": false},
		"shade": {"id": "", "growth": 0.0, "ready": false},
		"moth": {"id": "", "alive": false, "hunger": 0.0, "warned": false},
		"kiln": {"id": "", "growth": 0.0, "ready": false},
		"newt": {"id": "", "alive": false, "hunger": 0.0, "warned": false},
		"rime": {"id": "", "growth": 0.0, "ready": false},
		"hare": {"id": "", "alive": false, "hunger": 0.0, "warned": false},
		"defense": {"online": false, "cooldown": 0.0, "ward": false},
		"vault": 0,
		"pantry": {"shade":0,"kiln":0,"rime":0},
		"feeders": {"animal":false,"moth":false,"newt":false,"hare":false},
	}


static func normalize(raw: Dictionary) -> Dictionary:
	var claim := blank()
	for key in ["pocket_id", "owned", "frozen", "core", "agent_id", "surveyed", "integrity", "dome"]:
		if raw.has(key):
			claim[key] = raw[key]
	_overlay(claim.crop, raw.get("crop", {}))
	_overlay(claim.animal, raw.get("animal", {}))
	_overlay(claim.shade, raw.get("shade", {}))
	_overlay(claim.moth, raw.get("moth", {}))
	_overlay(claim.kiln, raw.get("kiln", {}))
	_overlay(claim.newt, raw.get("newt", {}))
	_overlay(claim.rime, raw.get("rime", {}))
	_overlay(claim.hare, raw.get("hare", {}))
	_overlay(claim.defense, raw.get("defense", {}))
	claim.owned = bool(claim.owned)
	claim.frozen = bool(claim.frozen)
	claim.core = bool(claim.core)
	claim.surveyed = bool(claim.surveyed)
	claim.dome = bool(claim.dome)
	claim.integrity = float(claim.integrity)
	claim.crop.growth = float(claim.crop.growth)
	claim.crop.ready = bool(claim.crop.ready)
	claim.crop.id = str(claim.crop.id)
	claim.animal.alive = bool(claim.animal.alive)
	claim.animal.hunger = float(claim.animal.hunger)
	claim.animal.id = str(claim.animal.id)
	claim.animal.warned = bool(claim.animal.get("warned", false))
	claim.shade.growth = float(claim.shade.growth)
	claim.shade.ready = bool(claim.shade.ready)
	claim.shade.id = str(claim.shade.id)
	claim.moth.alive = bool(claim.moth.alive)
	claim.moth.hunger = float(claim.moth.hunger)
	claim.moth.id = str(claim.moth.id)
	claim.moth.warned = bool(claim.moth.get("warned", false))
	claim.kiln.growth = float(claim.kiln.growth)
	claim.kiln.ready = bool(claim.kiln.ready)
	claim.kiln.id = str(claim.kiln.id)
	claim.newt.alive = bool(claim.newt.alive)
	claim.newt.hunger = float(claim.newt.hunger)
	claim.newt.id = str(claim.newt.id)
	claim.newt.warned = bool(claim.newt.get("warned", false))
	claim.rime.growth = float(claim.rime.growth)
	claim.rime.ready = bool(claim.rime.ready)
	claim.rime.id = str(claim.rime.id)
	claim.hare.alive = bool(claim.hare.alive)
	claim.hare.hunger = float(claim.hare.hunger)
	claim.hare.id = str(claim.hare.id)
	claim.hare.warned = bool(claim.hare.get("warned", false))
	claim.defense.online = bool(claim.defense.online)
	claim.defense.ward = bool(claim.defense.get("ward", false))
	claim.defense.cooldown = float(claim.defense.cooldown)
	claim.vault = maxi(0,int(raw.get("vault",0)))
	_overlay(claim.pantry,raw.get("pantry",{}))
	_overlay(claim.feeders,raw.get("feeders",{}))
	for key in claim.pantry:
		claim.pantry[key] = maxi(0,int(claim.pantry[key]))
	for key in PENS:
		claim.feeders[key] = bool(claim.feeders[key])
	claim.agent_id = str(claim.agent_id)
	claim.pocket_id = str(claim.pocket_id)
	return claim


static func status(sim) -> Dictionary:
	var claim: Dictionary = sim.claim
	var surveyed := bool(claim.get("surveyed", false))
	var owned := bool(claim.get("owned", false))
	var frozen := bool(claim.get("frozen", false))
	var core := bool(claim.get("core", false))
	var line := "Eligible homestead pocket. Print a Claim Core from cinder-ore, then plant it inside the pale ring."
	if surveyed and not owned:
		line = "A shuttle walked the Latch. The walk is a flag. The core is still a thing you print and plant."
	if core and not frozen:
		line = "The stake is live. The dome, the kale, the hen, and the turret are the homestead. The keel is still the ship."
	if frozen:
		line = "The core is cracked. The dome is dark and the hen is paused. The ship was not deleted. Print another core and plant it to wake the same stake."
	if not _rules(sim).is_empty() and not in_pocket(sim) and not owned:
		line += " You are not in the Latch."
	return {
		"name": "Hollow Latch",
		"eligible": true,
		"owned": owned,
		"frozen": frozen,
		"surveyed": surveyed,
		"core": core,
		"line": line,
	}


static func confirm_walk(sim) -> void:
	if bool(sim.claim.get("surveyed", false)):
		sim.say("Hollow Latch is already walked. The core is a separate planting.")
		return
	sim.claim.surveyed = true
	sim.quest_flags["hollow_latch_surveyed"] = true
	sim.say("Hollow Latch will hold a core. The garden is not planted. The keel is still the home.")
	sim.sfx("scan_done")


static func act(sim, action: String) -> String:
	if not sim.player.alive:
		return ""
	if action in STORE or action in TAKE:
		return _transfer(sim,STORE.find(action) if action in STORE else TAKE.find(action),action in STORE)
	if action in AUTO:
		var pen: String = PENS[AUTO.find(action)]
		if not _live(sim.claim) or not sim.claim[pen].alive:
			return ""
		sim.claim.feeders[pen] = not sim.claim.feeders[pen]
		return _said(sim,"%s feeder %s" % [_rules(sim)[pen].name,"on" if sim.claim.feeders[pen] else "off"])
	if action in ["sow_all","harvest_all","feed_due"]:
		return _batch(sim,action)
	if action=="patch_all":
		var count := patch_count(sim)
		if count<1:
			return ""
		for i in count:
			patch_core(sim)
		return _said(sim,"Used %d billets. Core at %d." % [count,sim.claim.integrity])
	if action=="restore_core":
		if not can_restore(sim):
			return ""
		print_core(sim)
		return plant(sim)
	match action:
		"print_core":
			return print_core(sim)
		"plant":
			return plant(sim)
		"dome":
			return raise_dome(sim)
		"sow":
			return sow(sim)
		"harvest":
			return harvest(sim)
		"stock":
			return stock_animal(sim)
		"feed":
			return feed_animal(sim)
		"sow_shade":
			return sow_shade(sim)
		"harvest_shade":
			return harvest_shade(sim)
		"stock_moth":
			return stock_moth(sim)
		"feed_moth":
			return feed_moth(sim)
		"sow_kiln":
			return sow_kiln(sim)
		"harvest_kiln":
			return harvest_kiln(sim)
		"stock_newt":
			return stock_newt(sim)
		"feed_newt":
			return feed_newt(sim)
		"sow_rime":
			return sow_rime(sim)
		"harvest_rime":
			return harvest_rime(sim)
		"stock_hare":
			return stock_hare(sim)
		"feed_hare":
			return feed_hare(sim)
		"ward":
			return stake_ward(sim)
		"turret":
			return stake_turret(sim)
		"patch":
			return patch_core(sim)
		_:
			return ""


static func free_slots(sim) -> int:
	var room := int(Fit.stats(sim.defs,sim.player).cargo_cap)-Fit.cargo_used(sim.player)
	return maxi(0,room-PlasmaHarvest.pending_output(sim))


static func can_restore(sim) -> bool:
	var core: Dictionary = _rules(sim).core
	return sim.claim.frozen and in_pocket(sim) and not sim.player.cargo.get(core.cargo_id,0) and _can_pay(sim,core.cost)


static func patch_count(sim) -> int:
	if not _live(sim.claim):
		return 0
	var rules := _rules(sim)
	var damage := float(rules.integrity_max)-float(sim.claim.integrity)
	if damage<=.5:
		return 0
	var n := ceili((damage-.5)/float(rules.patch.restore))
	for id in rules.patch.cost:
		n = mini(n,floori(float(sim.player.cargo.get(id,0))/rules.patch.cost[id]))
	return maxi(0,n)


static func stored(claim: Dictionary, i: int) -> int:
	# Keep kale in its original save field for existing campaigns.
	return int(claim.vault if i==0 else claim.pantry[BEDS[i]])


static func _deposit(claim: Dictionary, i: int, delta: int) -> void:
	if i==0:
		claim.vault += delta
	else:
		claim.pantry[BEDS[i]] += delta


static func _transfer(sim, i: int, store: bool) -> String:
	var crop: Dictionary = _rules(sim)[BEDS[i]]
	if store:
		if sim.player.cargo.get(crop.yield_id,0)<1:
			return _said(sim,"No %s aboard." % crop.name)
		_take(sim,crop.yield_id,1)
		_deposit(sim.claim,i,1)
	else:
		if stored(sim.claim,i)<1:
			return _said(sim,"No %s stored." % crop.name)
		if free_slots(sim)<1:
			return _said(sim,"No free cargo space. Food stays in the vault.")
		_deposit(sim.claim,i,-1)
		sim._add_cargo(crop.yield_id,1)
	sim.sfx("extract")
	return _said(sim,"%s   /   %d in vault" % [crop.name,stored(sim.claim,i)])


static func due(sim, i: int) -> bool:
	var pen: Dictionary = sim.claim[PENS[i]]
	return pen.alive and pen.hunger>=float(_rules(sim)[PENS[i]].hunger_seconds)*.75


static func availability(sim, remaining := -1) -> Dictionary:
	var rules := _rules(sim)
	var c: Dictionary = sim.claim
	var live := _live(c)
	var room := free_slots(sim) if remaining<0 else remaining
	var has_core: bool = sim.player.cargo.get(rules.core.cargo_id,0)>0
	var gates := {
		"print_core": not has_core and _can_pay(sim,rules.core.cost),
		"plant": in_pocket(sim) and has_core and not live,
		"restore_core": can_restore(sim),
		"dome": live and not c.dome and _can_pay(sim,rules.dome.cost),
		"ward": live and not c.defense.ward and _can_pay(sim,rules.ward.cost),
		"turret": live and not c.defense.online and _can_pay(sim,rules.defense.cost),
		"patch": patch_count(sim)>0,
		"patch_all": patch_count(sim)>1,
	}
	for i in 4:
		var bed: Dictionary = c[BEDS[i]]
		var pen: Dictionary = c[PENS[i]]
		var spec: Dictionary = rules[PENS[i]]
		var held: bool = sim.player.cargo.get(spec.feed_id,0)>0
		gates[SOW[i]] = live and c.dome and bed.id==""
		gates[REAP[i]] = live and bed.ready and room>0
		gates[STOCK[i]] = live and c.dome and not pen.alive and _can_pay(sim,spec.cost)
		gates[FEED[i]] = live and pen.alive and (held or bed.ready)
		gates[AUTO[i]] = live and pen.alive
		gates[STORE[i]] = held
		gates[TAKE[i]] = stored(c,i)>0 and room>0
	return gates


static func batch_size(sim, gates: Dictionary, action: String, remaining := -1) -> int:
	var count := 0
	for i in 4:
		match action:
			"sow_all": count += int(gates[SOW[i]])
			"harvest_all": count += int(gates[REAP[i]])
			"feed_due": count += int(gates[FEED[i]] and due(sim,i))
	if action=="harvest_all":
		return mini(count,free_slots(sim) if remaining<0 else remaining)
	return count


static func _batch(sim, action: String) -> String:
	var gates := availability(sim)
	var count := batch_size(sim,gates,action)
	var remaining := count
	for i in 4:
		if remaining<=0:
			break
		var op: String = SOW[i] if action=="sow_all" else REAP[i] if action=="harvest_all" else FEED[i]
		if gates[op] and (action!="feed_due" or due(sim,i)):
			act(sim,op)
			remaining -= 1
	var summary: String = {"sow_all":"Beds sown","harvest_all":"Crops collected","feed_due":"Animals fed"}[action]
	return _said(sim,"%s   /   %d" % [summary,count])


static func print_core(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var cargo_id := str(rules.core.cargo_id)
	if int(sim.player.cargo.get(cargo_id, 0)) >= 1:
		return _said(sim, "A Claim Core is already in the hold.")
	if not _pay(sim, rules.core.cost):
		return _said(sim, "A core wants %s." % _cost_line(sim, rules.core.cost))
	sim._add_cargo(cargo_id, 1)
	sim.sfx("install")
	return _said(sim, "Claim Core printed. Plant it inside Hollow Latch. The keel does not become the house.")


static func plant(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if bool(claim.core) and not bool(claim.frozen):
		return _said(sim, "The Latch already has a live core.")
	if not in_pocket(sim):
		return _said(sim, "Hollow Latch is the pocket. The core will not bite anywhere else.")
	var cargo_id := str(rules.core.cargo_id)
	if int(sim.player.cargo.get(cargo_id, 0)) < 1:
		return _said(sim, "No Claim Core in the hold.")
	_take(sim, cargo_id, 1)
	var waking := bool(claim.frozen) or bool(claim.owned)
	claim.core = true
	claim.owned = true
	claim.frozen = false
	claim.agent_id = str(sim.player.agent_id)
	claim.integrity = float(rules.integrity_max)
	sim.sfx("install")
	if waking:
		return _said(sim, "Core replanted. The same dome wakes. The ship was never the thing that froze.")
	return _said(sim, "Claim Core planted at Hollow Latch. This pocket is yours until the stake cracks.")


static func raise_dome(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim):
		return _said(sim, "The dome needs a live core.")
	if bool(claim.dome):
		return _said(sim, "The ash dome is already up.")
	if not in_pocket(sim):
		return _said(sim, "Raise the dome from inside the Latch.")
	if not _pay(sim, rules.dome.cost):
		return _said(sim, "The ash dome wants %s." % _cost_line(sim, rules.dome.cost))
	claim.dome = true
	sim.sfx("install")
	return _said(sim, "Ash dome sealed. Climate in the Latch is cinder-heat.")


static func sow(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "Ember kale needs the dome and a live core.")
	if str(claim.crop.id) != "":
		return _said(sim, "The dome already has a sowing.")
	if str(rules.crop.climate) != str(rules.climate):
		return _said(sim, "This pocket's climate will not take that seed.")
	claim.crop = {"id": str(rules.crop.id), "growth": 0.0, "ready": false}
	sim.sfx("scan_done")
	return _said(sim, "Ember kale sown. It wants the cinder-heat and a little time.")


static func harvest(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not bool(claim.crop.ready) or not _live(claim):
		return _said(sim, "The kale is not ready.")
	if free_slots(sim)<1:
		return _said(sim, "The hold is full. The kale stays in the dome.")
	var yield_id := str(rules.crop.yield_id)
	sim._add_cargo(yield_id, 1)
	claim.crop.growth = 0.0
	claim.crop.ready = false
	sim.sfx("extract")
	return _said(sim, "%s aboard. The same sowing starts another season." % rules.crop.yield_name)


static func sow_shade(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "Lamp lichen needs the dome and a live core.")
	if str(claim.shade.id) != "":
		return _said(sim, "The lee already has a sowing.")
	if str(rules.shade.climate) != "ash-shade":
		return _said(sim, "The lee is not ash-shade.")
	claim.shade = {"id": str(rules.shade.id), "growth": 0.0, "ready": false}
	sim.quest_flags["shade_sown"] = true
	sim.sfx("scan_done")
	return _said(sim, "Lamp lichen sown in the lee. Ash-shade is cooler than the cinder-heat.")


static func harvest_shade(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not bool(claim.shade.ready) or not _live(claim):
		return _said(sim, "The lichen is not ready.")
	if free_slots(sim)<1:
		return _said(sim, "The hold is full. The lichen stays in the lee.")
	sim._add_cargo(str(rules.shade.yield_id), 1)
	claim.shade.growth = 0.0
	claim.shade.ready = false
	sim.sfx("extract")
	return _said(sim, "%s aboard. The lee starts another season." % rules.shade.yield_name)


static func stock_moth(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "The moth needs the dome and a live core.")
	if bool(claim.moth.alive):
		return _said(sim, "A lamp moth is already in the lee.")
	if not _pay(sim, rules.moth.cost):
		return _said(sim, "Stocking a moth wants %s." % _cost_line(sim, rules.moth.cost))
	claim.moth = {"id": str(rules.moth.id), "alive": true, "hunger": 0.0, "warned": false}
	sim.sfx("install")
	return _said(sim, "Lamp moth in the lee. She eats lamp lichen. Hunger will kill her. A cracked core only pauses her.")


static func feed_moth(sim) -> String:
	return _meal(sim,1,false)


static func sow_kiln(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "Glasswheat needs the dome and a live core.")
	if str(claim.kiln.id) != "":
		return _said(sim, "The kiln already has a sowing.")
	if str(rules.kiln.climate) != "kiln-glass":
		return _said(sim, "The kiln is not glass-hot.")
	claim.kiln = {"id": str(rules.kiln.id), "growth": 0.0, "ready": false}
	sim.quest_flags["kiln_sown"] = true
	sim.sfx("scan_done")
	return _said(sim, "Glasswheat sown in the kiln. Cinder-heat would cook it. The kiln will not.")


static func harvest_kiln(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not bool(claim.kiln.ready) or not _live(claim):
		return _said(sim, "The glasswheat is not ready.")
	if free_slots(sim)<1:
		return _said(sim, "The hold is full. The wheat stays in the kiln.")
	sim._add_cargo(str(rules.kiln.yield_id), 1)
	claim.kiln.growth = 0.0
	claim.kiln.ready = false
	sim.sfx("extract")
	return _said(sim, "%s aboard. The kiln starts another firing." % rules.kiln.yield_name)


static func stock_newt(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "The newt needs the dome and a live core.")
	if bool(claim.newt.alive):
		return _said(sim, "A cinder newt is already in the kiln.")
	if not _pay(sim, rules.newt.cost):
		return _said(sim, "Stocking a newt wants %s." % _cost_line(sim, rules.newt.cost))
	claim.newt = {"id": str(rules.newt.id), "alive": true, "hunger": 0.0, "warned": false}
	sim.sfx("install")
	return _said(sim, "Cinder newt in the kiln. She eats glasswheat. Hunger will kill her. A cracked core only pauses her.")


static func feed_newt(sim) -> String:
	return _meal(sim,2,false)


static func sow_rime(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "Rime reed needs the dome and a live core.")
	if str(claim.rime.id) != "":
		return _said(sim, "The windward face already has a sowing.")
	if str(rules.rime.climate) != "rime-cold":
		return _said(sim, "The windward face is not rime-cold.")
	claim.rime = {"id": str(rules.rime.id), "growth": 0.0, "ready": false}
	sim.quest_flags["rime_sown"] = true
	sim.sfx("scan_done")
	return _said(sim, "Rime reed sown on the windward face. Cinder-heat would cook it. The cold will not.")


static func harvest_rime(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not bool(claim.rime.ready) or not _live(claim):
		return _said(sim, "The rime reed is not ready.")
	if free_slots(sim)<1:
		return _said(sim, "The hold is full. The reed stays on the face.")
	sim._add_cargo(str(rules.rime.yield_id), 1)
	claim.rime.growth = 0.0
	claim.rime.ready = false
	sim.sfx("extract")
	return _said(sim, "%s aboard. The windward face starts another stand." % rules.rime.yield_name)


static func stock_hare(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "The hare needs the dome and a live core.")
	if bool(claim.hare.alive):
		return _said(sim, "A rime hare is already on the windward face.")
	if not _pay(sim, rules.hare.cost):
		return _said(sim, "Stocking a hare wants %s." % _cost_line(sim, rules.hare.cost))
	claim.hare = {"id": str(rules.hare.id), "alive": true, "hunger": 0.0, "warned": false}
	sim.sfx("install")
	return _said(sim, "Rime hare on the windward face. She eats rime reed. Hunger will kill her. A cracked core only pauses her.")


static func feed_hare(sim) -> String:
	return _meal(sim,3,false)


static func stake_ward(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim):
		return _said(sim, "The ward wants a live core.")
	if bool(claim.defense.get("ward", false)):
		return _said(sim, "The lamp ward is already lit.")
	if not _pay(sim, rules.ward.cost):
		return _said(sim, "The ward wants %s." % _cost_line(sim, rules.ward.cost))
	claim.defense.ward = true
	sim.quest_flags["ward_lit"] = true
	sim.sfx("install")
	return _said(sim, "Lamp ward lit. A skiff on the stake cracks the core more slowly.")


static func stock_animal(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim) or not bool(claim.dome):
		return _said(sim, "The hen needs the dome and a live core.")
	if bool(claim.animal.alive):
		return _said(sim, "An ash hen is already in the pen.")
	if not _pay(sim, rules.animal.cost):
		return _said(sim, "Stocking a hen wants %s." % _cost_line(sim, rules.animal.cost))
	claim.animal = {"id": str(rules.animal.id), "alive": true, "hunger": 0.0}
	sim.sfx("install")
	return _said(sim, "Ash hen in the pen. She eats ember kale. Hunger will kill her. A cracked core only pauses her.")


static func feed_animal(sim) -> String:
	return _meal(sim,0,false)


static func stake_turret(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim):
		return _said(sim, "The turret stakes into a live core.")
	if bool(claim.defense.online):
		return _said(sim, "The stake turret is already up.")
	if not _pay(sim, rules.defense.cost):
		return _said(sim, "The turret wants %s." % _cost_line(sim, rules.defense.cost))
	claim.defense.online = true
	claim.defense.cooldown = 0.0
	sim.quest_flags["turret_up"] = true
	sim.sfx("install")
	return _said(sim, "Stake turret up. It shoots Red Keel inside the Latch. It does not save a core that a skiff sits on.")


static func patch_core(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not _live(claim):
		return _said(sim, "A cracked core is not patched. Plant it again.")
	if float(claim.integrity) >= float(rules.integrity_max) - 0.5:
		return _said(sim, "The core is already whole.")
	if not _pay(sim, rules.patch.cost):
		return _said(sim, "A patch wants %s." % _cost_line(sim, rules.patch.cost))
	claim.integrity = minf(float(rules.integrity_max), float(claim.integrity) + float(rules.patch.restore))
	sim.quest_flags["core_patched"] = true
	sim.sfx("install")
	return _said(sim, "Core patched. Integrity %.0f / %.0f." % [float(claim.integrity), float(rules.integrity_max)])


static func store_seed(sim) -> String:
	return _transfer(sim,0,true)


static func take_seed(sim) -> String:
	return _transfer(sim,0,false)


static func _meal(sim, i: int, automatic: bool) -> String:
	var c: Dictionary = sim.claim
	var pen: Dictionary = c[PENS[i]]
	var bed: Dictionary = c[BEDS[i]]
	var spec: Dictionary = _rules(sim)[PENS[i]]
	if not pen.alive or c.frozen:
		return "" if automatic else _said(sim,"Pen unavailable.")
	var source := "hold"
	if not automatic and sim.player.cargo.get(spec.feed_id,0)>0:
		_take(sim,spec.feed_id,1)
	elif bed.ready and _live(c):
		bed.ready = false
		bed.growth = 0.
		source = "bed"
	elif automatic and stored(c,i)>0:
		_deposit(c,i,-1)
		source = "vault"
	else:
		return "" if automatic else _said(sim,"Needs %s." % _rules(sim)[BEDS[i]].name)
	var was := float(pen.hunger)
	pen.hunger = 0.
	pen.warned = false
	if PENS[i]=="moth":
		sim.quest_flags.moth_fed = true
	sim.sfx("extract")
	return _said(sim,_fed_line(spec.name.to_lower(),was,spec.hunger_seconds)+" Source "+source+".")


static func tick(sim, dt: float) -> void:
	if not sim.defs.has("claim"):
		return
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	if not bool(claim.core) or bool(claim.frozen):
		return
	_grow(sim, rules, dt)
	_grow_shade(sim, rules, dt)
	_grow_kiln(sim, rules, dt)
	_grow_rime(sim, rules, dt)
	for i in 4:
		var pen: Dictionary = claim[PENS[i]]
		if not pen.alive:
			continue
		var spec: Dictionary = rules[PENS[i]]
		var feeding: bool = claim.feeders[PENS[i]] and pen.hunger+dt>=spec.hunger_seconds*.75
		if dt>0. and feeding and (claim[BEDS[i]].ready or stored(claim,i)>0):
			pen.hunger += dt
			_meal(sim,i,true)
		else:
			_tend(sim,pen,spec,spec.name.to_lower(),dt)
	_defend(sim, rules, dt)
	_crack(sim, rules, dt)


static func in_pocket(sim) -> bool:
	return sim.zone_at(sim.player.pos) == "pocket"


static func describe(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	var info := status(sim)
	var bits: Array = []
	bits.append(str(info.name))
	bits.append(str(rules.climate_line))
	bits.append("Inside the Latch: %s." % ("yes" if in_pocket(sim) else "no"))
	if bool(claim.core) and not bool(claim.frozen):
		bits.append("Core live. Integrity %.0f / %.0f. Agent %s." % [float(claim.integrity), float(rules.integrity_max), claim.agent_id])
	elif bool(claim.frozen):
		bits.append("Core cracked. Homestead frozen. Agent on the slate: %s." % claim.agent_id)
	else:
		bits.append("No core planted. Hold has %d Claim Core." % int(sim.player.cargo.get(str(rules.core.cargo_id), 0)))
	bits.append("Dome: %s." % ("up" if bool(claim.dome) else "down"))
	bits.append(_crop_line(sim, rules))
	bits.append(_animal_line(sim, rules))
	bits.append(_shade_line(sim, rules))
	bits.append(_moth_line(sim, rules))
	bits.append(_kiln_line(sim, rules))
	bits.append(_newt_line(sim, rules))
	bits.append(_rime_line(sim, rules))
	bits.append(_hare_line(sim, rules))
	var turret := "down"
	if bool(claim.defense.online):
		var wait := float(claim.defense.cooldown)
		turret = "ready" if wait <= 0.05 else "recharging %.0fs" % wait
	bits.append("Stake turret: %s." % turret)
	bits.append("Lamp ward: %s." % ("lit" if bool(claim.defense.get("ward", false)) else "dark"))
	bits.append("Seed vault: %d ember kale." % int(claim.get("vault", 0)))
	bits.append("")
	bits.append(str(info.line))
	bits.append("Print costs %s. Dome costs %s. Hen costs %s. Turret costs %s." % [
		_cost_line(sim, rules.core.cost),
		_cost_line(sim, rules.dome.cost),
		_cost_line(sim, rules.animal.cost),
		_cost_line(sim, rules.defense.cost),
	])
	return "\n".join(bits)


static func _grow(sim, rules: Dictionary, dt: float) -> void:
	var crop: Dictionary = sim.claim.crop
	if str(crop.id) == "" or bool(crop.ready) or not bool(sim.claim.dome):
		return
	if str(rules.crop.climate) != str(rules.climate):
		return
	crop.growth = float(crop.growth) + dt
	if float(crop.growth) >= float(rules.crop.grow_seconds):
		crop.growth = float(rules.crop.grow_seconds)
		crop.ready = true
		sim.say("Ember kale is ready under the ash dome.")
		sim.sfx("scan_done")


static func _defend(sim, rules: Dictionary, dt: float) -> void:
	var defense: Dictionary = sim.claim.defense
	if not bool(defense.online):
		return
	defense.cooldown = maxf(0.0, float(defense.cooldown) - dt)
	if float(defense.cooldown) > 0.0:
		return
	var gun: Dictionary = rules.defense
	var hostile = _nearest_raider(sim, sim.pocket_pos, float(gun.range))
	if hostile == null:
		return
	var aim: Vector2 = hostile.pos - sim.pocket_pos
	if aim.length() < 8.0:
		return
	var dir := aim.normalized()
	sim.projectiles.append({
		"pos": sim.pocket_pos + dir * 18.0,
		"vel": dir * float(gun.speed),
		"damage": float(gun.damage),
		"team": "captain",
		"ttl": float(gun.ttl),
		"agent_id": "agent:claim:%s" % sim.claim.pocket_id,
		"style": "stake",
	})
	defense.cooldown = float(gun.cooldown)
	sim.say("Stake turret fires on %s." % str(hostile.name))
	sim.sfx("gun")


static func _crack(sim, rules: Dictionary, dt: float) -> void:
	var claim: Dictionary = sim.claim
	var raider = _nearest_raider(sim, sim.pocket_pos, float(rules.crack_range))
	if raider == null:
		return
	var on_stake: bool = raider.pos.distance_to(sim.pocket_pos) <= 48.0
	if bool(claim.defense.online) and not on_stake:
		return
	var rate := float(rules.crack_dps)
	if bool(claim.defense.online):
		rate *= 0.45
	if bool(claim.defense.get("ward", false)):
		rate *= 0.62
	claim.integrity = float(claim.integrity) - rate * dt
	if float(claim.integrity) > 0.0:
		return
	claim.integrity = 0.0
	claim.core = false
	claim.frozen = true
	claim.owned = true
	sim.banner = "Hollow Latch: the core cracked. The homestead is frozen. The keel is still yours."
	sim.banner_t = 0.0
	sim.say("Claim Core cracked. Dome dark, hen paused, ship untouched. Plant another core to wake the same stake.")
	sim.sfx("destroyed")


static func _nearest_raider(sim, pos: Vector2, radius: float):
	var best = null
	var best_dist := radius
	for actor in sim.actors:
		if not bool(actor.alive):
			continue
		if str(actor.team) != "red_keel":
			continue
		var dist: float = pos.distance_to(actor.pos)
		if dist <= best_dist:
			best_dist = dist
			best = actor
	return best


static func _crop_line(sim, rules: Dictionary) -> String:
	var crop: Dictionary = sim.claim.crop
	if str(crop.id) == "":
		return "Ember kale: not sown."
	if bool(sim.claim.frozen):
		return "Ember kale: paused with the freeze."
	if bool(crop.ready):
		return "Ember kale: ready to take aboard."
	var left := float(rules.crop.grow_seconds) - float(crop.growth)
	return "Ember kale: %.0f / %.0fs. Ready in %.0fs." % [float(crop.growth), float(rules.crop.grow_seconds), left]


static func _animal_line(sim, rules: Dictionary) -> String:
	var animal: Dictionary = sim.claim.animal
	if str(animal.id) == "":
		return "Ash hen: no stock in the pen."
	if bool(sim.claim.frozen) and bool(animal.alive):
		return "Ash hen: paused. She is not eating and she is not dead."
	if not bool(animal.alive):
		return "Ash hen: dead of hunger. Stock another if the dome is live."
	var left := float(rules.animal.hunger_seconds) - float(animal.hunger)
	return "Ash hen: alive. Hunger %.0f / %.0fs. %.0fs until she starves. Feed her ember kale." % [float(animal.hunger), float(rules.animal.hunger_seconds), left]


static func _grow_shade(sim, rules: Dictionary, dt: float) -> void:
	var crop: Dictionary = sim.claim.shade
	if str(crop.id) == "" or bool(crop.ready) or not bool(sim.claim.dome):
		return
	if str(rules.shade.climate) != "ash-shade":
		return
	crop.growth = float(crop.growth) + dt
	if float(crop.growth) >= float(rules.shade.grow_seconds):
		crop.growth = float(rules.shade.grow_seconds)
		crop.ready = true
		sim.say("Lamp lichen is ready in the lee.")
		sim.sfx("scan_done")


static func _tend(sim, animal: Dictionary, spec: Dictionary, noun: String, dt: float) -> void:
	if not bool(animal.alive):
		return
	animal.hunger = float(animal.hunger) + dt
	var limit := float(spec.hunger_seconds)
	if not bool(animal.get("warned", false)) and float(animal.hunger) >= limit * 0.75:
		animal.warned = true
		sim.say("The %s is close to starving." % noun)
	if float(animal.hunger) < limit:
		return
	animal.alive = false
	animal.hunger = limit
	sim.say("The %s died hungry. The pen is empty. The core is still yours." % noun)
	sim.sfx("destroyed")


static func _shade_line(sim, rules: Dictionary) -> String:
	var crop: Dictionary = sim.claim.shade
	if str(crop.id) == "":
		return "Lamp lichen: not sown. The lee is ash-shade."
	if bool(sim.claim.frozen):
		return "Lamp lichen: paused with the freeze."
	if bool(crop.ready):
		return "Lamp lichen: ready to take aboard."
	var left := float(rules.shade.grow_seconds) - float(crop.growth)
	return "Lamp lichen: %.0f / %.0fs. Ready in %.0fs. Ash-shade." % [float(crop.growth), float(rules.shade.grow_seconds), left]


static func _moth_line(sim, rules: Dictionary) -> String:
	var moth: Dictionary = sim.claim.moth
	if str(moth.id) == "":
		return "Lamp moth: no stock in the lee."
	if bool(sim.claim.frozen) and bool(moth.alive):
		return "Lamp moth: paused. She is not eating and she is not dead."
	if not bool(moth.alive):
		return "Lamp moth: dead of hunger. Stock another if the dome is live."
	var left := float(rules.moth.hunger_seconds) - float(moth.hunger)
	return "Lamp moth: alive. Hunger %.0f / %.0fs. %.0fs until she starves. Feed her lamp lichen." % [float(moth.hunger), float(rules.moth.hunger_seconds), left]


static func _grow_kiln(sim, rules: Dictionary, dt: float) -> void:
	var crop: Dictionary = sim.claim.kiln
	if str(crop.id) == "" or bool(crop.ready) or not bool(sim.claim.dome):
		return
	if str(rules.kiln.climate) != "kiln-glass":
		return
	crop.growth = float(crop.growth) + dt
	if float(crop.growth) >= float(rules.kiln.grow_seconds):
		crop.growth = float(rules.kiln.grow_seconds)
		crop.ready = true
		sim.say("Glasswheat is ready in the kiln.")
		sim.sfx("scan_done")


static func _kiln_line(sim, rules: Dictionary) -> String:
	var crop: Dictionary = sim.claim.kiln
	if str(crop.id) == "":
		return "Glasswheat: not sown. The kiln is kiln-glass."
	if bool(sim.claim.frozen):
		return "Glasswheat: paused with the freeze."
	if bool(crop.ready):
		return "Glasswheat: ready to take aboard."
	var left := float(rules.kiln.grow_seconds) - float(crop.growth)
	return "Glasswheat: %.0f / %.0fs. Ready in %.0fs. Kiln-glass." % [float(crop.growth), float(rules.kiln.grow_seconds), left]


static func _newt_line(sim, rules: Dictionary) -> String:
	var newt: Dictionary = sim.claim.newt
	if str(newt.id) == "":
		return "Cinder newt: no stock in the kiln."
	if bool(sim.claim.frozen) and bool(newt.alive):
		return "Cinder newt: paused. She is not eating and she is not dead."
	if not bool(newt.alive):
		return "Cinder newt: dead of hunger. Stock another if the dome is live."
	var left := float(rules.newt.hunger_seconds) - float(newt.hunger)
	return "Cinder newt: alive. Hunger %.0f / %.0fs. %.0fs until she starves. Feed her glasswheat." % [float(newt.hunger), float(rules.newt.hunger_seconds), left]


static func _grow_rime(sim, rules: Dictionary, dt: float) -> void:
	var crop: Dictionary = sim.claim.rime
	if str(crop.id) == "" or bool(crop.ready) or not bool(sim.claim.dome):
		return
	if str(rules.rime.climate) != "rime-cold":
		return
	crop.growth = float(crop.growth) + dt
	if float(crop.growth) >= float(rules.rime.grow_seconds):
		crop.growth = float(rules.rime.grow_seconds)
		crop.ready = true
		sim.say("Rime reed is ready on the windward face.")
		sim.sfx("scan_done")


static func _rime_line(sim, rules: Dictionary) -> String:
	var crop: Dictionary = sim.claim.rime
	if str(crop.id) == "":
		return "Rime reed: not sown. The windward face is rime-cold."
	if bool(sim.claim.frozen):
		return "Rime reed: paused with the freeze."
	if bool(crop.ready):
		return "Rime reed: ready to take aboard."
	var left := float(rules.rime.grow_seconds) - float(crop.growth)
	return "Rime reed: %.0f / %.0fs. Ready in %.0fs. Rime-cold." % [float(crop.growth), float(rules.rime.grow_seconds), left]


static func _hare_line(sim, rules: Dictionary) -> String:
	var hare: Dictionary = sim.claim.hare
	if str(hare.id) == "":
		return "Rime hare: no stock on the windward face."
	if bool(sim.claim.frozen) and bool(hare.alive):
		return "Rime hare: paused. She is not eating and she is not dead."
	if not bool(hare.alive):
		return "Rime hare: dead of hunger. Stock another if the dome is live."
	var left := float(rules.hare.hunger_seconds) - float(hare.hunger)
	return "Rime hare: alive. Hunger %.0f / %.0fs. %.0fs until she starves. Feed her rime reed." % [float(hare.hunger), float(rules.hare.hunger_seconds), left]


static func board(sim) -> String:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	var rows: Array = [
		_bed_row("Cinder-heat", "Ember kale", claim.crop, rules.crop, claim),
		_bed_row("Ash-shade", "Lamp lichen", claim.shade, rules.shade, claim),
		_bed_row("Kiln-glass", "Glasswheat", claim.kiln, rules.kiln, claim),
		_bed_row("Rime-cold", "Rime reed", claim.rime, rules.rime, claim),
		_pen_row("Ash hen", claim.animal, rules.animal, claim),
		_pen_row("Lamp moth", claim.moth, rules.moth, claim),
		_pen_row("Cinder newt", claim.newt, rules.newt, claim),
		_pen_row("Rime hare", claim.hare, rules.hare, claim),
	]
	return "\n".join(rows)


static func _bed_row(climate: String, crop_name: String, crop: Dictionary, spec: Dictionary, claim: Dictionary) -> String:
	if str(crop.get("id", "")) == "":
		return "%s  ·  %s not sown" % [climate, crop_name]
	if bool(claim.get("frozen", false)):
		return "%s  ·  %s paused" % [climate, crop_name]
	if bool(crop.get("ready", false)):
		return "%s  ·  %s ready" % [climate, crop_name]
	var left := float(spec.grow_seconds) - float(crop.get("growth", 0.0))
	return "%s  ·  %s ready in %.0fs" % [climate, crop_name, left]


static func _pen_row(noun: String, animal: Dictionary, spec: Dictionary, claim: Dictionary) -> String:
	if str(animal.get("id", "")) == "":
		return "%s  ·  pen empty" % noun
	if not bool(animal.get("alive", false)):
		return "%s  ·  dead of hunger" % noun
	if bool(claim.get("frozen", false)):
		return "%s  ·  paused" % noun
	var left := float(spec.hunger_seconds) - float(animal.get("hunger", 0.0))
	return "%s  ·  starves in %.0fs" % [noun, left]


static func _fed_line(noun: String, hunger: float, span: float) -> String:
	var note := ""
	if hunger < 8.0:
		note = " She was not hungry yet."
	return "The %s ate. Hunger is back to nothing. She has %.0fs.%s" % [noun, span, note]


static func _live(claim: Dictionary) -> bool:
	return bool(claim.core) and not bool(claim.frozen)


static func _rules(sim) -> Dictionary:
	return sim.defs.claim


static func _can_pay(sim, cost: Dictionary) -> bool:
	for id in cost.keys():
		if int(sim.player.cargo.get(str(id), 0)) < int(cost[id]):
			return false
	return true


static func _pay(sim, cost: Dictionary) -> bool:
	if not _can_pay(sim, cost):
		return false
	for id in cost.keys():
		_take(sim, str(id), int(cost[id]))
	return true


static func _take(sim, id: String, count: int) -> void:
	var left := int(sim.player.cargo.get(id, 0)) - count
	if left <= 0:
		sim.player.cargo.erase(id)
	else:
		sim.player.cargo[id] = left


static func _cost_line(sim, cost: Dictionary) -> String:
	var bits: Array = []
	for id in cost.keys():
		bits.append("%d %s" % [int(cost[id]), sim.resource_name(str(id))])
	return ", ".join(bits)


static func _said(sim, text: String) -> String:
	sim.say(text)
	return text


static func _overlay(dest: Dictionary, raw) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	for key in dest.keys():
		if raw.has(key):
			dest[key] = raw[key]
