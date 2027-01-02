extends Node

const MAX_ZOOM := 5.0
const MIN_ZOOM := 0.002

var defs: Dictionary = {}
var sim: SectorSim
var mode := "menu"
var paused := false
var duel := false
var combat := false
var zoom := 0.9
## "classic" is the published orbit, chase and tactical rig. "free" is a drag-to-orbit view that zooms out over the Reach.
var view := "classic"
## Touch helm. Keyboard flight is merged with this in the sector view.
var helm := {"thrust": 0.0, "retro": 0.0, "rot": 0.0, "strafe": 0.0, "fire": false, "brake": 0.0}
## One-shot helm and wing orders from the keys and the strip, read by the next frame.
var orders := {}
var _cloud_clock := 0.0
var _log_ship := ""


func _ready() -> void:
	defs = {
		"ships": Serde.load_json("res://data/ships.json"),
		"modules": Serde.load_json("res://data/modules.json"),
		"craft": Serde.load_json("res://data/craft.json"),
		"system": Serde.load_json("res://data/system.json"),
		"factions": Serde.load_json("res://data/factions.json"),
		"quests": Serde.load_json("res://data/quests.json"),
		"claim": Serde.load_json("res://data/claim.json"),
		"harvest": Serde.load_json("res://data/harvest.json"),
	}


func save_path() -> String:
	if _log_ship != "":
		return "user://dark_sector_%s.json" % _log_ship.validate_filename()
	return "user://dark_sector_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(save_path())


func _reset_flight(ship_id: String) -> void:
	duel = false
	combat = false
	orders.clear()
	for key in helm:
		helm[key] = false if key == "fire" else 0.
	_cloud_clock = 0.
	_log_ship = ship_id


func begin_new(class_id: String) -> void:
	_reset_flight(Online.mothership_id if Online.in_world() else "")
	sim = SectorSim.new(defs)
	sim.new_game(class_id)
	zoom = 0.9
	view = "classic"
	paused = false
	mode = "sector"


## A disposable fight in open space, away from the campaign's stations and traffic.
func begin_duel(settings := {}) -> void:
	begin_new("kestrel")
	duel = true
	combat = true
	sim.nodes.clear()
	sim.craft.clear()
	sim.player.pos = Vector2(42000, -42000)
	sim.trial = settings.duplicate()
	var kind := str(settings.get("ship", "skiff"))
	var title := "Violet Fang" if settings.is_empty() else kind.capitalize() + " Mk II"
	var rival := sim._blank_ship(kind, title, "agent:red_keel:0", "npc", "red_keel")
	rival.boss = true
	rival.ai = {"duel": true, "enraged": true, "phase": 0.0}
	if settings.is_empty():
		rival.max_hp = 144
	else:
		# The range loans an extra mount. No campaign inventory is read.
		var module_id := str(settings.fit)
		if module_id != "":
			if not sim.player.yard.has(module_id):
				sim.player.yard.append(module_id)
			if defs.modules[module_id].slot == "Weapon":
				sim.player.slots.append("Weapon")
			Fit.try_install(defs,sim.player,module_id)
		rival.plating = settings.kit
		rival.pin = settings.aim
		rival.paint = settings.paint
		rival.screen = 0.
		rival.max_screen = 0.
	rival.hp = rival.max_hp
	rival.home = sim.player.pos
	var offset := Vector2(194,-124)
	if settings.has("range_m"):
		offset = offset.normalized()*clampf(settings.range_m,120.,360.)
	rival.pos = rival.home + offset
	sim.player.rot = (rival.pos - sim.player.pos).angle()
	rival.rot = sim.player.rot + PI - float(settings.get("bearing",0.))
	rival.fire_cd = 2.4
	sim.actors = [rival]
	sim.lock_actor(rival.id)


## The same disposable ground as the duel, with a wing and five waves.
func begin_gauntlet(class_id := "kestrel") -> void:
	begin_new(class_id)
	duel = true
	combat = true
	sim.player.pos = Vector2(42000, -42000)
	Gauntlet.begin(sim)


