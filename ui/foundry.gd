extends Control

signal selection_changed
signal close_requested
signal outfit_requested

const SIZE := Vector2(548, 410)
const PALE := Color("ecf8ff")
const ICE := Color("67dff8")
const QUIET := Color("98b8d1")
const GOLD := Color("ffc478")
const MINT := Color("60f2c7")
const KINDS := ["module", "craft", "refine"]
const PAGES := ["recipes", "craft_recipes", "synthetics"]
const LABELS := ["Upgrades", "Fleet", "Refine"]
var kind := "module"
var recipe := {}
var bill := {}
var tabs := []
var action: Button
var reason := ""
var detail := ""
var title := ""
var portrait: Texture2D
var selected := {}
var index := 0
var count := 0
var last_result := ""
var unit := 1.


func _button(label: String, rect: Rect2, callback: Callable, bright := false) -> Button:
	var button := ThemeKit.primary(label) if bright else ThemeKit.button(label)
	button.add_theme_font_size_override("font_size", 17)
	button.clip_text = true
	button.set_meta("frame", rect)
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(callback)
	add_child(button)
	return button


func _ready() -> void:
	custom_minimum_size = SIZE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_button("Close", Rect2(461, 0, 87, 38), close_requested.emit)
	for i in KINDS.size():
		tabs.append(_button(LABELS[i], Rect2(i * 138, 47, 133, 39), _page.bind(KINDS[i])))
	_button("Outfit", Rect2(414, 47, 134, 39), outfit_requested.emit)
	_button("<", Rect2(0, 98, 50, 42), _step.bind(-1))
	_button(">", Rect2(498, 98, 50, 42), _step.bind(1))
	action = _button("", Rect2(0, 364, 548, 46), _start, true)


# Draw glyphs in canvas pixels instead of magnifying a low resolution font.
func sharpen(k: float) -> void:
	unit = k
	for button in get_children():
		var rect: Rect2 = button.get_meta("frame")
		button.add_theme_font_size_override("font_size", roundi(17 * k))
		button.scale = Vector2.ONE / k
		button.size = (rect.size * k).round()
	queue_redraw()


func open() -> void:
	selected.clear()
	var sim = Game.sim
	var job: Dictionary = sim.works
	if sim.discovery.get("until",0.) > sim.time:
		var key := str(sim.discovery.key)
		selected.craft = key + "_wing"
		choose("module", key + "_relic")
	elif job.active and job.kind in KINDS:
		choose(job.kind, job.id)
	elif sim.gather.has("drawing"):
		var drawing: Dictionary = sim.gather.drawing
		choose("module" if drawing.has("module") else ("craft" if drawing.has("craft") else "refine"), drawing.id)
	else:
		choose("module", "coil_cannon")


func _page(page: String) -> void:
	choose(page, selected.get(page, "fighter" if page == "craft" else ""))


func _step(delta: int) -> void:
	var rows: Array = Game.sim.defs.harvest[PAGES[KINDS.find(kind)]]
	choose(kind, rows[posmod(index + delta, rows.size())].id)


func choose(page: String, id: String) -> void:
	kind = page
	var rows: Array = Game.sim.defs.harvest[PAGES[KINDS.find(kind)]]
	count = rows.size()
	index = maxi(0, rows.find_custom(func(r): return r.id == id))
	recipe = rows[index]
	selected[page] = recipe.id
	last_result = ""
	portrait = Silhouette.portrait(recipe.craft) if kind == "craft" else null
	for i in tabs.size():
		var current: bool = KINDS[i] == page
		tabs[i].add_theme_color_override("font_color", ICE if current else QUIET)
		var skin := ThemeKit.slot(ICE if current else Color("26475c"))
		skin.set_content_margin_all(4)
		tabs[i].add_theme_stylebox_override("normal", skin)
	refresh()
	selection_changed.emit()


func _start() -> void:
	if Game.paused or not Game.sim.player.alive:
		return
	refresh()
	if action.disabled:
		return
	var sim = Game.sim
	if not bill.need.is_empty():
		var status := PlasmaHarvest.source(sim, recipe)
		if status in ["ok", "marked"]:
			close_requested.emit()
			return
		last_result = "Hold full" if status == "full" else "No deposits left. Try the Spindle."
	else:
		var error := ""
		match kind:
			"module": error = PlasmaHarvest.fabricate(sim, recipe.id)
			"craft": error = PlasmaHarvest.start_craft(sim, recipe.id)
			"refine": error = PlasmaHarvest.start_refine(sim, recipe.id)
		if error == "":
			sim.gather.erase("drawing")
		last_result = "" if error == "" else "Build unavailable"
	refresh()


