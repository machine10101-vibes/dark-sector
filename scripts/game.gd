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
	return "user://dark_sector_save.json"


func has_save() -> bool:
	return FileAccess.file_exists(save_path())


func begin_new(class_id: String) -> void:
	duel = false
	combat = false
	orders = {}
	helm.brake = 0.0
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
	rival.pos = rival.home + Vector2(194, -124)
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
	if duel or sim == null:
		return
	if not Online.signed_in() or Online.mothership_id == "":
		return
	Online.push_save(snapshot())


func write_save() -> String:
	if duel:
		return "Duels do not change the campaign log."
	if sim == null:
		return "Nothing to write."
	var data := snapshot()
	var file := FileAccess.open(save_path(), FileAccess.WRITE)
	if file == null:
		return "The slate would not take the log."
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	cloud_save()
	sim.say("Log written.")
	sim.sfx("save")
	return "Log written."


func _process(delta: float) -> void:
	if duel or sim == null or not Online.in_world():
		return
	_cloud_clock += delta
	var hurry: bool = float(sim.player.get("hurt_cd", 0.0)) > 0.0
	if _cloud_clock >= (4.0 if hurry else 12.0):
		_cloud_clock = 0.0
		cloud_save()


func load_online(data: Dictionary, class_id: String) -> String:
	if data.is_empty():
		begin_new(class_id)
		return ""
	if int(data.get("version", 0)) != 1:
		return "That mothership log is from another keel."
	duel = false
	combat = false
	sim = SectorSim.new(defs)
	sim.from_dict(data)
	zoom = clampf(float(data.get("camera_zoom", 0.9)), MIN_ZOOM, MAX_ZOOM)
	view = "free" if str(data.get("camera_view", "classic")) == "free" else "classic"
	paused = false
	mode = "berth"
	return ""


func try_load() -> String:
	if not has_save():
		return "No log on the slate."
	var file := FileAccess.open(save_path(), FileAccess.READ)
	if file == null:
		return "The log would not open."
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return "The log did not parse."
	if int(data.get("version", 0)) != 1:
		return "That log is from another keel."
	duel = false
	combat = false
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
