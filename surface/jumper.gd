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
const PROJECTS := {
	"cinder":["Ammo harness","+50% ammunition reserve"],
	"mire":["Field panniers","+4 field pack slots"],
	"vellum":["Dash regulator","Dash cooldown drops to 1.8 s"]
}
const MASTERY := {
	"cinder":["Fuse regulator","Grenade cooldown drops to 5 s"],
	"mire":["Trauma pouch","Carry 3 medkits from the jumper"],
	"vellum":["Flux coil","Passive shield recovery rises to 13/s"]
}
# Service preferences belong to this visit, never to the saved blueprint list.
var protected_ids := {}
var stack := false
var batch_size := 1
const TABS := ["storage","gear","armory","forge","lab"]
var stowed := [false,false]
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


func capacity() -> int:
	return BAG + (4 if plans.has("mire_2") else 0)


func reserve_cap(i: int) -> int:
	return RESERVE[i]+(int(RESERVE[i]/2.) if plans.has("cinder_2") else 0)


func speed(rig: int = -1) -> float:
	if rig<0:
		rig = plans.get("rig",0)
	return (4.6 if rig==1 else 5.2)+(.4 if true in stowed else 0.)


func available(run, id: String) -> int:
	return int(run.pack.get(id,0))+int(locker.get(id,0))+int(cargo.get(id,0))


func select_stock(run) -> void:
	var list := items(run.site)
	if spendable(run,list[selection].id)>0 or protected_ids.has(list[selection].id):
		return
	for i in list.size():
		if available(run,list[i].id)>0:
			selection = i
			return


func spendable(run, id: String) -> int:
	return maxi(0,available(run,id)-int(protected_ids.has(id)))


func _cycle(run, step: int) -> void:
	var list := items(run.site)
	for offset in range(1,list.size()+1):
		var idx := posmod(selection+offset*step,list.size())
		if spendable(run,list[idx].id)>0:
			selection = idx
			return
	selection = posmod(selection+step,list.size())


func _transfer(run, id: String, store: bool) -> void:
	var src: Dictionary = run.pack if store else locker
	var dst: Dictionary = locker if store else run.pack
	var n := int(src.get(id,0))
	if n == 0:
		note = "No units in "+("pack." if store else "locker.")
		return
	if not store:
		n = mini(n,capacity()-pack_size(run))
		if n<=0:
			note = "Field pack full."
			return
	if not stack:
		n = 1
	for i in n:
		_shift(src,dst,id)
	note = ("Stored " if store else "Took ")+str(n)+" × "+items(run.site)[selection].name


func kit_cap() -> int:
	return 3 if plans.has("mire_3") else 2


func grenade_delay() -> float:
	return 5. if plans.has("cinder_3") else 7.


func recovery() -> float:
	return 13. if plans.has("vellum_3") else 9.


func _treat(run) -> void:
	var health := 100.-float(run.hp)
	var shield := shield_cap()-float(run.shield)
	run.hp = 100.
	run.shield = shield_cap()
	var take := mini(kits,maxi(0,kit_cap()-run.meds))
	kits -= take
	run.meds += take
	note = "+%d health   /   +%d shield   /   +%d kits" % [roundi(health),roundi(shield),take]
	if kits==0 and run.meds<kit_cap():
		note += "   ·   Locker empty"


func _fill(run, i: int, limit: int) -> String:
	var issued := _supply(run,i,limit)
	# An empty locker must not strand ammunition in the carried reserve.
	var loaded := mini(run.CLIPS[i]-run.magazine[i],run.reserve[i])
	run.reserve[i] -= loaded
	run.magazine[i] += loaded
	if loaded>0 and i==run.weapon:
		run.loading = 0.
	if issued+loaded==0:
		return "Full" if run.reserve[i]>=reserve_cap(i) and run.magazine[i]==run.CLIPS[i] else "Empty locker"
	return "+%d issued" % issued if not loaded else "%d issued, %d reloaded" % [issued,loaded]


func _convert(run) -> void:
	var dest: int = run.weapon
	var src := 1-dest
	if ammo[src]<run.CLIPS[src]:
		note = "Need %d spare rounds in the locker." % run.CLIPS[src]
		return
	ammo[src] -= run.CLIPS[src]
	ammo[dest] += run.CLIPS[dest]
	note = "Locker   /   %d rounds converted to %d" % [run.CLIPS[src],run.CLIPS[dest]]


func _supply(run, i: int, maximum: int) -> int:
	if stowed[i]:
		return 0
	var missing: int = run.CLIPS[i]-run.magazine[i]
	var count := mini(maximum,mini(ammo[i],missing+reserve_cap(i)-run.reserve[i]))
	var fill := mini(count,missing)
	ammo[i] -= count
	run.magazine[i] += fill
	run.reserve[i] += count-fill
	if count>0 and run.weapon==i:
		run.loading = 0.
	return count


