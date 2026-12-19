class_name PocketRules
extends RefCounted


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
	claim.vault = int(raw.get("vault", 0))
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
		"store_seed":
			return store_seed(sim)
		"take_seed":
			return take_seed(sim)
		_:
			return ""


static func availability(sim) -> Dictionary:
	var rules: Dictionary = _rules(sim)
	var claim: Dictionary = sim.claim
	var crop: Dictionary = claim.crop
	var animal: Dictionary = claim.animal
	var alive_core := bool(claim.core) and not bool(claim.frozen)
	return {
		"print_core": int(sim.player.cargo.get(str(rules.core.cargo_id), 0)) < 1 and _can_pay(sim, rules.core.cost),
		"plant": in_pocket(sim) and int(sim.player.cargo.get(str(rules.core.cargo_id), 0)) >= 1 and not alive_core,
		"dome": alive_core and not bool(claim.dome) and _can_pay(sim, rules.dome.cost),
		"sow": alive_core and bool(claim.dome) and str(crop.id) == "",
		"harvest": bool(crop.ready) and alive_core,
		"stock": alive_core and bool(claim.dome) and not bool(animal.alive) and _can_pay(sim, rules.animal.cost),
		"feed": bool(animal.alive) and not bool(claim.frozen) and int(sim.player.cargo.get(str(rules.animal.feed_id), 0)) >= 1,
		"sow_shade": alive_core and bool(claim.dome) and str(claim.shade.id) == "",
		"harvest_shade": bool(claim.shade.ready) and alive_core,
		"stock_moth": alive_core and bool(claim.dome) and not bool(claim.moth.alive) and _can_pay(sim, rules.moth.cost),
		"feed_moth": bool(claim.moth.alive) and not bool(claim.frozen) and int(sim.player.cargo.get(str(rules.moth.feed_id), 0)) >= 1,
		"sow_kiln": alive_core and bool(claim.dome) and str(claim.kiln.id) == "",
		"harvest_kiln": bool(claim.kiln.ready) and alive_core,
		"stock_newt": alive_core and bool(claim.dome) and not bool(claim.newt.alive) and _can_pay(sim, rules.newt.cost),
		"feed_newt": bool(claim.newt.alive) and not bool(claim.frozen) and int(sim.player.cargo.get(str(rules.newt.feed_id), 0)) >= 1,
		"sow_rime": alive_core and bool(claim.dome) and str(claim.rime.id) == "",
		"harvest_rime": bool(claim.rime.ready) and alive_core,
		"stock_hare": alive_core and bool(claim.dome) and not bool(claim.hare.alive) and _can_pay(sim, rules.hare.cost),
		"feed_hare": bool(claim.hare.alive) and not bool(claim.frozen) and int(sim.player.cargo.get(str(rules.hare.feed_id), 0)) >= 1,
		"ward": alive_core and not bool(claim.defense.get("ward", false)) and _can_pay(sim, rules.ward.cost),
		"turret": alive_core and not bool(claim.defense.online) and _can_pay(sim, rules.defense.cost),
		"patch": alive_core and float(claim.integrity) < float(rules.integrity_max) - 0.5 and _can_pay(sim, rules.patch.cost),
		"store_seed": int(sim.player.cargo.get("ember_kale", 0)) >= 1,
		"take_seed": int(claim.get("vault", 0)) >= 1,
	}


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
	var stats = Fit.stats(sim.defs, sim.player)
	if Fit.cargo_used(sim.player) >= int(stats.cargo_cap):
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
	var stats = Fit.stats(sim.defs, sim.player)
	if Fit.cargo_used(sim.player) >= int(stats.cargo_cap):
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
	var rules: Dictionary = _rules(sim)
	var moth: Dictionary = sim.claim.moth
	if not bool(moth.alive):
		return _said(sim, "The lee is empty.")
	if bool(sim.claim.frozen):
		return _said(sim, "The homestead is frozen. She is paused, not hungry.")
	var feed_id := str(rules.moth.feed_id)
	if int(sim.player.cargo.get(feed_id, 0)) < 1:
		return _said(sim, "She wants lamp lichen, and the hold has none.")
	_take(sim, feed_id, 1)
	var was := float(moth.hunger)
	moth.hunger = 0.0
	moth.warned = false
	sim.quest_flags["moth_fed"] = true
	sim.sfx("extract")
	return _said(sim, _fed_line("lamp moth", was, float(rules.moth.hunger_seconds)))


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
	var stats = Fit.stats(sim.defs, sim.player)
	if Fit.cargo_used(sim.player) >= int(stats.cargo_cap):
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
	var rules: Dictionary = _rules(sim)
	var newt: Dictionary = sim.claim.newt
	if not bool(newt.alive):
		return _said(sim, "The kiln pen is empty.")
	if bool(sim.claim.frozen):
		return _said(sim, "The homestead is frozen. She is paused, not hungry.")
	var feed_id := str(rules.newt.feed_id)
	if int(sim.player.cargo.get(feed_id, 0)) < 1:
		return _said(sim, "She wants glasswheat, and the hold has none.")
	_take(sim, feed_id, 1)
	var was := float(newt.hunger)
	newt.hunger = 0.0
	newt.warned = false
	sim.sfx("extract")
	return _said(sim, _fed_line("cinder newt", was, float(rules.newt.hunger_seconds)))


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
	var stats = Fit.stats(sim.defs, sim.player)
	if Fit.cargo_used(sim.player) >= int(stats.cargo_cap):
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
	var rules: Dictionary = _rules(sim)
	var hare: Dictionary = sim.claim.hare
	if not bool(hare.alive):
		return _said(sim, "The windward pen is empty.")
	if bool(sim.claim.frozen):
		return _said(sim, "The homestead is frozen. She is paused, not hungry.")
	var feed_id := str(rules.hare.feed_id)
	if int(sim.player.cargo.get(feed_id, 0)) < 1:
		return _said(sim, "She wants rime reed, and the hold has none.")
	_take(sim, feed_id, 1)
	var was := float(hare.hunger)
	hare.hunger = 0.0
	hare.warned = false
	sim.sfx("extract")
	return _said(sim, _fed_line("rime hare", was, float(rules.hare.hunger_seconds)))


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
	var rules: Dictionary = _rules(sim)
	var animal: Dictionary = sim.claim.animal
	if not bool(animal.alive):
		return _said(sim, "The pen is empty.")
	if bool(sim.claim.frozen):
		return _said(sim, "The homestead is frozen. She is paused, not hungry.")
	var feed_id := str(rules.animal.feed_id)
	if int(sim.player.cargo.get(feed_id, 0)) < 1:
		return _said(sim, "She wants ember kale, and the hold has none.")
	_take(sim, feed_id, 1)
	var was := float(animal.hunger)
	animal.hunger = 0.0
	animal.warned = false
	sim.sfx("extract")
	return _said(sim, _fed_line("ash hen", was, float(rules.animal.hunger_seconds)))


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
	if int(sim.player.cargo.get("ember_kale", 0)) < 1:
		return _said(sim, "The vault wants ember kale, and the hold has none.")
	_take(sim, "ember_kale", 1)
	sim.claim.vault = int(sim.claim.get("vault", 0)) + 1
	sim.sfx("extract")
	return _said(sim, "Ember kale in the seed vault. %d kept. A freeze does not eat it." % int(sim.claim.vault))


static func take_seed(sim) -> String:
	if int(sim.claim.get("vault", 0)) < 1:
		return _said(sim, "The seed vault is empty.")
	var stats = Fit.stats(sim.defs, sim.player)
	if Fit.cargo_used(sim.player) >= int(stats.cargo_cap):
		return _said(sim, "The hold is full. The kale stays in the vault.")
	sim.claim.vault = int(sim.claim.vault) - 1
	sim._add_cargo("ember_kale", 1)
	sim.sfx("extract")
	return _said(sim, "Ember kale out of the vault. %d kept." % int(sim.claim.vault))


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
	_hunger(sim, rules, dt)
	_tend(sim, sim.claim.moth, rules.moth, "lamp moth", dt)
	_tend(sim, sim.claim.newt, rules.newt, "cinder newt", dt)
	_tend(sim, sim.claim.hare, rules.hare, "rime hare", dt)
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


static func _hunger(sim, rules: Dictionary, dt: float) -> void:
	var animal: Dictionary = sim.claim.animal
	if not bool(animal.alive):
		return
	_tend(sim, animal, rules.animal, "ash hen", dt)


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
