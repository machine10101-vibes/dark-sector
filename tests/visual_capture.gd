extends SceneTree
## Run with a real renderer and --fixed-fps 60. SHOT is an optional output path
## prefix. Compare images at the same resolution, with identical landing pins.
var prefix := OS.get_environment("SHOT")
var failed := false


func _initialize() -> void:
	if prefix.is_empty():
		prefix = ProjectSettings.globalize_path("user://Dark-Sector")
	call_deferred("_run")


func capture(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := prefix+"-"+label+".png"
	print(path," ",frame.get_size()," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if frame.save_png(path) != OK:
		push_error("Unable to write "+path)
		failed = true


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	Engine.time_scale = 0.
	await capture("Title")
	main.menu.planetfall.emit()
	var expedition = main.expedition
	var all_biomes := OS.get_environment("BIOMES") == "1"
	for body in root.get_node("Game").defs.system.planets:
		var site: String = body.id
		expedition.command(site)
		await capture(site+"-Orbit")
		for i in (4 if all_biomes else 1):
			expedition.command(site)
			var label := site
			if all_biomes:
				expedition.command("biome_"+str(i))
				label += "-"+str(expedition.atlas.at_pin(expedition.pin).label).replace(" ","-")
			else:
				expedition.pin = Vector2.ZERO if site == "cinder" else Vector2(13.,26.)
			expedition.touchdown()
			await capture(label)
			if all_biomes and i == 1:
				var run = expedition.run
				var hunter = run.units.filter(func(u): return u.tile == Vector2i.ZERO).front()
				run.pos = hunter.pos+Vector2(-1.9,3.2)
				hunter.wait = 0.
				for step in 15:
					run.tick(.025,Vector2.ZERO,Vector2.ZERO,false)
				expedition.yard.update(run,expedition.cam,0.,expedition.overlay.size.aspect())
				await capture(site+"-Attack")
			expedition.screen = "map"
			expedition.view.remove_child(expedition.yard)
			expedition.yard.queue_free()
			expedition.yard = null
	expedition.command("exit")
	await process_frame
	main._on_start("kestrel")
	for i in 4:
		await process_frame
	await capture("Flight")
	var game = root.get_node("Game")
	if all_biomes:
		main.hud._open_compass()
		await capture("Compass")
		var atlas = main.hud.compass
		atlas._inspect(atlas.catalog.groups[0][0])
		await capture("Profile")
		atlas.dismissed.emit()
		await process_frame
	game.sim.player.pos = game.sim.city_pos
	main.hud._open("bay")
	main.hud.dock._choose("ion_booster")
	await capture("Hangar")
	main.hud.dock.world.yaw = 1.22
	main.hud.dock.world.zoom = .72
	main.hud.dock.world.frame()
	await capture("Inspection")
	main.hud._close_panel()
	await process_frame
	main.queue_free()
	await process_frame
	quit(1 if failed else 0)
