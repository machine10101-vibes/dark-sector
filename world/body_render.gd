class_name BodyRender
extends RefCounted

## Shared relief maps and salvage renders, with seeded, removable ore clusters.
const DEBRIS := ["wreck_plate", "scrap", "shard"]

const STONE := {
	"albedo": "3c3834",
	"deep": "161412",
	"vein": "2a2622",
	"spec": "8a8278",
	"patina": "2e2a26",
	"gloss": 0.08,
}


static func bake(node: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(node.get("seed", 1))
	var kind := str(node.get("kind", "meteor"))
	var size := float(node.get("size", 24.0))
	if kind == "derelict":
		node.visual = _bake_derelict(rng, size)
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


static func draw_node(ci: CanvasItem, sim, node: Dictionary, view: Rect2, zoom: float) -> void:
	var pos: Vector2 = node.pos
	var size := float(node.size)
	if not view.grow(size * 4.0 + 80.0).has_point(pos):
		return
	if node.get("visual") == null:
		bake(node)
	var gathering := bool(sim.gather.get("active", false)) and str(sim.gather.get("target", "")) == str(node.id)
	var shake := Vector2.ZERO
	if gathering:
		var mag := 0.7 + float(sim.gather.progress) * 2.4 + float(sim.gather.flash) * 3.0
		shake = Vector2(sin(sim.time * 48.0), cos(sim.time * 39.0)) * mag
	var origin := pos + shake
	var rot: float = float(node.rot) + float(sim.time) * float(node.spin)
	var spent := PlasmaHarvest.remaining(node) <= 0
	var material := str(node.material) if spent else PlasmaHarvest.next_yield(node)
	var mat := PlasmaHarvest.material_of(sim, material)
	if size * zoom < 6.2:
		_draw_simple(ci, origin, size, mat, spent, sim, node, material)
		return
	if node.kind == "derelict":
		_draw_derelict(ci, sim, node, origin, rot, spent, gathering)
	else:
		var tint := Color("5a5360") if spent else Color.WHITE
		if node.kind == "wreckage":
			SectorArt.sprite(ci, node.visual.image, origin, size * 2.1, rot, tint)
		else:
			SectorArt.sprite(ci, node.visual.image, origin, size * 2.5, rot, tint)
			for cluster in node.visual.ore:
				var count := float(node.loads.get(cluster.mat, 0))
				if count <= cluster.threshold:
					continue
				var width: float = cluster.width * sqrt(minf(1, (count - cluster.threshold) / cluster.units))
				var point: Vector2 = origin + cluster.pos.rotated(rot)
				var shadow := Vector2(0.07, 0.06).rotated(rot) * width
				SectorArt.sprite(ci, cluster.mat, point + shadow, width * 1.08, rot + cluster.rot, Color("0b081199"))
				var shade := clampf(0.86 - (cluster.pos.x + cluster.pos.y) * 0.35 / size, 0.55, 1)
				SectorArt.sprite(ci, cluster.mat, point, width, rot + cluster.rot, Color(shade, shade, shade))
			if size * zoom > 32:
				for i in 3:
					var angle := rot * 2 + i * 2.4
					var p := origin + Vector2.from_angle(angle) * size * (1.15 + i * 0.13)
					SectorArt.sprite(ci, node.visual.image, p, size * (0.23 - i * 0.056), angle, tint)
		if gathering:
			_draw_kerf(ci, sim, origin, size, mat)
	_draw_mark(ci, sim, node, pos, size, mat, gathering)


static func draw_matter(ci: CanvasItem, sim) -> void:
	if sim.player == null or not bool(sim.player.get("alive", false)):
		return
	var pose := aim_pose(sim)
	if float(pose.extend) > 0.02:
		_draw_tool(ci, sim, pose)
	if float(pose.extend) < 0.08 or not bool(pose.active):
		return
	var a: Vector2 = pose.muzzle
	var b: Vector2 = pose.impact
	var pts := _curve(a, b, float(sim.time), float(pose.extend))
	var extend := float(pose.extend)
	_strip(ci, pts, 7.5 * extend, Color(0.25, 0.55, 1.0, 0.22))
	_strip(ci, pts, 3.4 * extend, Color(0.55, 0.88, 1.0, 0.55))
	_strip(ci, pts, 1.35 * extend, Color(0.96, 0.98, 1.0, 0.95))
	_draw_chunks(ci, sim, pose)


static func draw_beam(ci: CanvasItem, sim) -> void:
	if sim.player == null or not bool(sim.player.get("alive", false)):
		return
	var pose := aim_pose(sim)
	if float(pose.extend) < 0.05:
		return
	_draw_tool_glow(ci, pose)
	if not bool(pose.active):
		return
	var a: Vector2 = pose.muzzle
	var b: Vector2 = pose.impact
	var pts := _curve(a, b, sim.time, float(pose.extend))
	var flicker := 0.82 + 0.18 * sin(sim.time * 54.0)
	var extend := float(pose.extend) * flicker
	_strip(ci, pts, 16.0 * extend, Color(0.45, 0.18, 0.95, 0.09))
	_strip(ci, pts, 9.0 * extend, Color(0.2, 0.55, 1.0, 0.12))
	_strip(ci, pts, 4.2 * extend, Color(0.55, 0.9, 1.0, 0.22))
	_strip(ci, pts, 1.6 * extend, Color(0.9, 0.97, 1.0, 0.45))
	var mat := PlasmaHarvest.material_of(sim, str(pose.material))
	var vein := Color(str(mat.get("vein", "d7e6c8")))
	for i in 9:
		var t := fposmod(sim.time * 1.65 + float(i) / 9.0, 1.0)
		var p := _sample(pts, t)
		var rad := (1.2 + sin(t * PI) * 2.4) * extend
		ci.draw_circle(p, rad, Color(0.75, 0.95, 1.0, 0.28))
	for i in 7:
		var life := fposmod(sim.time * 2.4 + float(i) * 0.17, 1.0)
		var ang: float = float(i) * 2.39996 + float(sim.time) * 1.3
		var spark := b + Vector2.from_angle(ang) * (4.0 + life * 26.0)
		ci.draw_line(b, spark, Color(vein.r, vein.g, vein.b, (1.0 - life) * 0.65), 1.4, true)
		ci.draw_circle(spark, 1.6, Color(1.0, 0.95, 0.85, (1.0 - life) * 0.5))
	var bloom := 10.0 + float(sim.gather.progress) * 14.0 + float(sim.gather.flash) * 18.0
	ci.draw_circle(b, bloom, Color(1.0, 0.86, 0.55, 0.22))
	ci.draw_circle(b, bloom * 0.45, Color(1.0, 0.97, 0.9, 0.38))
	ci.draw_circle(a, 7.0 * extend, Color(0.7, 0.92, 1.0, 0.4))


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


static func _draw_derelict(ci: CanvasItem, sim, node: Dictionary, origin: Vector2, rot: float, spent: bool, gathering: bool) -> void:
	var class_id := str(node.get("class_id", "skiff"))
	if not sim.defs.ships.has(class_id):
		class_id = "skiff"
	var size := float(node.size)
	var to_star := _to_star(origin)
	ci.draw_circle(origin - to_star * 8.0, size * 0.85, Color(0, 0, 0, 0.34))
	var tint := Color("534c47") if spent else Color("ae9e93")
	var scale := size / 34.0
	Silhouette.draw(ci, origin, rot, class_id, [], scale, 0.18 if not spent else 0.05, false, tint)
	var visual: Dictionary = node.visual
	var xf := Transform2D(rot, origin)
	for scar in visual.scars:
		ci.draw_line(xf * scar.a, xf * scar.b, Color(0.05, 0.02, 0.01, 0.9), 1.8, true)
	for i in visual.plates.size():
		var debris: Vector2 = origin + visual.plates[i].rotated(sim.time * 0.4)
		SectorArt.sprite(ci, DEBRIS[i], debris, size * 0.38, rot * (i + 1), tint)
	var blink := sin(sim.time * 3.2 + float(node.seed % 7)) > 0.35
	if blink and not spent:
		var lamp: Vector2 = xf * Vector2(size * 0.2, 0)
		ci.draw_circle(lamp, 2.4, Color("c4512c"))
	if gathering:
		_draw_kerf(ci, sim, origin, size * 0.72, PlasmaHarvest.material_of(sim, "wreck_plate"))


static func _draw_simple(ci: CanvasItem, origin: Vector2, size: float, mat: Dictionary, spent: bool, sim, node: Dictionary, primary: String) -> void:
	var to_star := _to_star(origin)
	var stone: Dictionary = STONE
	ci.draw_circle(origin - to_star * size * 0.12, size * 0.5, Color(0, 0, 0, 0.28))
	ci.draw_circle(origin, size * 0.46, _shade(stone, 0.26, 0.0, spent))
	ci.draw_circle(origin + to_star * size * 0.14, size * 0.2, _shade(stone, 0.62, 0.0, spent))
	if spent or mat.is_empty():
		return
	var left := PlasmaHarvest.remaining(node)
	if left <= 0:
		return
	var cap := clampf(0.22 + float(left) * 0.04, 0.22, 0.62) * size
	ci.draw_circle(origin + to_star * size * 0.08, cap * 0.62, _ore_color(mat, 0.82, 0.35))
	for key in node.get("loads", {}).keys():
		if str(key) == primary or int(node.loads[key]) <= 0:
			continue
		var extra := PlasmaHarvest.material_of(sim, str(key))
		if extra.is_empty():
			continue
		var dot := clampf(0.08 + float(node.loads[key]) * 0.03, 0.08, 0.28) * size
		ci.draw_circle(origin - to_star * size * 0.12, dot, _ore_color(extra, 0.75, 0.3))
		break


static func _draw_mark(ci: CanvasItem, sim, node: Dictionary, pos: Vector2, size: float, mat: Dictionary, gathering: bool) -> void:
	var aimed := str(node.id) == str(sim.aim_id)
	if not aimed and not gathering:
		return
	var col := Color(str(mat.get("vein", "e6d7bf"))) if not mat.is_empty() else Color("e6d7bf")
	ci.draw_arc(pos, size + 10.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.85), 1.4, true)
	if gathering:
		var progress := clampf(float(sim.gather.progress), 0.0, 1.0)
		ci.draw_arc(pos, size + 16.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 28, Color("f7fbff"), 2.1, true)


