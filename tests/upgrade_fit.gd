extends SceneTree

## Inspect the imported flight geometry, not just the boxes around paired parts.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _surface(faces: PackedVector3Array) -> TriangleMesh:
	var surface := TriangleMesh.new()
	_check(surface.create_from_faces(faces), "Could not build the fitted surface")
	return surface


func _touches(faces: PackedVector3Array, surface: TriangleMesh, side := 0) -> bool:
	for i in range(0, faces.size(), 3):
		if side != 0 and faces[i].z * side <= 0:
			continue
		for j in 3:
			if not surface.intersect_segment(faces[i + j], faces[i + (j + 1) % 3]).is_empty():
				return true
	return false


func _check_part(hull: String, shape: String, part: MeshInstance3D, skin: TriangleMesh) -> Dictionary:
	var label := hull + "/" + shape
	var box := part.transform * part.mesh.get_aabb()
	var plan := Silhouette._fitting(hull, shape)
	var projected := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	# The bake allows 0.6 m of transparent border before uniform scaling.
	_check(plan.encloses(projected) and projected.grow(1.0).encloses(plan), label + " preview differs from flight")
	var image := Silhouette.texture(Silhouette.fitting_id(hull, shape))
	_check(absf(plan.size.aspect() - image.get_size().aspect()) < 0.06, label + " distorted preview")
	var faces := part.transform * part.mesh.get_faces()
	if shape in ["blister", "sponson", "booster", "plate", "composite"]:
		for side in [-1, 1]:
			_check(_touches(faces, skin, side), "%s detached on side %d" % [label, side])
	else:
		_check(_touches(faces, skin), label + " detached")
	return {"faces": faces, "surface": _surface(faces), "box": box}


func _check_clearance(hull: String, parts: Dictionary) -> void:
	# Test edges in both directions. Alternate upgrades in one slot never coexist.
	for a in parts:
		for b in parts:
			if a == b or parts[a].slot == parts[b].slot or not parts[a].box.intersects(parts[b].box):
				continue
			_check(not _touches(parts[a].faces, parts[b].surface), "%s: %s clips %s" % [hull, a, b])


func _run() -> void:
	var game = root.get_node("Game")
	var stage = load("res://world/flight_stage.gd").new()
	root.add_child(stage)
	var cluster = load("res://ui/helm_cluster.gd").new()
	root.add_child(cluster)
	var count := 0
	for hull in game.defs.ships:
		if not game.defs.ships[hull].playable:
			continue
		game.begin_new(hull)
		var ship: Dictionary = game.sim.player
		var skin := _surface(stage.model(hull).get_faces())
		var candidates: Array = ship.yard.duplicate()
		for recipe in game.defs.harvest.recipes:
			candidates.append(recipe.module)
		var parts := {}
		for id in candidates:
			ship.modules = [id]
			if str(game.defs.modules[id].shape) == "":
				continue
			var shape: String = game.defs.modules[id].shape
			var shapes := Silhouette.shapes_of(game.defs, ship.modules)
			_check(shapes == [shape], "Missing fitting for " + id)
			if shapes.is_empty():
				continue
			stage._ship(hull, hull, ship, shapes)
			var entry: Dictionary = stage.fleet[hull]
			var part: MeshInstance3D = entry.obj.get_child(0)
			parts[shape] = _check_part(hull, shape, part, skin)
			parts[shape].slot = game.defs.modules[id].slot
			cluster.read(game.sim)
			_check(cluster.modules[0].texture == Silhouette.texture(Silhouette.fitting_id(hull, shape)),
				"Missing HUD art for " + id)
			count += 1
		_check_clearance(hull, parts)
		ship.thrusting = true
		ship.spool = 0.38
		game.sim.time = 0.05
		stage._ship(hull, hull, ship, ["booster", "plate"])
		var jets: Node3D = stage.fleet[hull].jets
		_check(jets.visible, hull + " lost its partial throttle plume")
		_check(jets.get_child_count() == Silhouette.catalog[hull].jets.size(), hull + " lost a drive")
		for seat in jets.get_children():
			var plume: MeshInstance3D = seat.get_child(0)
			var base: Vector3 = seat.transform * plume.transform * Vector3.DOWN
			_check(base.is_equal_approx(seat.position), hull + " plume moved off its nozzle")
			var a := base - Vector3.RIGHT * 0.5
			var b := base + Vector3.RIGHT * 0.5
			_check(not skin.intersect_segment(a, b).is_empty()
				or not parts.booster.surface.intersect_segment(a, b).is_empty(), hull + " jet in empty space")
		await process_frame
	if failures == 0:
		print("UPGRADE FIT PASS: %d hull/upgrade pairs" % count)
	quit(failures)