func refresh() -> void:
	if recipe.is_empty() or not visible:
		return
	var sim = Game.sim
	var ship: Dictionary = sim.player
	var job: Dictionary = sim.works
	bill = PlasmaHarvest.plan(sim, recipe)
	reason = ""
	var verb := ""
	match kind:
		"module":
			var mod: Dictionary = sim.defs.modules[recipe.module]
			title = mod.name
			verb = "Forge and fit"
			var stats := Fit.stats(sim.defs, ship)
			var preview := ship.duplicate()
			preview.modules = ship.modules.duplicate()
			if mod.id in ship.modules:
				reason = "Already fitted"
			else:
				preview.modules.append(mod.id)
			var after := Fit.stats(sim.defs, preview)
			if reason == "" and not mod.slot in Fit.free_slots(sim.defs, ship):
				reason = mod.slot + " slot occupied"
			if reason == "" and Fit.restored_stats(sim.defs,preview).power_spare < -.01:
				reason = "Insufficient power"
			var effects: Dictionary = mod.effects
			var parts := PackedStringArray()
			for key in effects:
				if key in ["power_draw", "mass", "radius", "signature", "turn"]:
					continue
				parts.append("%s +%s" % [str(key).replace("gun_damage","damage").capitalize(), str(int(effects[key])) if float(effects[key]) == int(effects[key]) else str(effects[key])])
			if recipe.id == "rust_relic":
				parts.append("Mining +50%")
			detail = "    ".join(parts) + "    Power %d to %d" % [stats.power_spare, after.power_spare]
		"craft":
			var spec: Dictionary = sim.defs.craft[recipe.craft]
			var elite := recipe.has("print")
			title = recipe.get("name", spec.name)
			var room := PlasmaHarvest.hangar_free(sim)
			verb = "Rebuild" if not PlasmaHarvest.lost_craft(sim, recipe.id).is_empty() else "Build"
			if room <= 0:
				reason = "Hangar full"
			detail = "%d hull    %d m/s    %d free berths" % [spec.hp + (12 if elite else 0), roundi(spec.speed * (1.15 if elite else 1.)), room]
			if spec.has("gun"):
				detail += "    %d damage" % [spec.gun.damage + (2 if elite else 0)]
		"refine":
			title = sim.resource_name(recipe.id)
			verb = "Refine"
			detail = "One unit to cargo    /    Hold %d of %d" % [Fit.cargo_used(ship), Fit.stats(sim.defs, ship).cargo_cap]
	if not PlasmaHarvest.unlocked(sim, recipe):
		reason = "Defeat " + PlasmaHarvest.SOURCES[recipe.print]
	if job.active:
		reason = "Hold full" if job.waiting else "Bay busy"
		if job.kind == kind and job.id == recipe.id:
			bill.cost = job.cost
			bill.seconds = job.seconds
			reason = "In progress" if not job.waiting else "Hold full"
	action.disabled = reason != "" or not ship.alive
	if job.active:
		action.text = "%s    /    %.1f s left" % [reason, maxf(0., job.seconds - job.progress)]
	elif reason != "":
		action.text = reason
	elif not bill.need.is_empty():
		var names := PackedStringArray()
		for id in bill.need:
			names.append(sim.resource_name(id))
		action.text = "Find ore    /    " + (", ".join(names) if names.size() <= 3 else "%d missing materials" % names.size())
	else:
		action.text = ("Refine + " if bill.pours > 0 else "") + verb + "    /    " + ("Instant" if bill.seconds <= 0.05 else "%.1f s" % bill.seconds)
	queue_redraw()


