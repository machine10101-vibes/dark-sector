extends SceneTree
const Sortie := preload("res://surface/sortie.gd")
const Atlas := preload("res://surface/atlas.gd")
var failed := false


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var defs := {}
	for key in ["ships","modules","craft","system","factions","quests","claim","harvest"]:
		defs[key] = Serde.load_json("res://data/"+key+".json")
	var sim := SectorSim.new(defs)
	sim.new_game("kestrel")
	var previous := sim.to_dict()
	for body in sim.planets:
		for item in Atlas.EXTRAS[body.id]:
			previous.deposits.erase(Atlas.stock_key(body.id,item.id))
	sim.from_dict(previous)
	for body in sim.planets:
		var site: String = body.id
		var material: Dictionary = Atlas.EXTRAS[site][0]
		var loot: Dictionary = Atlas.EXTRAS[site][1]
		var atlas := Atlas.new(body)
		var port := Sortie.new(body)
		for j in 600:
			port.tick(.05,Vector2.ZERO,Vector2.ZERO,false)
		check(port.hp == 100. and port.shield == 60.,"Quiet pad "+site)
		for pin in atlas.chart().pins:
			var run := Sortie.new(body,pin)
			run.use_hold(sim)
			var hunters := run.units.filter(func(u): return u.tile == Vector2i.ZERO)
			check(hunters.size() == 1,"Native hunter "+site)
			var u: Dictionary = hunters[0]
			var grazer: Dictionary = run.herd[0]
			run.pos = grazer.home+Vector2.ONE
			run.tick(.03,Vector2.ZERO,Vector2.ZERO,false)
			check(grazer.alarm,"Grazer flees "+site)
			run.pos = u.pos+Vector2.UP*3.
			u.wait = 0.
			run.tick(.03,Vector2.ZERO,Vector2.ZERO,false)
			check(u.wind>0. and run.shield == 60.,"Telegraph "+site)
			run.pos += Vector2.LEFT*5.
			for j in 43:
				run.tick(.05,Vector2.ZERO,Vector2.ZERO,false)
			check(run.shield == 60.,"Dodge locked attack "+site)
			run.pos = u.pos+Vector2.UP*2.
			u.wait = 0.
			for j in 43:
				run.tick(.05,Vector2.ZERO,Vector2.ZERO,false)
			check(run.shield == 60.-u.species.damage,"Single hit "+site)
			check(run.pos.distance_to(u.pos) > 1.2,"Clear the pilot after impact "+site)
			# Use the in-game automatic targeting and fire rate.
			for i in 22:
				if u.hp > 0:
					run.tick(.05,Vector2.ZERO,Vector2.ZERO,true)
			check(not run.units.has(u),"Carbine kill "+site)
			check(run.pack.get(loot.id,0)==1 and run.surveyed.has("biosign"),"Trophy "+site)
			var deposit: Dictionary = run.outcrops[Vector2i.ZERO]
			run.pos = deposit.pos
			run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
			run.scan()
			run.scan()
			check(run.pack.get(material.id,0) == 1,"Harvest once "+site)
			run.pos = Vector2(105,0)
			run._stream()
			run.pos = run.base
			run._stream()
			check(run.units.all(func(x): return x.tile != Vector2i.ZERO),"Hunter stays dead "+site)
			check(run.outcrops[Vector2i.ZERO].done and run.herd.size()<=27,"Streamed outcrop "+site)
			run.result = "orbit"
			check(run.settle(sim) == "ok" and run.settle(sim) == "","Return and settle "+site)
			check(sim.pdo_alert == body.protected,"Compact heat "+site)
			sim.pdo_alert = false
		for item in [material,loot]:
			var key := Atlas.stock_key(site,item.id)
			check(sim.player.cargo.get(item.id,0) == 4 and sim.deposits[key] == item.amount-4,"Stock "+key)
			check(SectorArt.texture(item.id) != null and sim.resource_name(item.id) == item.name,"Icon "+key)
		var empty := Sortie.new(body,atlas.chart().pins[0])
		empty.room = 0
		var local_hunter = empty.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
		empty._damage(local_hunter,500)
		check(empty.pack.is_empty(),"Full cargo refuses drops")
		var flee := Sortie.new(body,atlas.chart().pins[1])
		var attacker: Dictionary = flee.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
		attacker.target = attacker.pos+Vector2(1,2)
		attacker.wind = .42
		var target: Vector2 = attacker.target
		flee.pos = Vector2(18.,0.)
		flee._stream()
		check((attacker.target-flee.base).is_equal_approx(target),"Attack mark survives origin change")
		check(flee.outcrops.size()<=9 and flee.herd.size()<=27,"Bounded local populations")
	var loaded := SectorSim.new(defs)
	loaded.from_dict(sim.to_dict())
	check(loaded.deposits == sim.deposits and loaded.player.cargo == sim.player.cargo,"Persistent stocks")
	loaded.player.pos = loaded.city_pos
	for group in Atlas.EXTRAS.values():
		for item in group:
			check(PlasmaHarvest.city_sell(loaded,item.id) == "","Sale "+item.id)
	if not failed:
		print("ECOLOGY PASS")
	quit(1 if failed else 0)
