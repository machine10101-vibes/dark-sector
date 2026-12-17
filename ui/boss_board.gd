extends VBoxContainer

signal tracked

var rows: Array = []
var refresh_in := 0.0


func open() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	rows.clear()
	add_child(ThemeKit.label("Track a ship, turn with A/D and zoom out for combat. Right-click its wreck within %d m. Rare cores fit automatically. Unclaimed cargo stays in the wreck." % SectorSim.Motherships.LOOT_RANGE, 14, Color("cbb892")))
	var sim = Game.sim
	for boss in sim.actors:
		if not boss.has("boss_rank"):
			continue
		var rank := int(boss.boss_rank)
		var spec: Dictionary = sim.defs.system.bosses[rank - 1]
		var core: Dictionary = sim.defs.modules[spec.core]
		var effects: Array[String] = []
		for key in core.effects:
			effects.append("+%d %s" % [core.effects[key], str(key).replace("_", " ")])
		add_child(HSeparator.new())
		add_child(ThemeKit.label("%02d   %s" % [rank, boss.name], 18, Color(spec.color)))
		add_child(ThemeKit.label("%s • %s" % [spec.special, spec.hint], 14))
		var fitted := "Fitted • " if sim.player.modules.has(spec.core) else ""
		add_child(ThemeKit.label("%s%s   %s" % [fitted, core.name, "   ".join(effects)], 13, Color("a9dbcf")))
		var button := ThemeKit.button("")
		button.pressed.connect(_select.bind(boss))
		add_child(button)
		rows.append({"boss": boss, "button": button})
	_refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Game.sim == null:
		return
	refresh_in -= delta
	if refresh_in <= 0:
		_refresh()


func _cache(boss: Dictionary) -> Dictionary:
	for wreck in Game.sim.wrecks:
		if wreck.get("agent_id") == boss.id and not wreck.stripped:
			return wreck
	return {}


func _refresh() -> void:
	refresh_in = 0.25
	for row in rows:
		var boss: Dictionary = row.boss
		var button: Button = row.button
		var target: Dictionary = boss if boss.alive else _cache(boss)
		button.disabled = target.is_empty()
		if button.disabled:
			button.text = "Defeated  •  Cache recovered"
			continue
		var distance: float = Game.sim.player.pos.distance_to(target.pos)
		if boss.alive:
			button.text = "Track   •   %d m   •   %d / %d hull" % [distance, ceilf(boss.hp), boss.max_hp]
		else:
			button.text = "Track wreck   •   %d m" % distance


func _select(boss: Dictionary) -> void:
	if boss.alive:
		Game.sim.lock_actor(boss.id)
	else:
		var wreck := _cache(boss)
		if wreck.is_empty():
			return
		Game.sim.interact(wreck.pos, "inspect")
	tracked.emit()
