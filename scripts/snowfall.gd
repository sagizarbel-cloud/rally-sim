extends MultiMeshInstance3D
var material := ShaderMaterial.new()
var car

func _ready():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader = preload("res://shaders/snowfall.gdshader")
	material_override = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 40000
	var rng := RandomNumberGenerator.new()
	rng.seed = 2827
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1))
	mm.custom_aabb = AABB(Vector3(-29,-9,-29),Vector3(58,18,58))
	multimesh = mm

func _process(_dt):
	var pos: Vector3 = car.global_position
	var rate: float = car.snow_fall
	if rate < 0:
		rate = 1 if car._stage_night else 0
	visible = rate > 0 and get_parent().in_area(pos.x,pos.z)
	if visible:
		global_position = pos
		multimesh.visible_instance_count = mini(multimesh.instance_count,roundi(20000*rate))
		material.set_shader_parameter("car_inv",Projection(car.global_transform.affine_inverse()))
		material.set_shader_parameter("velocity",car.linear_velocity)
		material.set_shader_parameter("daylight",0.0 if car._stage_night else 1.0)
