extends MultiMeshInstance3D

var star_motion := ShaderMaterial.new()


# One instanced draw for the stars near the observer. The distant clouds
# stay tied to the sky. Their nearest members shift with the camera instead.
func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var points := MultiMesh.new()
	points.transform_format = MultiMesh.TRANSFORM_3D
	points.use_custom_data = true
	points.mesh = QuadMesh.new()
	points.instance_count = 9500 if ScreenKit.wants_touch() else 19000
	var rng := RandomNumberGenerator.new()
	rng.seed = 48291
	for i in points.instance_count:
		var p := Vector3(rng.randf(),rng.randf(),rng.randf())
		points.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		points.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0.))
	star_motion.shader = preload("res://world/stellar_motion.gdshader")
	star_motion.render_priority = -126
	material_override = star_motion
	multimesh = points
	custom_aabb = AABB(Vector3.ONE*-1000000.,Vector3.ONE*2000000.)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func sync(cam: Camera3D, sky_mat: ShaderMaterial, fighting: bool) -> void:
	if multimesh != null:
		visible = cam.lift < 1.
		if visible:
			star_motion.set_shader_parameter("eye",cam.travel)
			star_motion.set_shader_parameter("shutter",cam.shutter)
			star_motion.set_shader_parameter("intensity",.55 if fighting else 1.-cam.lift)
	if not fighting:
		if sky_mat.get_shader_parameter("lift") != cam.lift:
			sky_mat.set_shader_parameter("lift",cam.lift)
		if cam.lift > 0.:
			sky_mat.set_shader_parameter("observer",cam.observer)
