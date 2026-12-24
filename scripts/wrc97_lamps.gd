extends Node3D

const LENS := preload("res://scripts/wrc97_lamps.gdshader")
var lens := ShaderMaterial.new()
var beams: Array[SpotLight3D] = []
var spill: SpotLight3D
var _night := false
var _braking := false

func mount(body: Node3D) -> void:
	name = "WRC97Lamps"
	lens.shader = LENS
	var found := false
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(i)
			if mat != null and mat.resource_name == "Lights":
				mi.set_surface_override_material(i, lens)
				found = true
	if not found:
		push_warning("WRC97 lamp surface missing. Only the projected lights will work.")
	# One cone per side represents both the headlamp and the round driving lamp.
	# Put their origins ahead of the bumper. Slight toe-out widens corner coverage.
	for side in [-1, 1]:
		var beam := _spot("Left" if side < 0 else "Right", Vector3(side * 0.51, 0.203, -2.185),
			Vector3(-2.1, -side * 3.3, 0.0), 112.0, 22.0, Color(1.0, 0.948, 0.845))
		beam.light_energy = 23.0
		beam.spot_attenuation = 0.05
		beam.spot_angle_attenuation = 1.65
		beams.append(beam)
	# One short cone lights the road behind the bumper without tinting the cabin.
	spill = _spot("TailSpill", Vector3(0, 0.263, 2.18), Vector3(-31, 180, 0),
		2.35, 67.0, Color(1.0, 0.065, 0.035))
	set_night(false)

func _spot(label: String, pos: Vector3, angles: Vector3, reach: float, cone: float, tint: Color) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	light.position = pos
	light.rotation_degrees = angles
	light.spot_range = reach
	light.spot_angle = cone
	light.spot_angle_attenuation = 1.0
	light.light_color = tint
	light.light_specular = 0.08
	light.light_volumetric_fog_energy = 0.0
	light.spot_attenuation = 1.0
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return light

func set_night(enabled: bool) -> void:
	_night = enabled
	lens.set_shader_parameter("night", float(enabled))
	for beam in beams:
		beam.visible = enabled
	spill.visible = enabled
	_update_tail()

func set_brake(pedal: float) -> void:
	var pressed := pedal > 0.035
	if pressed == _braking:
		return
	_braking = pressed
	_update_tail()

func _update_tail() -> void:
	lens.set_shader_parameter("stop_light", float(_braking))
	spill.light_energy = 1.7 if _braking else 0.47
