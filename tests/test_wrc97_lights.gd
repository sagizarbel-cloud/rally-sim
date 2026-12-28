extends SceneTree
const World = preload("res://scripts/world.gd")
const Car = preload("res://scripts/vehicle_m2.gd")
func _initialize():
	call_deferred("run")

func inside(beam: SpotLight3D, p: Vector3) -> bool:
	var offset := beam.to_local(p)
	return offset.length() < beam.spot_range and rad_to_deg(offset.angle_to(Vector3.FORWARD)) < beam.spot_angle

func run():
	var world = World.new()
	world._setup_input()
	world._build_environment()
	var car = Car.new()
	car.car_model = 2
	car.spawn_transform = Transform3D.IDENTITY
	root.add_child(car)
	car.set_physics_process(false)
	world._car = car
	var rig = car._lamps
	assert(rig and rig.beams.size() == 2)
	var found := 0
	for mi in car.get_node("ImportedBody").find_children("*","MeshInstance3D",true,false):
		for i in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == rig.lens:
				assert(mi.mesh.surface_get_material(i).resource_name == "Lights")
				found += 1
	assert(found == 1)
	for i in world.TOD.size():
		world._apply_tod(i)
		var enabled = world.TOD[i]["name"] == "NIGHT"
		assert(rig.spill.visible == enabled)
		assert(rig.lens.get_shader_parameter("night") == float(enabled))
		for b in rig.beams:
			assert(b.visible == enabled and not b.shadow_enabled)
		print(world.TOD[i]["name"]," lamps ",enabled)
	assert(rig.spill.visible)
	for z in [-5,-10,-25,-50,-80,-100]:
		for x in [-1.5,0,1.5]:
			var pt = car.to_global(Vector3(x,-.43,z))
			assert(inside(rig.beams[0],pt) or inside(rig.beams[1],pt))
	assert(inside(rig.spill,car.to_global(Vector3(0,-.43,3.1))))
	assert(not inside(rig.spill,car.to_global(Vector3(0,-.43,6))))
	var idle = rig.spill.light_energy
	Input.action_press("brake")
	for t in 12:
		car._physics_process(1./120.)
	assert(rig.spill.light_energy > idle and rig.lens.get_shader_parameter("stop_light") == 1.)
	world._apply_tod(0)
	assert(not rig.spill.visible and rig.lens.get_shader_parameter("stop_light") == 1.)
	Input.action_release("brake")
	for t in 60:
		car._physics_process(1./120.)
	assert(rig.lens.get_shader_parameter("stop_light") == 0.)
	world._apply_tod(3)
	for model in [0,1,2,1,2,3,0,3,2,3]:
		car.set_car_model(model)
		assert(car.find_children("*","SpotLight3D",true,false).size() == (3 if model>=2 else 0))
		if model>=2:
			assert(car._lamps.beams[0].visible)
			# each car wears its own body and cockpit, with the lens shader on its lamps and working pedals
			assert(car.body_model_path == Car.WRC97_FILES[model][0] and car._controls.size() == 7)
			assert(is_equal_approx(car.wheelbase, 2.52) and is_equal_approx(car.track, 1.51))
			var lenses := 0
			for mi in car.get_node("ImportedBody").find_children("*","MeshInstance3D",true,false):
				for i in mi.mesh.get_surface_count():
					lenses += int(mi.get_active_material(i) == car._lamps.lens)
			assert(lenses == 1)
	world._apply_tod(0)
	assert(not car._lamps.beams[0].visible)
	car.free()
	world.free()
	print("PASS WRC97 lighting, lens binding, beam coverage, brake, model swaps")
	quit()
