extends MeshInstance3D

## Short-lived cosmetic beam drawn from the gun muzzle to the point where the
## shot's hitscan ray ended. Purely visual: damage is still resolved by GunLogic.

func setup(from: Vector3, to: Vector3, width: float, lifetime: float, color: Color) -> void:
	# Visual layer 2 keeps dynamic geometry out of the level's occluder bake
	# (the OccluderInstance3D bakes only layer 1). Tracers are cosmetic and
	# short-lived, so the runtime occlusion buffer must never cull them either.
	layers = 2
	ignore_occlusion_culling = true
	var delta := to - from
	var dist := delta.length()
	if dist < 0.05 or lifetime <= 0.0:
		queue_free()
		return

	var box := BoxMesh.new()
	box.size = Vector3(width, width, dist)
	mesh = box

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	material_override = mat

	# Center the box on the shot segment and aim its local Z axis along it.
	var dir := delta / dist
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(dir, up), from + delta * 0.5)
	reset_physics_interpolation()

	var faded := color
	faded.a = 0.0
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color", faded, lifetime)
	tween.tween_callback(queue_free)
