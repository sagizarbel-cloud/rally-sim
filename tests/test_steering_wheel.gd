extends SceneTree
## The cockpit wheel turns at least 540 deg each way in every car, geared to the front wheels.
const World = preload("res://scripts/world.gd")
const Car = preload("res://scripts/vehicle_m2.gd")

func _initialize():
	call_deferred("run")

func hold(car, action: String, seconds: float) -> float:
	if action != "":
		Input.action_press(action)
	for t in int(seconds * 120.0):
		var before: float = car._steer_wheel_angle
		car._physics_process(1.0 / 120.0)
		assert(absf(car._steer_wheel_angle - before) <= deg_to_rad(car.steer_wheel_max_rate) / 120.0 + 0.0001)
	if action != "":
		Input.action_release(action)
	# the model really is where the number says (a turn is a turn, so compare the pose)
	assert(car._steer_wheel.basis.orthonormalized().is_equal_approx(Basis(Vector3.BACK, car._steer_wheel_angle)))
	return rad_to_deg(car._steer_wheel_angle)

func run():
	var world = World.new()
	world._setup_input()
	var car = Car.new()
	root.add_child(car)
	car.set_physics_process(false)
	for model in 4:
		car.set_car_model(model)
		car.linear_velocity = Vector3.ZERO
		var left := hold(car, "steer_left", 1.5)
		var right := hold(car, "steer_right", 2.0)
		var centre := hold(car, "", 1.5)
		# 160 km/h straight ahead: less lock, so less wheel
		car.linear_velocity = -car.global_transform.basis.z * 160.0 / 3.6
		var fast := hold(car, "steer_left", 1.5)
		car.linear_velocity = Vector3.ZERO
		hold(car, "", 1.5)
		print("car %d: left %.0f, right %.0f, let go %.1f, at 160 km/h %.0f deg" % [model, left, right, centre, fast])
		assert(left >= 540.0 and right <= -540.0)
		assert(absf(centre) < 0.1)
		assert(fast > 270.0 and fast < left)
	car.free()
	world.free()
	print("PASS steering wheel turns at least 540 deg each way")
	quit()