static func _draw_kerf(ci: CanvasItem, sim, origin: Vector2, size: float, mat: Dictionary) -> void:
	var pose := aim_pose(sim)
	var impact: Vector2 = pose.impact
	var into := (origin - impact).normalized()
	if into.length() < 0.5:
		into = Vector2.RIGHT
	var side := into.orthogonal()
	var depth := (4.0 + float(sim.gather.progress) * size * 0.45) 
	var cut := PackedVector2Array([
		impact + side * 3.2,
		impact - side * 3.2,
		impact + into * depth,
	])
	ci.draw_colored_polygon(cut, Color(0.05, 0.02, 0.01, 0.88))
	var hot := Color("fff1d2").lerp(Color(str(mat.get("vein", "ffb060"))), 0.35)
	ci.draw_circle(impact, 3.2 + float(sim.gather.progress) * 5.0, hot)
	ci.draw_circle(impact, 1.6, Color("ffffff"))
	for i in 3:
		var crack := impact + into.rotated((float(i) - 1.0) * 0.45) * (depth * 0.8 + float(i) * 2.0)
		ci.draw_line(impact, crack, Color(hot.r, hot.g, hot.b, 0.75), 1.2, true)


static func _draw_chunks(ci: CanvasItem, sim, pose: Dictionary) -> void:
	var mat := PlasmaHarvest.material_of(sim, str(pose.material))
	var vein := Color(str(mat.get("vein", "e6d7bf"))) if not mat.is_empty() else Color("e6d7bf")
	var impact: Vector2 = pose.impact
	var muzzle: Vector2 = pose.muzzle
	var away := (impact - muzzle).normalized()
	if away.length() < 0.5:
		away = Vector2.RIGHT
	var side := away.orthogonal()
	for i in 5:
		var life := fposmod(sim.time * 0.85 + float(i) * 0.19, 1.0)
		var lateral := sin(float(i) * 1.7) * 10.0
		var p: Vector2
		if life < 0.32:
			var out_t := life / 0.32
			p = impact + away * (out_t * 16.0) + side * lateral * out_t
		else:
			var in_t := (life - 0.32) / 0.68
			var start := impact + away * 16.0 + side * lateral
			p = start.lerp(muzzle, in_t * in_t)
		SectorArt.sprite(ci, pose.material, p, 5.6, life * TAU + i)
	if float(sim.gather.flash) > 0.0:
		var t := 1.0 - clampf(float(sim.gather.flash) / 0.45, 0.0, 1.0)
		var chunk := impact.lerp(muzzle, t)
		ci.draw_circle(chunk, 4.5 * (1.0 - t * 0.65), vein)


