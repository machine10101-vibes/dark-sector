extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _bosses(sim: SectorSim) -> Array:
	return sim.actors.filter(func(a): return a.has("boss_rank"))


func _reload(sim: SectorSim) -> SectorSim:
	var restored := SectorSim.new(sim.defs)
	restored.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	return restored


func _run() -> void:
	var game = root.get_node("Game")
	game.begin_new("kestrel")
	var sim: SectorSim = game.sim
	var bosses := _bosses(sim)
	check(bosses.size() == 10, "Expected ten motherships")
	var legacy := sim.to_dict()
	legacy.actors = legacy.actors.filter(func(a): return not a.has("boss_rank"))
	var migrated := SectorSim.new(sim.defs)
	migrated.from_dict(legacy)
	check(_bosses(migrated).size() == 10, "Pre-boss saves should gain the entire roster")
	var patterns := {}
	var last_hp := 0
	var last_damage := 0.0
	var last_delay := INF
	for i in bosses.size():
		var boss: Dictionary = bosses[i]
		check(boss.boss_rank == i + 1 and boss.hp > last_hp, "Increasing hull: " + boss.name)
		last_hp = boss.max_hp
		check(boss.home.distance_to(sim.pocket_pos) > 1600, "The starter pocket must be safe")
		for earlier in bosses.slice(0, i):
			check(boss.home.distance_to(earlier.home) > 4400, "Overlapping patrols")
		for body in sim.planets:
			check(boss.home.distance_to(body.pos) > body.radius + 1500.0, "Arena inside a world")
		sim.player.pos = boss.home - Vector2(430, 0)
		sim.player.vel = Vector2.ZERO
		sim.projectiles.clear()
		sim.lock_actor(boss.id)
		check(sim.solution().max_hp == boss.max_hp and sim.point_at(boss.pos).id == boss.id, "Boss lock")
		sim._step_npc(boss, 0.05)
		check(boss.vel.length() > 0 or boss.boss_rank == 5, "Active strategy: " + boss.name)
		boss.ai.cooldown = 0.0
		sim._step_npc(boss, 0.05)
		check(boss.ai.charge > 0 and sim.projectiles.is_empty(), "Special must give warning")
		if i == 0:
			var copy := _reload(sim)
			check(_bosses(copy)[0].ai.charge == boss.ai.charge, "Charge survives reload")
		var predicted := SectorSim.Motherships.salvo(boss)
		for frame in 28:
			sim._step_npc(boss, 0.05)
		check(sim.projectiles.size() == predicted.size(), "Volley matches warning: " + boss.name)
		patterns[sim.projectiles.size()] = true
		check(sim.projectiles[0].damage > last_damage and boss.ai.cooldown < last_delay, "Escalating specials")
		last_damage = sim.projectiles[0].damage
		last_delay = boss.ai.cooldown
		check(sim.projectiles[0].team == "mothership", "Hostile volley")
		boss.ai.charge = 0.0
		boss.fire_cd = 0.0
		sim.projectiles.clear()
		sim._step_npc(boss, 0.05)
		var hp: float = sim.player.hp
		for frame in 35:
			sim._step_projectiles(0.05)
		check(sim.player.hp < hp, "The broadside can hit a stationary ship: " + boss.name)
		sim.player.hp = sim.player.max_hp
	check(patterns.size() == 10, "Each rank has a different special")
	_loot(sim, bosses)
	if not failures:
		print("MOTHERSHIPS PASS")
	quit(failures)


func _loot(sim: SectorSim, bosses: Array) -> void:
	sim.hold_npc = true
	sim.projectiles.clear()
	var first: Dictionary = bosses[0]
	sim.player.pos = first.pos - Vector2(400, 0)
	sim.player.rot = 0.0
	sim.lock_actor(first.id)
	for i in 160:
		sim.tick(0.05, {"fire": true})
		if not first.alive:
			break
	check(not first.alive and sim.focus.kind == "wreck", "Actual ship fire drops a tracked wreck")
	var wreck: Dictionary = sim.wrecks[0]
	sim.interact(wreck.pos, "use")
	check(not sim.player.modules.has("rust_heart"), "Cannot loot across space")
	var hp := int(sim.player.max_hp)
	sim.player.cargo = {"scrap": Fit.stats(sim.defs, sim.player).cargo_cap}
	sim.player.pos = wreck.pos - Vector2(200, 0)
	sim.interact(wreck.pos, "use")
	check(sim.player.max_hp == hp + 24 and not wreck.stripped, "Full hold leaves cargo, fits relic")
	sim = _reload(sim)
	bosses = _bosses(sim)
	check(bosses.size() == 10 and not bosses[0].alive, "No respawn after reload")
	for boss in bosses:
		sim.player.cargo.clear()
		sim.damage_unit(boss, 5000, sim.player.id)
		wreck = sim.wrecks.back()
		sim.player.pos = wreck.pos - Vector2(200, 0)
		sim.interact(wreck.pos, "use")
		var spec: Dictionary = sim.defs.system.bosses[int(boss.boss_rank) - 1]
		check(sim.player.modules.count(spec.core) == 1, "Unique relic: " + spec.core)
		check(sim.player.cargo.has("salvage_parts") and sim.player.cargo.has(spec.ore), "Parts and ore")
		var total := int(sim.player.cargo[spec.ore])
		if not wreck.stripped:
			sim.player.cargo.clear()
			check(sim.try_salvage(wreck.id) == "ok", "Tender can recover the remainder")
			total += int(sim.player.cargo[spec.ore])
		check(total == 2 + int(boss.boss_rank), "All ore accounted for")
		check(wreck.stripped and sim.try_salvage(wreck.id) == "empty", "No duplicate loot")
	check(sim.wrecks.size() == 10, "One wreck per boss")
	var saved := _reload(sim)
	check(saved.player.modules.size() == 10 and saved.wrecks.back().stripped, "Loot persists")
