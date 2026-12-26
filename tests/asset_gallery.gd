extends SceneTree
## Run with a real renderer at 1920x1080 and --fixed-fps 60.
## Each model uses the same mesh, override code and art as its live counterpart.
const DOME := ["ash_hen","ember_kale","cinder_newt","glasswheat","lamp_lichen","lamp_moth","rime_hare","rime_reed"]
var prefix := OS.get_environment("SHOT")
var stage
var group := Node3D.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	stage = load("res://world/flight_stage.gd").new()
	if prefix.is_empty():
		prefix = ProjectSettings.globalize_path("user://Dark-Sector")
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9
	cam.position.z = 15
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101b2b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c5d6f9")
	env.ambient_light_energy = .51
	cam.environment = env
	for entry in [[Vector3(-54,-33,0),"fff1d8",1.65],[Vector3(-26,148,0),"79caff",2.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = entry[0]
		lamp.light_color = Color(entry[1])
		lamp.light_energy = entry[2]
		root.add_child(lamp)
	root.add_child(group)
	var ids := []
	for path in DirAccess.get_files_at("res://world/models"):
		if path.ends_with(".glb"):
			ids.append(path.get_basename())
	assert(ids.size()>0)
	var page := 0
	for first in range(0,ids.size(),12):
		for i in mini(12,ids.size()-first):
			var id: String = ids[first+i]
			var obj := MeshInstance3D.new()
			obj.mesh = stage.model(id)
			if id in DOME:
				stage.finish.specimen(obj,id in ["ember_kale","lamp_lichen","glasswheat","rime_reed"])
			elif id in root.get_node("Game").defs.harvest.materials:
				stage._mineral(obj,id)
			else:
				stage.finish.plate(obj,stage.finish.ICE,1. if Silhouette.SPINES.has(id) else 1.75)
			_frame(obj,id,i,Vector3(26,-33,-9))
		page += 1
		await _capture("Models-"+str(page))
	var i := 0
	for site in ["cinder","mire","vellum"]:
		for hunter in [true,false]:
			var animal := preload("res://surface/creature.gd").new()
			animal.assemble(site,hunter)
			_frame(animal,preload("res://surface/fauna.gd").SPECIES[site]["hunter" if hunter else "grazer"],i,Vector3(-20,138,0))
			i += 1
	for heavy in [false,true]:
		var suit := preload("res://surface/suit.gd").new()
		suit.assemble("pilot")
		suit.loadout(heavy,heavy)
		suit.pose(Vector2.ZERO,Vector2.UP,0,false,0,0)
		_frame(suit,"Guard kit" if heavy else "Scout kit",i,Vector3(-12 if heavy else 12,124 if heavy else -30,0))
		i += 1
	for t in [0.,1.]:
		var ship := preload("res://surface/lander.gd").new()
		ship.deploy(t)
		_frame(ship,"Jumper deployed" if t else "Jumper in flight",i,Vector3(-21,149,0))
		i += 1
	for role in ["guard","raider"]:
		var foe := preload("res://surface/suit.gd").new()
		foe.assemble(role)
		foe.pose(Vector2.ZERO,Vector2.UP,0,false,0,0)
		_frame(foe,role,i,Vector3(-10,-150,0))
		i += 1
	await _capture("Surface")
	# The stage stays off-tree to avoid spawning the full starfield.
	stage.space.free()
	stage.star_volume.free()
	stage.flash_light.free()
	stage.free()
	quit()


func _frame(obj: Node3D, id: String, slot: int, angles: Vector3) -> void:
	var pivot := Node3D.new()
	group.add_child(pivot)
	pivot.add_child(obj)
	obj.rotation_degrees = angles
	var meshes := obj.find_children("*","MeshInstance3D",true,false)
	if obj is MeshInstance3D:
		meshes.append(obj)
	var bounds := AABB()
	for part in meshes:
		if not part.is_visible_in_tree():
			continue
		var box: AABB = part.global_transform * part.get_aabb()
		bounds = box if not bounds.has_surface() else bounds.merge(box)
	assert(bounds.has_surface(),id)
	var scale := minf(3.68/bounds.size.x,2.4/bounds.size.y)
	pivot.scale = Vector3.ONE*scale
	var center := Vector3(-6+4*(slot%4),3.2-3*floorf(slot/4.),0)
	pivot.position = center-bounds.get_center()*scale
	var label := Label3D.new()
	label.text = id.replace("_"," ").to_upper()
	label.pixel_size = .006
	label.font_size = 26
	label.modulate = Color("9ddafd")
	label.position = center+Vector3(0,-1.45,7)
	group.add_child(label)


func _capture(label: String) -> void:
	for j in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_png(prefix+"-"+label+".png")
	print(label," ",error_string(err))
	for child in group.get_children():
		child.free()
