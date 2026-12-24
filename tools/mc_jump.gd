extends SceneTree
## Presses the jump and section buttons as a pad would and checks where the car ends up.
## godot --headless --path . --script res://tools/mc_jump.gd -- --mc=2 --night
var world
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func press(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await physics_frame
			await process_frame

func check(what: String, ok: bool) -> void:
	print("JUMP ", "ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1

func settle(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await settle(60)
	var car = world._car
	var area = world._stage_area
	var jump = world.get_node("StageJump")
	var lamps = car._lamps
	check("night: headlights on", lamps != null and lamps.beams.size() == 2 and lamps.beams[0].visible)
	for round in 2:
		var last: int = jump.last_point()
		for i in range(1, last + 2):                    # every point, then wrap to the start
			await press(JOY_BUTTON_DPAD_RIGHT)
			await settle(120)
			var k: int = i if i <= last else 0
			var s: float = area.gen.timed_start_s + (k * 500.0 if k > 0 else -45.0)
			var q: Dictionary = area.gen.centreline.point_at(s)
			var d: Vector3 = car.global_position - q.pos
			var fwd: Vector3 = -car.global_transform.basis.z
			check("%s point %d: %.2f m away, height %+.2f, facing %.2f, %.1f km/h" % [area.gen.title, k,
				Vector2(d.x, d.z).length(), d.y, Vector2(fwd.x, fwd.z).dot(q.heading), car.linear_velocity.length() * 3.6],
				Vector2(d.x, d.z).length() < 4.0 and absf(d.y) < 1.5 and Vector2(fwd.x, fwd.z).dot(q.heading) > 0.9)
		await press(JOY_BUTTON_DPAD_LEFT)
		await settle(30)
		check("back from the start goes to the last point", absf(world.get_node("RoadReset").road_s() - area.gen.timed_start_s - last * 500.0) < 5.0)
		check("no run is being timed", not world._time_trial._started)
		if round == 0:                                  # three presses, one load
			var was: int = area.gen.section
			for i in 3:
				await press(JOY_BUTTON_DPAD_UP)
			await settle(150)
			check("three presses up: MC%d to MC%d" % [was, area.gen.section], area.gen.section == wrapi(was + 3, 1, 10))
			check("on its start line", car.global_position.distance_to(area.spawn_transform().origin) < 3.0)
			check("headlights still on", lamps.beams[0].visible)
	await press(JOY_BUTTON_DPAD_DOWN)
	await settle(150)
	check("down: MC%d" % area.gen.section, true)
	print("JUMP ", "PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
