extends SceneTree

const Style := preload("res://world/attack_style.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _frame(label := "") -> void:
	await process_frame
	await process_frame
	if label != "" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/combat_" + label + ".png")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frame()
	main.menu._choose("kestrel")
	var game = root.get_node("Game")
	game.paused = true
	game.zoom = 0.86
	var sim: SectorSim = game.sim
	var stage = main.sector.stage
	var skiffs := sim.actors.filter(func(a): return a.class_id == "skiff")
	var target: Dictionary = skiffs.front()
	for i in skiffs.size():
		check(Style.for_ship(skiffs[i]) == ["burst", "missile", "bomb"][i], "Skiff variant")
	check(Style.for_ship(sim.actors.front()) == "energy", "Compact cutter")
	var fighter: Dictionary = sim.craft.front()
	check(Style.for_ship(fighter) == "burst", "Fighter uses tracers")
	check(Style.for_ship({"modules": ["gun_sponson", "coil_cannon"]}) == "burst", "Coil overrides sponson")
	check(Style.for_ship({"modules": ["shard_lance", "gun_sponson"]}) == "energy", "Lance overrides sponson")
	for boss in sim.actors.filter(func(a): return a.has("boss_rank")):
		for velocity in SectorSim.Motherships.salvo(boss):
			SectorSim.Motherships._launch(sim, boss, velocity, true)
			var shot: Dictionary = sim.projectiles.back()
			check(shot.style in ["missile", "bomb", "burst", "energy"], "Attack profile: " + boss.name)
			if shot.size == 18:
				check(shot.style == "bomb", "Slow mines have the bomb silhouette")
	sim.projectiles.clear()
	sim.hold_npc = true
	sim.player.pos = target.home + Vector2(0, 1200)
	sim.player.rot = 0.0
	target.pos = sim.player.pos + Vector2(209, 0)
	target.rot = PI
	for profile in [["kestrel", "", "burst"], ["vesper", "", "energy"], ["anvil", "", "bomb"], ["kestrel", "gun_sponson", "missile"]]:
		sim.player.class_id = profile[0]
		sim.player.modules = [] if profile[1] == "" else [profile[1]]
		var gun: Dictionary = Fit.stats(sim.defs, sim.player).gun
		var hp := float(target.max_hp)
		target.hp = hp
		check(sim.try_fire(sim.player, gun), "Fires " + profile[2])
		sim.tick(0.12, {})
		check(sim.projectiles.size() == 1 and sim.projectiles.front().style == profile[2], "Single projectile")
		await _frame(profile[2])
		if profile[2] == "missile":
			_check_save(sim)
		while not sim.projectiles.is_empty():
			sim.tick(0.02, {})
		check(target.hp == hp - gun.damage and sim.impacts.size() == 1, "One hit per shot")
		var hit: Dictionary = sim.impacts.front()
		check(hit.style == profile[2] and hit.source_team == "captain", "Impact retains incoming style and color")
		check(hit.pos.x < target.pos.x and hit.seed < 65536, "Impact on the facing side with bounded particle angles")
		await _frame()
		check(stage.fleet[target.id].obj.material_overlay != null, "Local hull flash")
		check(stage.fleet[sim.player.id].obj.material_overlay == null, "Flash does not affect shooter")
		sim.tick(0.1, {})
		await _frame(profile[2] + "_hit")
		for i in 9:
			sim.tick(0.2, {})
		await _frame()
		check(sim.impacts.is_empty() and stage.fleet[target.id].obj.material_overlay == null, "Hit fades")
	fighter.state = "working"
	fighter.pos = sim.player.pos + Vector2.LEFT * 130
	await _frame()
	sim.damage_unit(fighter, 1000, target.id)
	await _frame()
	check(sim.impacts.back().destroyed and not stage.fleet[fighter.uid].obj.visible, "No ghost craft")
	check(sim.point_at(fighter.pos).get("id") != fighter.uid, "Lost craft cannot be selected")
	var boss: Dictionary = sim.actors.back()
	sim.player.pos = boss.pos + Vector2(0, 310)
	game.zoom = 0.44
	sim.damage_unit(boss, boss.hp * 0.8, sim.player.id)
	await _frame("breaches")
	check(stage.fleet[boss.id].obj.core.material_overlay != null, "Capital hit spans its separate meshes")
	sim.damage_unit(boss, boss.hp, sim.player.id)
	sim.tick(0.2, {})
	await _frame("destruction")
	check(sim.impacts.back().destroyed and not stage.fleet[boss.id].obj.visible, "Capital breakup")
	check(main.hud.log_label.text.contains(sim.banner) and not main.hud.banner.visible, "Loot notice appears once")
	sim.damage_unit(sim.player, 1e4, boss.id)
	await _frame()
	check(main.sector.effects.death_time > 0 and sim.impacts.back().age == 0, "Loss animation runs with simulation frozen")
	main.sector.effects.death_time = 1.0
	await _frame()
	check(main.hud.dead_box.visible and game.paused, "Loss card follows breakup")
	if not failures:
		print("COMBAT EFFECTS PASS")
	quit(failures)


func _check_save(sim: SectorSim) -> void:
	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict()))
	var copy := SectorSim.new(sim.defs)
	copy.from_dict(save)
	check(copy.projectiles.front().style == "missile" and copy.projectiles.front().age > 0, "In-flight profile survives save")
	save.projectiles.front().erase("style")
	save.projectiles.front().erase("age")
	copy.from_dict(save)
	copy._step_projectiles(0.12)
	check(copy.impacts.front().style == "burst", "Legacy shots can still land")
