extends RefCounted

const AttackStyle := preload("res://world/attack_style.gd")

## The array order is the difficulty ladder, not a gate: all ten fly at once.
const LOOT_RANGE := 340.0
const WINDUP := 1.25
const LEASH := 2200.0


static func populate(sim) -> void:
	# Old logs have no motherships. Dead actors stay in the log alongside their wrecks.
	var present := {}
	for actor in sim.actors:
		present[actor.id] = true
	var roster: Array = sim.defs.system.bosses
	for i in roster.size():
		var rank := i + 1
		var id := "agent:mothership:%02d" % rank
		if present.has(id):
			continue
		var spec: Dictionary = roster[i]
		var boss: Dictionary = sim._blank_ship("mothership", spec.name, id, "npc", "mothership", rank)
		boss.home = Vector2(spec.home[0], spec.home[1])
		boss.pos = boss.home
		boss.rot = boss.home.angle() + PI
		boss.ai = {"charge": 0.0, "cooldown": 2.0, "bearing": 0.0, "cycle": 0}
		boss.fire_cd = 1.0
		sim.actors.append(boss)


static func _maneuver(boss: Dictionary, player: Dictionary, axis: Vector2, distance: float) -> Vector2:
	var side := axis.orthogonal()
	var flip := 1.0 if int(boss.ai.cycle) % 2 == 0 else -1.0
	var approach := clampf((distance - 370.0) / 160.0, -1.0, 1.0)
	match int(boss.boss_rank):
		1: return axis * approach
		2: return axis * approach + side * 0.65
		3: return axis * clampf((distance - 550.0) / 120.0, -1.0, 1.0)
		4: return axis * approach + side * flip
		5: return (boss.home - boss.pos).limit_length(160.0) / 160.0
		6: return axis * approach - side + player.vel.limit_length(160.0) / 220.0
		7: return -axis if distance < 580.0 else side * flip * 0.6
		8: return axis * 2.0 if distance > 300.0 else -axis + side * flip
		9: return axis * approach + side * flip + player.vel.limit_length(160.0) / 180.0
		_: return axis * approach + (side * 1.3 if flip > 0 else axis * 0.6 - side * 0.35)


static func step(sim, boss: Dictionary, dt: float) -> void:
	var rank := int(boss.boss_rank)
	var ai: Dictionary = boss.ai
	var delta: Vector2 = sim.player.pos - boss.pos
	var distance := delta.length()
	var axis := delta.normalized()
	var active: bool = sim.player.alive and distance < 1500.0 and sim.player.pos.distance_to(boss.home) < LEASH
	var furious: bool = boss.hp <= boss.max_hp * 0.5
	var speed := (54.0 + 7.0 * rank) * (1.25 if furious else 1.0)
	var motion: Vector2 = (boss.home - boss.pos).limit_length(speed)
	if active:
		motion = _maneuver(boss, sim.player, axis, distance).limit_length(1.0) * speed
		if ai.charge > 0.0:
			motion *= 0.2
		boss.rot = rotate_toward(boss.rot, delta.angle(), dt * (0.6 + rank * 0.09))
	boss.vel = boss.vel.move_toward(motion, dt * 120.0)
	boss.pos += boss.vel * dt
	boss.thrusting = boss.vel.length() > 5.0
	sim._pose(boss, dt, 0.0, 0.0, boss.thrusting, false)
	if not active:
		ai.charge = 0.0
		ai.cooldown = 2.0
		boss.fire_cd = 1.0
		return

	# The broadside tracks the player, but the special locks its heading at the
	# start of the warning. Only scalars go in ai, so a save can resume a charge.
	var lead: Vector2 = delta + sim.player.vel * minf(1.2, distance / 480.0) * rank * 0.085
	if ai.charge > 0.0:
		ai.charge = maxf(0.0, ai.charge - dt)
		if ai.charge <= 0.0:
			for velocity in salvo(boss):
				_launch(sim, boss, velocity, true)
			boss.fire_cd = 0.55
			ai.cycle += 1
			ai.cooldown = (6.2 - 0.32 * rank) * (0.72 if furious else 1.0)
			sim.sfx("gun")
		return
	ai.cooldown -= dt
	if ai.cooldown <= 0.0:
		ai.bearing = lead.angle() if rank >= 3 else delta.angle()
		ai.charge = WINDUP
		sim.sfx("hail")
	elif boss.fire_cd <= 0.0:
		_launch(sim, boss, lead.normalized() * (340.0 + rank * 22.0), false)
		boss.fire_cd = (1.65 - 0.1 * rank) * (0.8 if furious else 1.0)
		sim.sfx("gun")