func _rack(run, i: int) -> void:
	if stowed[i]:
		stowed[i] = false
		_supply(run,i,ammo[i])
		run.swap(i)
		note = "Weapon retrieved and equipped."
	elif stowed[1-i]:
		note = "Keep one weapon for the field."
	else:
		run.swap(1-i)
		stowed[i] = true
		if run.charged==i:
			run.charged = -1
		ammo[i] += run.reserve[i]+run.magazine[i]
		run.reserve[i] = 0
		run.magazine[i] = 0
		note = "Weapon stored. Movement speed +0.4 m/s."


func recipe(site: String, mastery: bool) -> Array:
	if mastery:
		return [[Atlas.WORLDS[site][1],2],[Atlas.WORLDS[site][2],1]]
	return [[Atlas.EXTRAS[site][0],1],[Atlas.EXTRAS[site][1],1]]


func _research(run, mastery: bool) -> void:
	var key: String = run.site+("_3" if mastery else "_2")
	if not plans.has(run.site+("_2" if mastery else "")):
		note = "Complete the preceding project first."
		return
	if plans.has(key):
		note = "Already installed."
		return
	var parts := recipe(run.site,mastery)
	var missing := PackedStringArray()
	for part in parts:
		var need: int = part[1]-spendable(run,part[0].id)
		if need>0:
			missing.append("%d × %s" % [need,part[0].name])
	if not missing.is_empty():
		note = "Need   "+"   +   ".join(missing)
		return
	for part in parts:
		for i in part[1]:
			_pay(run,part[0].id)
	plans[key] = true
	note = "Project installed."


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


func store_pack(run) -> void:
	for key in run.pack:
		locker[key] = int(locker.get(key,0))+int(run.pack[key])
	run.pack.clear()


func operate(run, action: String) -> void:
	if not accessible(run):
		return
	var list := items(run.site)
	var id: String = list[selection].id
	note = ""
	match action:
		"previous","next":
			_cycle(run,1 if action=="next" else -1)
		"stack":
			stack = not stack
			note = "Move as many as fit." if stack else "Move one unit."
		"protect":
			if protected_ids.has(id):
				protected_ids.erase(id)
				note = "All units available for crafting."
			else:
				protected_ids[id] = true
				note = "Last unit reserved from forging and research."
		"store","withdraw":
			_transfer(run,id,action=="store")
		"store_all":
			store_pack(run)
			note = "Field pack emptied into the locker."
		"scout","guard":
			plans.rig = 0 if action=="scout" else 1
			run.shield = minf(run.shield,shield_cap())
			note = "Suit equipped."
		"treat":
			_treat(run)
		"prep":
			_treat(run)
			for i in 2:
				if not stowed[i]:
					_fill(run,i,ammo[i])
			note = "Serviced   /   %d kits   ·   %d carbine   ·   %d scatter" % [run.meds,run.magazine[0]+run.reserve[0],run.magazine[1]+run.reserve[1]]
		"convert":
			_convert(run)
		"carbine","scatter":
			var index := 0 if action=="carbine" else 1
			if stowed[index]:
				_rack(run,index)
			else:
				run.swap(index)
				note = "Weapon equipped."
		"rack0","rack1":
			_rack(run,0 if action=="rack0" else 1)
		"top_up":
			note = _fill(run,run.weapon,run.CLIPS[run.weapon])
		"unload":
			var i: int = run.weapon
			var n := mini(run.reserve[i],run.CLIPS[i])
			ammo[i] += n
			run.reserve[i] -= n
			note = "%d rounds returned to locker." % n if n else "Reserve empty."
		"supply":
			var lines := PackedStringArray()
			for i in 2:
				if not stowed[i]:
					lines.append(["Carbine ","Scatter "][i]+_fill(run,i,ammo[i]))
			note = "   /   ".join(lines)
		"advanced","master":
			_research(run,action=="master")
		"batch":
			batch_size = 3 if batch_size==1 else 1
		"rounds","meds","barrel","study","beacon":
			var plan: String = run.site if action=="study" else "barrel"
			if action in ["barrel","study"] and plans.has(plan):
				note = "Already installed."
				return
			var qty := batch_size if action in ["rounds","meds","beacon"] else 1
			if spendable(run,id)<qty:
				note = "Need %d usable × %s" % [qty,list[selection].name]
				if protected_ids.has(id):
					note += "   ·   Last unit reserved"
				return
			for i in qty:
				_pay(run,id)
			match action:
				"beacon":
					run.beacons += qty
					note = "%d beacons ready   /   12 s of repair each" % run.beacons
				"rounds":
					ammo[0] += 60*qty
					ammo[1] += 16*qty
					note = "Rounds added to the armory."
				"meds":
					kits += 3*qty
					note = "%d kits added to the medical locker." % (3*qty)
				_:
					plans[plan] = true
					note = "Upgrade installed."
		_:
			if action in TABS:
				page = TABS.find(action)
				select_stock(run)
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
