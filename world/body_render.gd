class_name BodyRender
extends RefCounted

## Shared relief maps and salvage renders, with seeded, removable ore clusters.
const DEBRIS := ["wreck_plate", "scrap", "shard"]

static func bake(node: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(node.get("seed", 1))
	var kind := str(node.get("kind", "meteor"))
	var size := float(node.get("size", 24.0))
	if kind == "derelict":
		node.visual = {"image": str(node.get("class_id", "skiff"))}
	elif kind == "wreckage":
		node.visual = {"image": DEBRIS[int(node.get("variant", 0)) % DEBRIS.size()]}
	else:
		var ore := []
		var phase := rng.randf() * TAU
		var keys: Array = node.loads.keys()
		keys.sort()
		for i in keys.size():
			var mat: String = keys[i]
			var axis := Vector2.from_angle(phase + TAU * i / keys.size())
			var stock := int(node.loads[mat])
			var clusters := mini(stock, 6)
			for j in clusters:
				var offset := axis.rotated(rng.randf_range(-0.58, 0.58)) * (0.23 + j * 0.09)
				ore.append({
					"mat": mat, "pos": offset * size, "rot": rng.randf() * TAU,
					"width": size * (0.58 if j == 0 else rng.randf_range(0.21, 0.38)),
					"threshold": float(j) * stock / clusters, "units": float(stock) / clusters,
				})
		node.visual = {"image": "rock_%d" % (int(node.seed) % 6), "ore": ore}


static func aim_pose(sim) -> Dictionary:
	var ship: Dictionary = sim.player
	var housing := housing(sim, ship)
	var aim := Vector2(float(sim.gather.get("aim_x", 1.0)), float(sim.gather.get("aim_y", 0.0)))
	if aim.length() < 0.001:
		aim = Vector2.from_angle(float(ship.rot))
	else:
		aim = aim.normalized()
	var extend := float(sim.gather.get("extend", 0.0))
	var kick := float(sim.gather.get("flash", 0.0)) * 10.0
	var muzzle := housing + aim * (10.0 + extend * 28.0 - kick)
	var active := bool(sim.gather.get("active", false))
	var impact := muzzle + aim * 40.0
	var material := "iron"
	var node := {}
	if active:
		node = PlasmaHarvest.by_id(sim, str(sim.gather.get("target", "")))
		if not node.is_empty():
			var next := PlasmaHarvest.next_yield(node)
			material = next if next != "" else str(node.material)
			var to_ship: Vector2 = ship.pos - node.pos
			if to_ship.length() > 0.01:
				impact = node.pos + to_ship.normalized() * float(node.size) * 0.72
			else:
				impact = node.pos
	return {
		"housing": housing,
		"muzzle": muzzle,
		"aim": aim,
		"extend": extend,
		"impact": impact,
		"active": active,
		"material": material,
		"node": node,
	}


static func housing(sim, ship: Dictionary) -> Vector2:
	var forward := Vector2.from_angle(float(ship.rot))
	var side := forward.orthogonal()
	var reach := float(Fit.stats(sim.defs, ship).hit_radius) * 0.55
	return ship.pos + side * reach + forward * 8.0