static func _draw_tool(ci: CanvasItem, sim, pose: Dictionary) -> void:
	var housing: Vector2 = pose.housing
	var aim: Vector2 = pose.aim
	var side := aim.orthogonal()
	var extend := float(pose.extend)
	var base := PackedVector2Array([
		housing - aim * 6.0 + side * 5.0,
		housing - aim * 6.0 - side * 5.0,
		housing + aim * 4.0 - side * 3.6,
		housing + aim * 4.0 + side * 3.6,
	])
	ci.draw_colored_polygon(base, Color("2c3138"))
	ci.draw_polyline(PackedVector2Array([base[0], base[1], base[2], base[3], base[0]]), Color("9aa4b0"), 1.2, true)
	var length := 8.0 + extend * 26.0
	var barrel := PackedVector2Array([
		housing + side * 2.4,
		housing - side * 2.4,
		housing + aim * length - side * 1.5,
		housing + aim * length + side * 1.5,
	])
	ci.draw_colored_polygon(barrel, Color("3e4650").lerp(Color("8fd0e0"), extend * 0.45))
	for i in 3:
		var ring_t := 0.28 + float(i) * 0.22
		var ring := housing + aim * length * ring_t
		ci.draw_circle(ring, 3.1, Color("6a3a28").lerp(Color("e7b15a"), extend))
	var aperture: Vector2 = pose.muzzle
	ci.draw_circle(aperture, 2.6 + extend * 1.4, Color("d7f6ff"))
	ci.draw_circle(aperture, 1.3, Color("ffffff"))