func _text(x: int, y: int, value: String, px: int, ink: Color, width := -1, align := HORIZONTAL_ALIGNMENT_LEFT, display := false) -> void:
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_string(ThemeKit.DISPLAY if display else ThemeKit.CONSOLE, (Vector2(x,y)*unit).round(), value, align, roundi(width * unit) if width >= 0 else -1, roundi(px*unit), ink)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if recipe.is_empty():
		return
	var sim = Game.sim
	var job: Dictionary = sim.works
	var making: bool = job.active and job.id == recipe.id and job.kind == kind
	var rare := recipe.has("print")
	var accent := GOLD if rare else ICE
	draw_rect(Rect2(-16,-14,580,438), Color("06111ef9"))
	_text(0, 26, "SHIPYARD", 21, PALE, -1, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(193, 25, "HOLD   %d / %d      •      %d SCRIP" % [Fit.cargo_used(sim.player), Fit.stats(sim.defs,sim.player).cargo_cap, sim.player.scrip], 15, QUIET)
	draw_rect(Rect2(138 * KINDS.find(kind), 86, 133, 3), ICE)
	_text(65, 127, title.to_upper(), 21, accent, 342, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(397, 126, "%02d  /  %02d" % [index + 1, count], 16, QUIET, 85, HORIZONTAL_ALIGNMENT_RIGHT)
	var frame := Rect2(0, 151, 296, 161)
	Silhouette.drafting_grid(self, frame, 23)
	if kind == "craft":
		var extent := portrait.get_size()
		extent *= minf(285. / extent.x, 143. / extent.y)
		draw_texture_rect(portrait, Rect2(frame.get_center() - extent * .5, extent), false)
	elif kind == "module":
		var mod: Dictionary = sim.defs.modules[recipe.module]
		var parts := Silhouette.shapes_of(sim.defs, sim.player.modules)
		if mod.shape != "":
			for id in sim.player.modules:
				if sim.defs.modules[id].slot == mod.slot:
					parts.erase(sim.defs.modules[id].shape)
			parts.append(mod.shape)
		Silhouette.preview(self, sim.player.class_id, parts, 1., Vector2.ZERO, frame.grow(-12), mod.shape)
	else:
		draw_texture_rect(SectorArt.texture(recipe.id), Rect2(78,157,140,140), false)
	Silhouette.corners(self, frame, accent, 13)
	var tag := ""
	if rare:
		tag = "RARE   /   " + str(PlasmaHarvest.SOURCES[recipe.print]).to_upper()
	elif kind == "module":
		tag = str(sim.defs.modules[recipe.module].slot).to_upper() + "   /   PERMANENT"
	elif kind == "craft":
		tag = {"fighter":"ESCORT","picket":"MISSILE DEFENSE","maul":"TORPEDO BOAT","mender":"REPAIR","prospector":"MINING","pathfinder":"SURVEY"}[recipe.craft]
	else:
		tag = "REFINERY"
	draw_rect(Rect2(0,292,296,21),Color("051321eb"))
	_text(10,308,tag,14,accent)
	_text(314,166,"RESERVED" if making else "MATERIALS",14,QUIET)
	_text(415,166,"%.1f s" % bill.seconds if bill.seconds > .05 else "Instant",15,ICE,128,HORIZONTAL_ALIGNMENT_RIGHT)
	var row := 0
	var pitch := mini(42, 140 / maxi(bill.cost.size(), 1))
	for id in bill.cost:
		var y := 174 + row * pitch
		var have := int(sim.player.cargo.get(id, 0))
		var total := int(bill.cost[id])
		var color := MINT if making or have >= total else GOLD
		draw_rect(Rect2(313,y,235,pitch-3),Color("0c2334"))
		draw_rect(Rect2(313,y,2,pitch-3),color)
		var dim := mini(35, pitch - 4)
		draw_texture_rect(SectorArt.texture(id), Rect2(320,y,dim,dim), false)
		_text(360,y + pitch / 2 + 4,sim.resource_name(id),16,PALE)
		_text(468,y + pitch / 2 + 4,"× %d" % total if making else "%d / %d" % [have,total],16,color,70,HORIZONTAL_ALIGNMENT_RIGHT)
		row += 1
	draw_rect(Rect2(0,321,548,34),Color("0c2334"))
	_text(0,344,detail if last_result == "" else last_result,16,PALE,548,HORIZONTAL_ALIGNMENT_CENTER)
	if job.active:
		draw_rect(Rect2(0,357,548 * clampf(job.progress / job.seconds, 0., 1.),4),MINT)
