extends Node3D
## The v6 car's paint (car_paint.gdshader) and what it needs to know about the world every frame: the
## light, the ground it stands on and what stands beside the road. Reads the sun and sky from the running
## environment, so it follows the time of day and works in any map. Looks only.

const PAINT := preload("res://scripts/car_paint.gdshader")
var mat := ShaderMaterial.new()
var car
var _sun: DirectionalLight3D
var _ground := Color(0.40, 0.36, 0.26)     # sRGB, eased toward the ground under the car
var _forest := 0.0                         # 0 open country .. 1 among the spruces
var _n := 0

func mount(body: Node3D) -> void:
	name = "CarPaint"
	mat.shader = PAINT
	var found := false
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m != null and m.resource_name == "Livery":
				mi.set_surface_override_material(i, mat)
				found = true
	if not found:
		push_warning("car_paint: no surface named Livery, the paint stays as the model has it.")

func set_color(c: Color) -> void:
	mat.set_shader_parameter("paint", c)

func set_sheet(t: Texture2D) -> void:
	mat.set_shader_parameter("sheet", t)

func _find_sun(n: Node) -> DirectionalLight3D:
	for l in n.find_children("*", "DirectionalLight3D", true, false):
		return l
	return null

func _rgb(c: Color, k: float) -> Vector3:
	return Vector3(c.r, c.g, c.b) * k

func _process(delta: float) -> void:
	if car == null:
		return
	if _sun == null:
		_sun = _find_sun(get_tree().root)
		if _sun == null:
			return
	var p: Vector3 = car.global_position
	_n += 1
	if _n % 6 == 1:                          # ten times a second is plenty for a colour that is eased anyway
		if car.paint_ground.is_valid():
			_ground = _ground.lerp(car.paint_ground.call(p.x, p.z), clampf(delta * 18.0, 0.0, 1.0))
		var inside: bool = car.paint_area != null and StageDef.depth_in(car.paint_area._gb, p.x, p.z) > 0.0
		_forest = move_toward(_forest, 1.0 if inside else 0.0, delta * 6.0)
	var env: Environment = get_world_3d().environment
	if env == null:
		return
	var toward: Vector3 = _sun.global_transform.basis.z.normalized()
	var amb: float = env.ambient_light_energy
	var top := Color(0.34, 0.50, 0.86)
	var low := Color(0.72, 0.82, 0.95)
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm: ShaderMaterial = env.sky.sky_material
		top = sm.get_shader_parameter("top_col") if sm.get_shader_parameter("top_col") != null else top
		low = sm.get_shader_parameter("horizon_col") if sm.get_shader_parameter("horizon_col") != null else low
	var tl := top.srgb_to_linear()
	var ll := low.srgb_to_linear()
	var sky := tl.lerp(ll, 0.5) * amb                              # what a level surface gets from the sky
	var sun := _sun.light_color.srgb_to_linear() * (_sun.light_energy * maxf(toward.y, 0.0))
	var g := _ground.srgb_to_linear()
	var trees := Color(0.055, 0.085, 0.04)                         # linear spruce green
	# Everything here is light as seen on screen; the shader dims it by sky_gain together with the sky,
	# because the engine dims the mirrored sky by the ambient energy.
	mat.set_shader_parameter("ground_lit", Vector3(g.r * (sun.r + sky.r), g.g * (sun.g + sky.g), g.b * (sun.b + sky.b)))
	mat.set_shader_parameter("ground_shade", Vector3(g.r * sky.r, g.g * sky.g, g.b * sky.b) * 0.8)
	mat.set_shader_parameter("trees_lit", Vector3(trees.r * (sun.r * 0.35 + sky.r), trees.g * (sun.g * 0.35 + sky.g), trees.b * (sun.b * 0.35 + sky.b)))
	mat.set_shader_parameter("sky_top", _rgb(tl, 1.0))
	mat.set_shader_parameter("sky_low", _rgb(ll, 1.0))
	mat.set_shader_parameter("sun_toward", toward)
	mat.set_shader_parameter("sky_gain", amb)
	mat.set_shader_parameter("tree_h", lerpf(1.6, 8.0, _forest))
	mat.set_shader_parameter("tree_d", lerpf(14.0, 11.0, _forest))
	mat.set_shader_parameter("ground_y", p.y - 0.41)              # the body origin rides 0.41 m up (_apply_wrc97_profile)
	mat.set_shader_parameter("flake_share", car.paint_flakes)
	mat.set_shader_parameter("env", car.paint_mirror)
