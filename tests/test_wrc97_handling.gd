extends SceneTree
## The WRC97's weight, wing and tyre heat, and that the legacy cars keep theirs. Prints PASS.
##   GODOT --headless --path . --script res://tests/test_wrc97_handling.gd
const Car = preload("res://scripts/vehicle_m2.gd")

func _initialize():
	call_deferred("run")

## Height of the CoM above the road at rest, and the front axle's share of the weight.
func stance(car) -> Vector2:
	car._derive_setup()
	var zf: float = car._wheels[0].pos.z
	var zr: float = car._wheels[2].pos.z
	var com := Vector3(0, car.com_height, car._com_bias())
	var sag: float = 0.5 * 9.81 * (1.0 / pow(TAU * car.ride_freq_front, 2) + 1.0 / pow(TAU * car.ride_freq_rear, 2))
	var ground: float = car.mount_height - (car.rest_length + car.wheel_radius) + sag
	return Vector2(com.y - ground, (zr - com.z) / (zr - zf))

func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAIL ", what)
		quit(1)
	assert(ok, what)

func run():
	var car = Car.new()
	car.car_model = 2
	root.add_child(car)
	car.set_physics_process(false)
	for model in [2, 3, 0, 2, 1, 3]:                 # swaps must not add up
		car.set_car_model(model)
		var s := stance(car)
		var real: bool = model >= 2
		check(absf(s.x - (0.45 if real else 0.20)) < 0.01, "CoM height %.3f on model %d" % [s.x, model])
		check(absf(s.y - (0.54 if real else 0.50)) < 0.002, "front share %.3f on model %d" % [s.y, model])
		check(is_equal_approx(car.chassis_mass, 1380.0 if real else 1250.0), "mass on model %d" % model)
		# the older cars keep what Godot gave their one box before the roof and sides were solid
		if not real:
			check(car.inertia.distance_to(Vector3(2122.1, 2175.0, 622.1)) < 1.0, "legacy inertia %s" % car.inertia)
	car._drive_mode = 2
	check(absf(stance(car).y - 0.63) < 0.01, "front share in FWD %.3f" % stance(car).y)
	car._drive_mode = 0
	# sideways grip must BUILD: little of it at 1 deg on gravel, most of it by 8
	car._wheels[0].sgrip = 1.0; car._sgrip_live = true
	var lat: Vector2 = car._lat_shape(car._wheels[0])
	var at := func(deg): return car._mf(deg_to_rad(deg), lat.x, lat.y, car.Ey, 1.0)
	check(at.call(1.0) < 0.3 and at.call(8.0) > 0.8 and at.call(16.0) > 0.99, "sideways grip build-up on gravel")
	car._sgrip_live = false
	car.chassis_mass = 1300.0                         # a tuned weight survives a change of body only
	car.set_car_model(2)
	check(is_equal_approx(car.chassis_mass, 1300.0), "tuned weight lost on a body swap")

	car.global_transform = Transform3D.IDENTITY
	car.linear_velocity = Vector3(0, 0, -100.0 / 3.6)
	var straight: float = car.wing_downforce()
	check(straight > 150.0 and straight < 300.0, "wing at 100 km/h: %.0f N" % straight)
	car.linear_velocity = car.linear_velocity.rotated(Vector3.UP, deg_to_rad(45))
	check(absf(car.wing_downforce() / straight - 0.5) < 0.01, "wing keeps half its load at 45 deg of slide")
	car.linear_velocity = Vector3(0, 0, 20)
	check(is_zero_approx(car.wing_downforce()), "wing works in reverse")

	var w = car._wheels[2]
	var rise := []
	for grip in [1.0, 1.45]:                          # gravel, asphalt
		w.sgrip = grip; w.temp = car.ambient_temp; w.omega = 60.0
		car._update_tyre(w, 3000.0, 0.0, 5.0, 0.0, 0.1)
		rise.append(w.temp - car.ambient_temp)
	check(absf(rise[0] / rise[1] - 0.6) < 0.01, "gravel heats the tyre 0.6x as fast as asphalt")
	car.free()
	print("PASS WRC97 weight, balance, wing, tyre heat, model swaps")
	quit()
