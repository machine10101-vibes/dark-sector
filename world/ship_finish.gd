extends RefCounted

## Share surface finishes between like hulls without modifying imported meshes
## (a ship and its wreck can be in the same scene).
const ICE := Color("78dfff")
const AMBER := Color("ffa458")
const WINGS := {"ember_wing":Color("ff602e"),"prism_wing":Color("55f5ef"),
	"grudge_wing":Color("a089ff"),"rust_wing":Color("ffa43d")}
var finishes := {}
var flares := {}
var drives := {}
var decks := {}
var equipment := preload("res://world/yard_equipment.gd").new()
var wing_detail := preload("res://world/wing_detail.gd").new()
const Deck := preload("res://world/deck_detail.gd")


# A single cached shell per engine layout, including the replacement jets on
# boosted ships. The mouths share their centres with the flight exhaust.
func engine_detail(ship: MeshInstance3D, hull: String, shapes: Array) -> void:
	wing_detail.fit(ship,hull)
	if hull in Deck.HULLS:
		if not decks.has(hull):
			decks[hull] = Deck.build(hull)
		var deck := MeshInstance3D.new()
		deck.mesh = decks[hull]
		ship.add_child(deck)
	var key := [hull,shapes.has("booster")]
	var seats := Silhouette.exhaust_seats(hull,shapes)
	if seats.is_empty():
		return
	if not drives.has(key):
		var m := preload("res://surface/parts.gd").new(true)
		for jet in seats:
			var r: float = jet[2]
			var origin := Vector3(jet[0],0,jet[1])
			var forward := Vector3.RIGHT*r
			var glow := "ff902a42" if Silhouette.warm_jet(hull,jet) else "50cfff45"
			m.pipe(origin-forward*.09,origin+forward*.47,r*2.09,"4f5b6a")
			m.pipe(origin-forward*.14,origin-forward*.09,r*1.94,"bc8c50")
			m.pipe(origin-forward*.19,origin-forward*.14,r*1.78,"101c29")
			m.pipe(origin-forward*.2,origin-forward*.19,r*1.49,glow)
			m.pipe(origin-forward*.21,origin-forward*.2,r*1.29,"20415b")
			m.pipe(origin-forward*.22,origin-forward*.21,r*.9,glow)
			for i in 12:
				var a := i*TAU/12
				var radial := Vector3(0,cos(a),sin(a))*r
				m.box(origin+radial*1.04+forward*.23,Vector3(.89,.097,.29)*r,
					"8694a3" if i%3 else "ac754a",Vector3(a,0,0))
				m.pipe(origin+radial*.61-forward*.23,origin+radial*.61,r*.061,"8694a3")
		drives[key] = m.draft.commit()
	var detail := MeshInstance3D.new()
	detail.mesh = drives[key]
	ship.add_child(detail)


func plate(obj: MeshInstance3D, tint := ICE, density := 1.0, livery := false, kit := "Stock") -> void:
	for i in obj.mesh.get_surface_count():
		var coat := obj.mesh.surface_get_material(i) as StandardMaterial3D
		if coat == null or coat.emission_enabled or coat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key := [coat, tint, density, livery, kit]
		if not finishes.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://world/armor.gdshader")
			mat.set_shader_parameter("grain", SectorArt.vapor())
			var paint := coat.albedo_color
			if livery and coat.resource_name != "Polarised glass" and paint.v > .29:
				paint = paint.lerp(tint * paint.v, .68)
			mat.set_shader_parameter("paint", paint)
			mat.set_shader_parameter("metal", coat.metallic)
			mat.set_shader_parameter("glass", coat.resource_name == "Polarised glass")
			mat.set_shader_parameter("trim", tint)
			mat.set_shader_parameter("panel_scale", density)
			mat.set_shader_parameter("kit",float({"Bulwark":1,"Runner":-1}.get(kit,0)))
			mat.set_shader_parameter("livery",livery)
			mat.set_shader_parameter("ceramic",coat.resource_name in ["Ceramic","Titanium","Fleet grey","Nickel"])
			finishes[key] = mat
		obj.set_surface_override_material(i, finishes[key])


func corona(parent: Node3D, at: Vector3, diameter: float, tint: Color) -> MeshInstance3D:
	if not flares.has(tint):
		var material := ShaderMaterial.new()
		material.shader = preload("res://world/corona.gdshader")
		material.set_shader_parameter("tint", tint)
		var quad := QuadMesh.new()
		quad.material = material
		flares[tint] = quad
	var node := MeshInstance3D.new()
	node.mesh = flares[tint]
	node.position = at
	node.scale = Vector3.ONE * diameter
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func specimen(obj: MeshInstance3D, crop: bool) -> void:
	for i in obj.mesh.get_surface_count():
		var coat := obj.mesh.surface_get_material(i) as StandardMaterial3D
		if not coat or coat.emission_enabled:
			continue
		var key := [coat,crop]
		if not finishes.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://world/botanical.gdshader")
			mat.set_shader_parameter("grain",SectorArt.vapor())
			mat.set_shader_parameter("pigment",coat.albedo_color)
			mat.set_shader_parameter("crop",crop)
			finishes[key] = mat
		obj.set_surface_override_material(i,finishes[key])
