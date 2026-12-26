extends RefCounted
## A sortie stages its cargo, costs and blueprints until a successful extraction.
const Atlas := preload("res://surface/atlas.gd")
const PAD := Vector2(0,11)
const RAMP := Vector2(0,6.3)
const BAG := 8
const RESERVE := [120,32]
const TECH := {
	"cinder":["Bore lining","Faster reloads on both weapons"],
	"mire":["Biocatalyst","Medkits heal 90 instead of 60"],
	"vellum":["Cryocells","Increase maximum shield by 20"]
}
var locker := {}
var used := {}
var cargo := {}
var paid := {}
var plans := {}
var ammo := [240,64]
var kits := 4
var selection := 0
var page := 0
var note := ""


func load_ship(sim) -> void:
	plans = sim.jumper.duplicate(true)
	cargo = sim.player.cargo.duplicate()


func items(site: String) -> Array:
	return Atlas.WORLDS[site]+Atlas.EXTRAS[site]


func shield_cap() -> float:
	return 60.+(20. if plans.has("vellum") else 0.)+(25. if plans.get("rig",0)==1 else 0.)


func distance(run) -> float:
	return run.pos.distance_to(run.base+RAMP)


func accessible(run) -> bool:
	return run.result.is_empty() and run.hp>0. and distance(run)<=3.6


func _shift(src: Dictionary, dst: Dictionary, id: String) -> void:
	src[id] -= 1
	if src[id] == 0:
		src.erase(id)
	dst[id] = int(dst.get(id,0))+1


func _pay(run, id: String) -> bool:
	if locker.get(id,0)>0:
		_shift(locker,used,id)
	elif run.pack.get(id,0)>0:
		_shift(run.pack,used,id)
	elif cargo.get(id,0)>0:
		_shift(cargo,paid,id)
		run.room += 1
		return true
	else:
		note = "Select a material you have in stock."
		return false
	run.samples -= 1
	return true


func operate(run, action: String) -> void:
	if not accessible(run):
		return
	var list := items(run.site)
	var id: String = list[selection].id
	note = ""
	match action:
		"previous","next":
			selection = posmod(selection+(1 if action=="next" else -1),list.size())
		"store":
			if run.pack.get(id,0)>0:
				_shift(run.pack,locker,id)
				note = "Stored one "+list[selection].name
			else:
				note = "No selected material in the field pack."
		"withdraw":
			if pack_size(run)>=BAG:
				note = "Field pack full."
			elif locker.get(id,0)>0:
				_shift(locker,run.pack,id)
				note = "Transferred to your field pack."
			else:
				note = "No selected material in the locker."
		"store_all":
			for key in run.pack.keys():
				locker[key] = int(locker.get(key,0))+int(run.pack[key])
			run.pack.clear()
			note = "Field pack emptied into the locker."
		"scout","guard":
			plans.rig = 0 if action=="scout" else 1
			run.shield = minf(run.shield,shield_cap())
			note = "Suit equipped."
		"treat":
			run.hp = 100.
			run.shield = shield_cap()
			var take := mini(kits,maxi(0,2-run.meds))
			kits -= take
			run.meds += take
			note = "Suit repaired and vitals restored."
		"carbine","scatter":
			run.swap(0 if action=="carbine" else 1)
			note = "Weapon equipped."
		"supply":
			for i in 2:
				var rounds := mini(ammo[i],RESERVE[i]-run.reserve[i]+run.CLIPS[i]-run.magazine[i])
				ammo[i] -= rounds
				var clip := mini(rounds,run.CLIPS[i]-run.magazine[i])
				run.magazine[i] += clip
				run.reserve[i] += rounds-clip
			run.loading = 0.
			note = "Transferred available ammunition."
		"rounds","meds","barrel","study":
			var plan: String = run.site if action=="study" else "barrel"
			if action in ["barrel","study"] and plans.has(plan):
				note = "Already installed."
				return
			if not _pay(run,id):
				return
			match action:
				"rounds":
					ammo[0] += 60
					ammo[1] += 16
					note = "Rounds added to the armory."
				"meds":
					kits += 3
					note = "Three kits added to the medical locker."
				_:
					plans[plan] = true
					note = "Upgrade installed. Return to orbit to save."
		_:
			if action in ["storage","gear","armory","forge","lab"]:
				page = ["storage","gear","armory","forge","lab"].find(action)
			elif action.begins_with("item_"):
				selection = clampi(action.trim_prefix("item_").to_int(),0,list.size()-1)


func pack_size(run) -> int:
	var count: int = run.samples
	for n in locker.values():
		count -= int(n)
	return count


func settle(run, sim) -> String:
	# Never charge a stale inventory or apply only part of a research purchase.
	for id in paid:
		if sim.player.cargo.get(id,0) < paid[id]:
			return "empty"
	var space := int(Fit.stats(sim.defs,sim.player).cargo_cap)-Fit.cargo_used(sim.player)
	for n in paid.values():
		space += int(n)
	if space<run.samples:
		return "full"
	for item in items(run.site):
		var id: String = item.id
		var need := int(used.get(id,0))+int(locker.get(id,0))+int(run.pack.get(id,0))
		if need>int(sim.deposits.get(Atlas.stock_key(run.site,id),0)):
			return "empty"
	for id in paid:
		sim.player.cargo[id] -= paid[id]
		if sim.player.cargo[id]==0:
			sim.player.cargo.erase(id)
	var status := "survey"
	for batch in [used,locker,run.pack]:
		for id in batch:
			for i in int(batch[id]):
				status = sim.try_extract(run.site,1,id,is_same(batch,used))
				if status!="ok":
					return status
	sim.jumper = plans.duplicate(true)
	return status
