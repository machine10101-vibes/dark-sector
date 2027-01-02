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
const TABS := ["storage","gear","armory","forge","lab","ops"]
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
	if spendable(run,list[selection].id)>0:
		return
	for i in list.size():
		if spendable(run,list[i].id)>0:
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
	var original := int(src.get(id,0))
	var n := original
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
	if stack and n < original:
		note = "Pack full   /   Took %d   ·   %d left in locker" % [n,original-n]
		return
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
	run.hurt = 0.
	run.hp = 100.
	run.shield = shield_cap()
	var take := mini(kits,maxi(0,kit_cap()-run.meds))
	kits -= take
	run.meds += take
	note = "Recovered   /   +%d HP   ·   +%d shield   ·   kits +%d" % [roundi(health),roundi(shield),take]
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
		if run.magazine[i]+run.reserve[i] == 0:
			note = "Retrieved empty   /   Kept active weapon"
			return
		run.swap(i)
		note = "Weapon retrieved and equipped."
	elif stowed[1-i]:
		note = "Keep one weapon for the field."
	elif run.magazine[1-i]+run.reserve[1-i] == 0 and run.magazine[i]+run.reserve[i] > 0:
		note = "Load the other weapon before storing this one."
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
	# At capacity, consume a carried sample first to reopen a field slot.
	if pack_size(run) >= capacity() and run.pack.get(id,0)>0:
		_shift(run.pack,used,id)
	elif locker.get(id,0)>0:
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
			var other: int = 1-run.weapon
			if run.magazine[run.weapon] == 0 and not stowed[other] and run.magazine[other] > 0:
				run.swap(other)
			var active: String = ["Carbine","Scattergun"][run.weapon] if run.magazine[run.weapon] > 0 else "No ammo"
			note = "Serviced   /   %s   ·   Kits %d" % [active,run.meds]
		"convert":
			_convert(run)
		"carbine","scatter":
			var index := 0 if action=="carbine" else 1
			if stowed[index]:
				_rack(run,index)
			elif run.magazine[index] == 0 and run.reserve[index] > 0:
				run.swap(index)
				_fill(run,index,0)
				note = "Equipped   /   Loaded %d from reserve" % run.magazine[index]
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
			if run.reserve[i] == 0 and run.loading > 0.:
				run.loading = 0.
				note = "Returned %d rounds   /   Reload stopped" % n
				return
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
			batch_size = {1:3,3:5,5:1}[batch_size]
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
					note = "%d beacons ready   /   %d s each" % [run.beacons,run.beacon_duration()]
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
				if action in ["forge","lab","ops"]:
					select_stock(run)
			elif action in OPS and page == TABS.find("ops"):
				_field_order(run,action,id)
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


# The HUD and command handler share the same live quotes. No stored prices
# or stock indices survive a purchase, a tab change or another visit.
const OPS := {
	"duplicates":"Stow duplicates", "fill_pack":"Fill pack",
	"courier":"Reset courier", "stim":"Sprint dose",
	"prime":"Prime shot", "balance":"Cross-load",
	"pulses":"Stun pulse", "bundle":"Field kit",
	"magnet":"Supply magnet", "anchor":"Beacon cell"
}
const COSTS := {"pulses":1, "bundle":2, "magnet":3, "anchor":4}


func _cross_feed(run) -> int:
	for i in 2:
		# Transfer a full clip only if the empty gun has no other source.
		if not stowed[i] and run.magazine[i]+run.reserve[i]+ammo[i]==0 and ammo[1-i]>=run.CLIPS[1-i]:
			return i
	return -1