## True once a disposable fight has a result.
func fight_over() -> bool:
	if not duel or sim == null:
		return false
	if not sim.gauntlet.is_empty():
		return Gauntlet.over(sim)
	return not bool(sim.player.alive) or not bool(sim.actors[0].alive)


func snapshot() -> Dictionary:
	var data: Dictionary = sim.to_dict()
	data["camera_zoom"] = zoom
	data["camera_view"] = view
	return data


func cloud_save() -> void:
	if duel or sim == null or not sim.player.alive or not Online.in_world() or _log_ship != Online.mothership_id:
		return
	Online.push_save(snapshot())


func write_save() -> String:
	if duel:
		return "Duels do not change the campaign log."
	if sim == null:
		return "Nothing to write."
	if not sim.player.alive:
		return "The last flight checkpoint was preserved."
	var data := snapshot()
	if Online.in_world() and _log_ship == Online.mothership_id:
		Online.push_save(data)
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	if file == null:
		return "The slate would not take the log."
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	sim.say("Log written.")
	sim.sfx("save")
	return "Log written."


func _process(delta: float) -> void:
	if duel or sim == null or mode == "menu" or not Online.in_world():
		return
	_cloud_clock += delta
	var hurry: bool = float(sim.player.get("hurt_cd", 0.0)) > 0.0
	if _cloud_clock >= (4.0 if hurry else 12.0):
		_cloud_clock = 0.0
		cloud_save()


func _ship_record(row: Variant) -> bool:
	return row is Dictionary and row.has_all(["class_id", "pos", "vel", "hp", "max_hp", "rot", "alive"]) and row.get("cargo") is Dictionary


func _check_log(data: Dictionary) -> String:
	if int(data.get("version", 0)) != 1:
		return "This log needs a different game version."
	for key in ["player", "scans", "deposits", "heat", "memory", "quest_flags", "claim"]:
		if not data.get(key) is Dictionary:
			return "The ship log is incomplete."
	if not data.has("galaxy_seed") or not data.has("time") or not data.get("actors") is Array or not data.get("craft") is Array:
		return "The ship log is incomplete."
	if not _ship_record(data.player) or not data.player.get("modules") is Array:
		return "The ship log is incomplete."
	for actor in data.actors:
		if not _ship_record(actor):
			return "The flight log is incomplete."
	for craft in data.craft:
		if not craft is Dictionary or not craft.has_all(["pos", "vel", "hp", "rot", "battery"]):
			return "The craft log is incomplete."
	if not data.get("berths", []) is Array:
		return "The hangar log is incomplete."
	for berth in data.get("berths", []):
		if not berth is Dictionary or not berth.has("class_id") or not _ship_record(berth.get("ship")):
			return "The hangar log is incomplete."
	if not defs.ships.has(data.player.get("class_id", "")):
		return "This log has an unknown ship."
	return ""


func load_online(data: Dictionary, class_id: String) -> String:
	if data.is_empty():
		begin_new(class_id)
		return ""
	return _restore_log(data, Online.mothership_id if Online.in_world() else "")


func try_load() -> String:
	if duel:
		return "Return to the campaign to load a checkpoint."
	if not has_save():
		return "No log on the slate."
	var file := FileAccess.open(save_path(), FileAccess.READ)
	if file == null:
		return "The log would not open."
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return "The log did not parse."
	return _restore_log(data, _log_ship)


func _restore_log(data: Dictionary, ship_id: String) -> String:
	var problem := _check_log(data)
	if problem != "":
		return problem
	_reset_flight(ship_id)
	sim = SectorSim.new(defs)
	sim.from_dict(data)
	zoom = clampf(float(data.get("camera_zoom", 0.9)), MIN_ZOOM, MAX_ZOOM)
	view = "free" if str(data.get("camera_view", "classic")) == "free" else "classic"
	paused = false
	mode = "berth"
	return ""


func abandon() -> void:
	paused = false
	if Online.in_world() and sim != null and not duel:
		write_save()
		Online.leave_world()
	if duel:
		sim = null
	duel = false
	combat = false
	mode = "menu"
