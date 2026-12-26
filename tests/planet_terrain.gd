extends SceneTree

const Atlas := preload("res://surface/atlas.gd")
const Viewer := preload("res://ui/planet_view.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var viewer := Viewer.new()
	root.add_child(viewer)
	viewer.pixels = Vector2(1200,720)
	var mid := viewer.pixels*.5
	var system: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/system.json"))
	for body in system.planets:
		viewer.inspect(body)
		var radius := viewer.atlas.radius/viewer.metres_per_pixel()
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			for i in 12:
				viewer.drag(mid,mid+axis*radius*.5)
				if i == 5:
					check(viewer.normal().distance_to(Vector3.FORWARD)<.0001,"Missing far side")
			check(viewer.normal().distance_to(Vector3.BACK)<.0001,"Incomplete rotation")
		var delta := Vector2(.38,-.25)*radius
		var pick := viewer.axes*viewer._disc(delta,viewer.span)
		viewer.zoom(.25,mid+delta)
		check(pick.distance_to(viewer.axes*viewer._disc(delta,viewer.span))<.00001,"Zoom anchor drift")
		viewer.zoom(100.)
		var pins: Array = viewer.atlas.chart().pins.duplicate()
		var habitats := {}
		for pin in pins:
			habitats[viewer.atlas.at_pin(pin).id] = true
		check(habitats.size()==4,body.name+" missing habitat")
		pins.append_array([Vector2(0,90),Vector2(0,-90),Vector2(180,0),Vector2(-180,-30)])
		for pin in pins:
			var atlas := Atlas.new(body,pin)
			viewer.axes = Basis(atlas.east,atlas.north,atlas.center)
			viewer.zoom(1.e-8)
			viewer.refresh(viewer.pixels)
			check(viewer.relief.cover.size()==9 and viewer.relief.ground.mesh.get_surface_count()==1,"Missing terrain")
			var h := atlas.elevation(atlas.center,Atlas.weights(atlas.field(atlas.center)))
			check(absf(viewer.relief.height(Vector2.ZERO)-h)<.001,"Landing elevation mismatch")
			check(viewer.relief.atlas.biome(Vector2.ZERO)==atlas.at_pin(pin),"Landing habitat mismatch")
			viewer.drag(mid,mid-Vector2(210,0))
			var n := viewer.normal()
			check(n.is_finite() and n.distance_to(atlas.center)*atlas.radius<5.,"Discontinuous ground")
			if pin == Vector2(180,0):
				check(viewer.pin().x< -179.99,"Longitude wrap")
			viewer.north_up()
			viewer.toggle_distance()
			check(viewer.normal().distance_to(n)<.000002,"Lost position returning to orbit")
			await process_frame
		print(body.name," terrain coverage passed through ",pins.size()," pins")
	viewer.queue_free()
	await process_frame
	if failures == 0:
		print("PLANET TERRAIN PASS")
	quit(1 if failures else 0)
