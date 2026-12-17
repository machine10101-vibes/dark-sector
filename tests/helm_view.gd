extends SceneTree

## Classic and Free orbit, and a zoom that reaches the Reach in a short scroll.


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	main.menu._choose("vesper")
	for i in 6:
		await process_frame
	var game = root.get_node("Game")
	var view = main.sector
	var hud = main.hud
	if not is_equal_approx(float(game.zoom), 0.9) or str(game.view) != "classic":
		_fail("A new keel starts on the published camera")
		return
	if hud.classic_button == null or hud.free_button == null or hud.zoom_out_button == null:
		_fail("The helm is missing its view controls")
		return
	if hud.helm_flight.text == "" or hud.helm_name.text.find("hull") < 0:
		_fail("The helm is missing the flight readout")
		return
	hud._open("bay")
	await process_frame
	var on_menu: Vector2 = hud.panel.get_global_rect().position + Vector2(40, 80)
	if not hud.menu_wheel(on_menu, true):
		_fail("The wheel on Build should stay on the menu")
		return
	if hud.menu_wheel(Vector2(24, 24), false):
		_fail("The wheel off the menu should be free to zoom")
		return
	hud.install_button.pressed.emit()
	await process_frame
	if hud.bay_preview.shapes != ["mast"] or hud.cluster.modules[0].texture != Silhouette.texture("mast"):
		_fail("Fitting the survey mast did not update both the bay and module slot")
		return
	if hud.panel.get_global_rect().intersects(hud.cluster.get_global_rect()):
		_fail("The radar covers the upgrade list")
		return
	hud._close_panel()
	var before := float(game.zoom)
	view._zoom(-1.0)
	if float(game.zoom) >= before:
		_fail("Zoom out did not pull the camera back")
		return
	for i in 12:
		view._zoom(-1.0)
	if float(game.zoom) > 0.05:
		_fail("Zoom out did not reach sector scale (%s)" % str(game.zoom))
		return
	for i in 12:
		view._zoom(-1.0)
	if not is_equal_approx(float(game.zoom), float(game.MIN_ZOOM)):
		_fail("Zoom out stopped short of the far stop (%s)" % str(game.zoom))
		return
	hud._set_view("free")
	if str(game.view) != "free":
		_fail("Free orbit did not engage")
		return
	view.cam.follow(game.sim.player, float(game.zoom), 0.0)
	if view.cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		_fail("Free orbit left the perspective eye")
		return
	var ship := Vector3(game.sim.player.pos.x, 0.0, game.sim.player.pos.y)
	if view.cam.global_position.distance_to(ship) < 8000.0:
		_fail("Free orbit at the far stop is still inside the pocket")
		return
	hud._set_view("classic")
	if str(game.view) != "classic":
		_fail("Classic did not return")
		return
	view._zoom(1.0)
	if float(game.zoom) <= float(game.MIN_ZOOM):
		_fail("Zoom in did not leave the far stop")
		return
	print("HELM VIEW PASS")
	quit(0)
