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
	var catalog = load("res://ui/compass_catalog.gd").new(sim)
	var goods := {}
	for body in sim.planets:
		var entries: Array = catalog.groups[0].filter(func(e): return e.kind == "planet" and e.source.id == body.id)
		check(entries.size() == 1,body.name+" in compass")
		var facts := str(catalog.facts(entries.front()))
		var atlas := Atlas.new(body)
		var pins: Array = atlas.chart().pins
		var count := [0,0,0,0]
		for latitude in range(-90,91,6):
			for longitude in range(-180,180,6):
				var pin := Vector2(longitude,latitude)
				var n := Atlas.direction(pin)
				var climate := atlas.field(n)
				count[Atlas.index(climate)] += 1
				check(is_finite(atlas.elevation(n,Atlas.weights(climate))),"Invalid elevation")
				check(atlas.at_pin(pin) == atlas.at_pin(pin+Vector2(360,0)),"Longitude wrap")
		for sign_y in [-90,90]:
			var pole := Sortie.new(body,Vector2(133,sign_y))
			check(pole.height(Vector2.ZERO) == Sortie.new(body,Vector2(-55,sign_y)).height(Vector2.ZERO),"Unique pole")
			check(pole.coordinates().is_finite(),"Polar travel")
		print(body.name,"  ",count,"  ",pins)
		for i in 4:
			var item: Dictionary = Atlas.WORLDS[body.id][i]
			var id: String = item.id
			var key := Atlas.stock_key(body.id,id)
			check(not goods.has(id) and count[i]>0,"Exclusive reachable resource "+id)
			check(facts.contains(item.name) and facts.contains(item.label),"Compass habitat "+id)
			goods[id] = true
			check(sim.resource_name(id) == item.name and SectorArt.texture(id) != null,"Cargo identity "+id)
			var run := Sortie.new(body,pins[i])
			run.use_hold(sim)
			check(run.atlas.biome(Vector2.ZERO).id == id,"Pin agrees with globe "+id)
			var region: Dictionary = run.regions[Vector2i.ZERO]
			check(region.resource.id == id,"First deposit "+id)
			var guide := preload("res://surface/field_nav.gd").new()
			var extras: Array = Atlas.EXTRAS[body.id]
			check(guide.source(run,extras[0].id).get("kind")=="outcrop","Field sample "+extras[0].id)
			check(guide.source(run,extras[1].id).has("hunt"),"Hunter drop "+extras[1].id)
			check(guide.track(run,id) and guide.objective(run).tile==region.tile,"Nearest resource "+id)
			var left := int(sim.deposits[key])
			var start := int(sim.player.cargo.get(id,0))
			run.pos = region.pos
			run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
			run.scan()
			run.scan()
			check(guide.objective(run).get("at")!=region.pos-run.base,"Retire harvested pin "+id)
			check(run.pack == {id:1} and run.samples == 1,"One sample per site "+id)
			check(run.settle(sim) == "" and sim.deposits[key] == left,"No early transfer "+id)
			run.result = "orbit"
			check(run.settle(sim) == "ok" and run.settle(sim) == "","Settle once "+id)
			check(sim.player.cargo[id] == start+1 and sim.deposits[key] == left-1,"Correct stock "+id)
			check(sim.pdo_alert == body.protected,"Protected extraction "+id)
			sim.pdo_alert = false
			var repeat_run := Sortie.new(body,pins[i])
			check(repeat_run.height(Vector2(11,4)) == run.height(Vector2(11,4)),"Repeat visit "+id)
			var before := run.height(Vector2(33,3))
			run.pos = Vector2(34,3)
			run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
			check(is_equal_approx(before,run.height(run.base+Vector2(33,3))),"Origin shift "+id)
	var snapshot := sim.to_dict()
	var restored := SectorSim.new(defs)
	restored.from_dict(snapshot)
	check(restored.deposits == sim.deposits and restored.player.cargo == sim.player.cargo,"Persistent cargo and deposits")
	restored.player.pos = restored.city_pos
	for id in goods:
		var balance := int(restored.player.scrip)
		check(PlasmaHarvest.city_sell(restored,id) == "" and restored.player.scrip>balance,"Sale "+id)
	check(sim.try_extract("mire",1,"obsidian") == "missing","Foreign resources refused")
	snapshot.deposits = {"cinder":0,"mire":2,"vellum":1}
	restored.from_dict(snapshot)
	check(restored.deposits.cinder == 0 and restored.deposits["mire/blue_resin"] == 14,"Legacy save")
	var full := Sortie.new(restored.planet("mire"))
	restored.player.cargo = {"iron":500}
	full.use_hold(restored)
	full.nearby = full.regions[Vector2i.ZERO]
	full.scan()
	check(full.samples == 0 and not full.nearby.done,"Full hold")
	var dry := Sortie.new(restored.planet("cinder"))
	dry.use_hold(restored)
	dry.nearby = dry.regions[Vector2i.ZERO]
	dry.scan()
	check(dry.samples == 0 and dry.nearby.done,"Exhausted seam")
	if not failed:
		print("BIOMES PASS")
	quit(1 if failed else 0)