static func _draw_tool_glow(ci: CanvasItem, pose: Dictionary) -> void:
	var extend := float(pose.extend)
	if extend <= 0.02:
		return
	ci.draw_circle(pose.muzzle, 8.0 * extend, Color(0.6, 0.9, 1.0, 0.35))
	ci.draw_circle(pose.housing + pose.aim * 6.0, 5.0 * extend, Color(0.4, 0.7, 1.0, 0.18))


static func _bake_derelict(rng: RandomNumberGenerator, size: float) -> Dictionary:
	var scars: Array = []
	for _i in 3:
		scars.append({
			"a": Vector2(rng.randf_range(-size * 0.4, size * 0.2), rng.randf_range(-size * 0.25, size * 0.25)),
			"b": Vector2(rng.randf_range(-size * 0.1, size * 0.45), rng.randf_range(-size * 0.3, size * 0.3)),
		})
	var plates: Array = []
	for i in 2:
		var center := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(size * 0.9, size * 1.35)
		plates.append(center)
	return {"scars": scars, "plates": plates}


static func _ore_color(mat: Dictionary, lambert: float, metal: float) -> Color:
	var col := _shade(mat, lambert, metal, false)
	var gloss := float(mat.get("gloss", 0.4))
	if gloss < 0.55:
		col = col.lerp(Color(str(mat.vein)), 0.62)
	return col


static func _shade(mat: Dictionary, lambert: float, metal: float, spent: bool) -> Color:
	if mat.is_empty():
		return Color("5a5048")
	var albedo := Color(str(mat.albedo))
	var deep := Color(str(mat.deep))
	var spec := Color(str(mat.spec))
	var col := deep.lerp(albedo, clampf(lambert, 0.0, 1.0))
	if metal > 0.0:
		col = col.lerp(spec, clampf(metal, 0.0, 0.72))
	if spent:
		col = col.lerp(Color(0.1, 0.09, 0.08), 0.78)
	return col


static func _to_star(origin: Vector2) -> Vector2:
	if origin.length_squared() < 4.0:
		return Vector2.LEFT
	return -origin.normalized()


static func _curve(a: Vector2, b: Vector2, time: float, extend: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir := b - a
	var n := Vector2.UP
	if dir.length_squared() > 0.01:
		n = dir.orthogonal().normalized()
	var steps := 16
	for i in steps + 1:
		var t := float(i) / float(steps)
		var wobble := sin(time * 19.0 + t * 11.0) * 6.5 + sin(time * 43.0 + t * 23.0) * 2.4
		wobble *= sin(t * PI) * extend
		pts.append(a.lerp(b, t) + n * wobble)
	return pts


static func _sample(pts: PackedVector2Array, t: float) -> Vector2:
	if pts.size() == 0:
		return Vector2.ZERO
	if pts.size() == 1:
		return pts[0]
	var scaled := clampf(t, 0.0, 0.999) * float(pts.size() - 1)
	var i := int(scaled)
	var frac := scaled - float(i)
	return pts[i].lerp(pts[i + 1], frac)


static func _strip(ci: CanvasItem, pts: PackedVector2Array, width: float, color: Color) -> void:
	if pts.size() < 2 or width <= 0.05 or color.a <= 0.001:
		return
	var stroke := maxf(width * 1.65, 0.8)
	for i in pts.size() - 1:
		if pts[i].distance_squared_to(pts[i + 1]) < 0.04:
			continue
		ci.draw_line(pts[i], pts[i + 1], color, stroke, true)
	for i in pts.size():
		ci.draw_circle(pts[i], width * (0.72 + 0.28 * sin(float(i) * 1.3)), color)