static func _fan(out: Array[Vector2], angle: float, count: int, gap: float, speed: float) -> void:
	for i in count:
		out.append(Vector2.from_angle(angle + (i - (count - 1) * 0.5) * gap) * speed)


## Used both to draw the warning and to fire the actual pattern.
static func salvo(boss: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var angle := float(boss.ai.bearing)
	var cycle := int(boss.ai.cycle)
	match int(boss.boss_rank):
		1:
			_fan(out, angle, 3, 0.32, 310)
		2:
			_fan(out, angle, 2, 0.18, 440)
			_fan(out, angle, 2, 0.42, 270)
		3:
			_fan(out, angle, 5, 0.095, 690)
		4:
			for side in [-1, 1]:
				_fan(out, angle + side * 0.36, 4, 0.12, 460)
		5:
			_fan(out, angle, 21, TAU / 21, 390)
		6:
			for i in 4:
				_fan(out, angle + i * 0.15, 9, TAU / 9, 520 - i * 85)
		7:
			_fan(out, angle, 13, 0.16, 108)
			_fan(out, angle, 5, 0.35, 570)
		8:
			_fan(out, angle, 11, 0.12, 630)
			_fan(out, angle, 12, 0.12, 364)
		9:
			for i in 3:
				_fan(out, angle + (i + cycle) * PI / 18, 18, TAU / 18, 610 - i * 145)
		10:
			for i in 5:
				_fan(out, angle + i * 0.10, 13, TAU / 13, 620 - i * 90)
			_fan(out, angle, 7, 0.12, 780)
	return out


static func _launch(sim, boss: Dictionary, velocity: Vector2, special: bool) -> void:
	var rank := int(boss.boss_rank)
	var mine := velocity.length() < 150.0
	boss.attack_style = AttackStyle.for_boss(rank, special, velocity.length())
	sim.projectiles.append({
		"style": boss.attack_style,
		"pos": boss.pos, "vel": velocity, "team": boss.team, "agent_id": boss.id,
		"ttl": 7.0 if mine else 4.6, "damage": (5 + rank) * (1.4 if special else 1.0),
		"size": 18.0 if mine else (7.0 if special else 3.0),
	})
	boss.flash = 1.0


static func drop(sim, boss: Dictionary, wreck: Dictionary) -> void:
	var rank := int(boss.boss_rank)
	var spec: Dictionary = sim.defs.system.bosses[rank - 1]
	wreck.boss_rank = rank
	wreck.rot = boss.rot
	wreck.core = spec.core
	wreck.cargo = {"salvage_parts": 1 + floori(rank / 3.0), spec.ore: 2 + rank}
	sim.banner = "%s down • Right-click the wreck within %d m for %s and cargo." % [
		boss.name, LOOT_RANGE, sim.defs.modules[spec.core].name]
	sim.banner_t = 0.0
	sim.say(sim.banner)


static func loot(sim, wreck: Dictionary) -> String:
	var ship: Dictionary = sim.player
	if not ship.alive or wreck.stripped:
		return "empty"
	var taken: Array[String] = []
	var core := str(wreck.core)
	if core != "":
		if not ship.modules.has(core):
			ship.modules.append(core)
			var hp := int(Fit.stats(sim.defs, ship).hp_max)
			ship.hp += hp - int(ship.max_hp)
			ship.max_hp = hp
			taken.append("Fitted %s" % sim.defs.modules[core].name)
		wreck.core = ""
	var room := int(Fit.stats(sim.defs, ship).cargo_cap) - Fit.cargo_used(ship)
	for id in wreck.cargo.keys():
		if room <= 0:
			break
		var count := mini(room, int(wreck.cargo[id]))
		sim._add_cargo(id, count)
		taken.append("%d %s" % [count, sim.resource_name(id)])
		room -= count
		wreck.cargo[id] -= count
		if wreck.cargo[id] <= 0:
			wreck.cargo.erase(id)
	wreck.stripped = wreck.cargo.is_empty()
	var note := "" if wreck.stripped else " Hold full. Return for the rest."
	sim.say((", ".join(taken) + "." + note).strip_edges())
	if taken.is_empty():
		return "full"
	sim.sfx("install")
	return "ok"
