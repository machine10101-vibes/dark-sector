extends RefCounted

## Share surface finishes between like hulls without modifying imported meshes
## (a ship and its wreck can be in the same scene).
const ICE := Color("78dfff")
const AMBER := Color("ffa458")
var finishes := {}
var flares := {}


func plate(obj: MeshInstance3D, tint := ICE, density := 1.0, livery := false) -> void:
	for i in obj.mesh.get_surface_count():
		var coat := obj.mesh.surface_get_material(i) as StandardMaterial3D
		if coat == null or coat.emission_enabled or coat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key := [coat, tint, density, livery]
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