func quote(run, action: String) -> Dictionary:
	var ready := true
	var label := ""
	match action:
		"duplicates":
			var excess := 0
			for n in run.pack.values():
				excess += maxi(0,n-1)
			ready = excess>0
			label = "%d extra   ·   Keep 1 of each" % excess
		"fill_pack":
			var take := mini(run.samples-pack_size(run),capacity()-pack_size(run))
			ready = take>0
			label = "%d from locker" % take if ready else ("Pack full" if pack_size(run)==capacity() else "Locker empty")
		"courier":
			ready = not run.courier_ready and kits>=2
			label = "Courier ready" if run.courier_ready else "2 locker kits   ·   1 pickup"
		"stim":
			ready = run.overdrive<=0. and kits>=1
			label = "%.0f s sprint active" % run.overdrive if run.overdrive>0. else "1 kit   ·   +35% for 20 s"
		"prime":
			var fee := int(run.CLIPS[run.weapon]/2.)
			ready = run.charged<0 and run.magazine[run.weapon]>0 and ammo[run.weapon]>=fee
			label = "%d locker rounds   ·   +50%%" % fee
			if run.charged>=0:
				label = "Shot already charged"
			elif run.magazine[run.weapon]==0:
				label = "Load weapon first"
		"balance":
			var dest := _cross_feed(run)
			ready = dest>=0
			label = "Needs empty gun + spare" if not ready else "%d spare → %d loaded" % [run.CLIPS[1-dest],run.CLIPS[dest]]
		_:
			if not COSTS.has(action):
				return {"ready":false, "label":"Unknown order"}
			var id: String = items(run.site)[selection].id
			ready = spendable(run,id)>=COSTS[action]
			label = "Cost %d   ·   " % COSTS[action] + {
				"pulses":"+1 pulse", "bundle":"Kit, pulse, beacon",
				"magnet":"Pickup 3.6 m", "anchor":"18 s field"}[action]
			if action in ["magnet","anchor"] and plans.has(action):
				ready = false
				label = "Installed   ·   " + ("3.6 m" if action=="magnet" else "18 s")
	return {"ready":ready,"label":label}


func _field_order(run, action: String, id: String) -> void:
	var offer := quote(run,action)
	if not offer.ready:
		note = "Unavailable   /   " + offer.label
		return
	if COSTS.has(action):
		for i in COSTS[action]:
			_pay(run,id)
	match action:
		"duplicates":
			for key in run.pack.keys():
				while run.pack[key]>1:
					_shift(run.pack,locker,key)
			note = "Ready   /   Kept one of each   ·   %d carried" % pack_size(run)
		"fill_pack":
			var list := items(run.site)
			for i in list.size():
				var key: String = list[(selection+i)%list.size()].id
				while locker.get(key,0)>0 and pack_size(run)<capacity():
					_shift(locker,run.pack,key)
			note = "Ready   /   Pack %d of %d   ·   Selected stock first" % [pack_size(run),capacity()]
		"courier":
			kits -= 2
			run.courier_ready = true
			note = "Ready   /   Courier restored   ·   %d kits left" % kits
		"stim":
			kits -= 1
			run.overdrive = 20.
			note = "Ready   /   Sprint +35%% for 20 s   ·   %d kits left" % kits
		"prime":
			ammo[run.weapon] -= int(run.CLIPS[run.weapon]/2.)
			run.charged = run.weapon
			note = "Ready   /   Next %s shot +50%%" % ["carbine","scattergun"][run.weapon]
		"balance":
			var dest := _cross_feed(run)
			ammo[1-dest] -= run.CLIPS[1-dest]
			run.magazine[dest] = run.CLIPS[dest]
			if dest==run.weapon:
				run.loading = 0.
			note = "Ready   /   %s loaded   ·   %d rounds" % [["Carbine","Scattergun"][dest],run.CLIPS[dest]]
		"pulses":
			run.pulses += 1
			note = "Ready   /   Stun pulses   ×%d" % run.pulses
		"bundle":
			run.pulses += 1
			run.beacons += 1
			kits += 1
			note = "Ready   /   +1 locker kit   ·   +1 pulse   ·   +1 beacon"
		"magnet","anchor":
			plans[action] = true
			note = "Ready   /   " + OPS[action] + " installed"
