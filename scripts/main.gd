extends Node

var menu: CanvasLayer
var hangar: CanvasLayer
var sector: Node2D
var hud: CanvasLayer
var tones: Node


func _ready() -> void:
	tones = preload("res://audio/tones.gd").new()
	add_child(tones)
	menu = preload("res://ui/menu.gd").new()
	add_child(menu)
	menu.preview_sound.connect(func(kind: String): tones.play(kind,0.,-5.))
	menu.start_game.connect(_on_start)
	menu.start_duel.connect(start_duel)
	menu.trial.connect(start_trial)
	menu.start_gauntlet.connect(start_gauntlet)
	menu.continue_game.connect(_on_continue)
	menu.enter_world.connect(_on_enter_world)
	menu.quit_game.connect(_on_quit)
	menu.chart_changed.connect(_on_chart)


func _process(delta: float) -> void:
	if Game.sim == null or Game.mode != "sector" or sector == null:
		tones.engine(0.0, delta)
		tones.quiet()
		return
	var ship: Dictionary = Game.sim.player
	var power := 0.0
	if ship.alive and not Game.paused:
		power = 0.1 + 0.66 * float(ship.spool) + 0.24 * minf(1, ship.vel.length() / Fit.VMAX)
	tones.engine(power, delta)
	var charge := 0.
	if Game.combat and not Game.paused and ship.alive and sector.director.weapon == "arc":
		charge = sector.director.charge
	var track: Dictionary = Game.sim.salvo.approach(ship) if not Game.paused and ship.alive else {}
	tones.mix_combat(Game.sim.sfx_queue,ship.pos,sector.cam.global_basis.x,charge,delta,track)
	Game.sim.sfx_queue.clear()


func _on_start(class_id: String) -> void:
	Game.begin_new(class_id)
	_enter_sector()


func start_duel() -> void:
	Game.begin_duel()
	_enter_sector()


func start_trial(settings: Dictionary) -> void:
	Game.begin_duel(settings)
	_enter_sector()
	sector.director.select(settings.weapon)


func start_gauntlet(class_id := "") -> void:
	Game.begin_gauntlet(class_id if class_id != "" else "kestrel")
	_enter_sector()


func restart_fight() -> void:
	if Game.sim != null and not Game.sim.gauntlet.is_empty():
		start_gauntlet(str(Game.sim.player.class_id))
	elif Game.sim != null and not Game.sim.trial.is_empty():
		start_trial(Game.sim.trial)
	else:
		start_duel()


func _on_continue() -> void:
	var message := Game.try_load()
	if message != "":
		return
	_open_hangar()


func _on_enter_world(payload: Dictionary) -> void:
	var ship: Dictionary = payload.get("mothership", {})
	var save = payload.get("save", null)
	var class_id := str(ship.get("class_id", "vesper"))
	Online.mothership_id = str(ship.get("id", ""))
	if typeof(save) == TYPE_DICTIONARY and not save.is_empty():
		var message := Game.load_online(save, class_id)
		if message != "":
			return
		_open_hangar()
		return
	Game.begin_new(class_id)
	_enter_sector()


func _open_hangar() -> void:
	menu.hide()
	if sector != null:
		sector.hide()
	if hud != null:
		hud.hide()
	if hangar == null:
		hangar = preload("res://ui/keel_hangar.gd").new()
		hangar.name = "Hangar"
		hangar.launch.connect(_on_launch)
		hangar.back.connect(_on_hangar_back)
		add_child(hangar)
	hangar.open()


func _on_launch() -> void:
	Game.sim.stash()
	Game.mode = "sector"
	Game.write_save()
	hangar.hide()
	_enter_sector()


func _on_hangar_back() -> void:
	Game.write_save()
	hangar.hide()
	Game.mode = "menu"
	show_menu()


func _enter_sector() -> void:
	menu.hide()
	if sector == null:
		sector = preload("res://world/sector_view.gd").new()
		sector.name = "Sector"
		add_child(sector)
		hud = preload("res://ui/hud.gd").new()
		hud.name = "Hud"
		add_child(hud)
	sector.show()
	hud.show()
	if hud.has_method("reset_overlays"):
		hud.reset_overlays()
	if sector.has_method("snap"):
		sector.snap()


func _on_chart() -> void:
	if Game.sim == null:
		return
	ReachLedger.apply(Game.sim)
	if sector != null and sector.has_method("snap"):
		sector.snap()


func _on_quit() -> void:
	if OS.has_feature("web"):
		return
	get_tree().quit()


func show_menu() -> void:
	if sector != null:
		sector.hide()
	if hud != null:
		hud.hide()
	if Online.signed_in():
		menu.show_worlds()
	else:
		menu.show_root()
	menu.show()
