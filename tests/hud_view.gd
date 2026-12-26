extends SceneTree
## SHOT=/path/prefix godot --fixed-fps 60 -s tests/hud_view.gd
func _initialize() -> void:
	call_deferred("_run")


func capture(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	print(label)
	root.get_texture().get_image().save_png(OS.get_environment("SHOT")+"-"+label+".png")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Engine.time_scale = 0.
	main.menu.planetfall.emit()
	var t = main.expedition
	t.command("mire")
	t.command("biome_1")
	t.command("land")
	t.command("skip")
	await capture("Surface")
	t.command("pause")
	await capture("Cargo")
	t.command("gear_log")
	await capture("Loadout")
	t.command("survey")
	await capture("Scanner")
	t.command("pin_1")
	t.run.hp = 26.
	t.run.shield = 0.
	t.run.magazine[0] = 6
	t.command("load")
	t.run.dash_cd = 1.2
	t.run.grenade_cd = 4.3
	t.run.elapsed = 10.
	t.yard.update(t.run,t.cam,0.,t.overlay.size.aspect())
	await capture("Reload")
	var hunter: Dictionary = t.run.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
	t.run.pos = hunter.pos+Vector2(-1.3,3.6)
	t.yard.yaw = 0.
	hunter.wait = 0.
	for step in 20:
		t.run.tick(.025,Vector2.ZERO,Vector2.ZERO,false)
	t.yard.update(t.run,t.cam,0.,t.overlay.size.aspect())
	await capture("Threat")
	t.command("exit")
	await process_frame
	main._on_start("kestrel")
	await capture("Flight")
	var sim = root.get_node("Game").sim
	var body = sim.planet("mire")
	sim.focus = {"kind":"planet","name":body.name,"id":body.id,"pos":body.pos,"radius":body.radius}
	HelmAssist.set_course(sim)
	await capture("Course")
	main.queue_free()
	await process_frame
	quit()
