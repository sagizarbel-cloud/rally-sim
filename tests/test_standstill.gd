extends SceneTree
## A stopped car: part throttle pulls away as well as without the standstill hold, brake and handbrake
## hold it on a hill, with no pedals it rolls down, in gear and in neutral, and after braking from 60 km/h
## it stands still without shaking. Prints PASS (about 10 s; VERBOSE=1 prints every case).
##   GODOT --headless --path . --fixed-fps 120 --script res://tests/test_standstill.gd
const World = preload("res://scripts/world.gd")
const Car = preload("res://scripts/vehicle_m2.gd")
const SETTLE := 3.0                        # s on the brakes first, so every case starts from a real stop
const RUN := 4.0
const STOP_RUN := 9.0                      # the handbrake alone needs longer

class Ground:
	var grip := 1.0
	func grip_at(_x, _z): return grip

var cases := []
var at := -1
var t := 0.0
var car
var body
var from := Vector3.ZERO
var bad := 0
var speeds := {}
var shake := 0.0                           # largest speed (m/s) and wheel spin (rad/s) in the last second
var spin := 0.0

func _initialize():
	call_deferred("go")

func go():
	var world = World.new()
	world._setup_input()
	world.free()
	for slope in [0.0, 0.08, 0.15]:
		for grip in [1.0, 1.45]:
			for thr in [0.3, 0.5, 0.65, 1.0]:
				if thr < 0.5 and slope > 0.0:
					continue                     # too little to climb: engine and hill just balance
				for hold in [false, true]:
					cases.append({"kind": "go", "slope": slope, "grip": grip, "thr": thr, "hold": hold})
	for kind in ["brake", "handbrake", "roll in gear", "roll in neutral"]:
		cases.append({"kind": kind, "slope": 0.18, "grip": 1.0, "thr": 0.0, "hold": true})
	for grip in [1.0, 1.45]:
		for slope in [0.0, 0.08]:
			for kind in ["stop on the brake", "stop on the handbrake"]:
				cases.append({"kind": kind, "slope": slope, "grip": grip, "thr": 0.0, "hold": true})
	physics_frame.connect(tick)
	next()

func next():
	at += 1
	t = 0.0
	shake = 0.0
	spin = 0.0
	for a in ["throttle", "brake", "handbrake"]:
		Input.action_release(a)
	if car != null:
		car.free()
		body.free()
	if at == cases.size():
		print("PASS stopped car pulls away, holds and rolls" if bad == 0 else "%d FAILED" % bad)
		quit(0 if bad == 0 else 1)
		return
	var c: Dictionary = cases[at]
	var tilt := Basis(Vector3.RIGHT, atan(c.slope))      # the car faces -Z, uphill
	body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	body.basis = tilt
	root.add_child(body)
	car = Car.new()
	car.car_model = 3
	car.tyre_hold = c.hold
	var g := Ground.new()
	g.grip = c.grip
	car.surface_source = g
	car.spawn_transform = Transform3D(tilt, tilt * Vector3(0, 0.75, 0))
	root.add_child(car)
	Input.action_press("brake", 1.0)

func tick():
	if car == null or at >= cases.size():
		return
	var c: Dictionary = cases[at]
	t += 1.0 / Engine.physics_ticks_per_second
	if is_equal_approx(t, SETTLE):
		from = car.global_position
		if c.kind.begins_with("stop"):
			car.linear_velocity = -car.global_transform.basis.z * 16.7
			for w in car._wheels:
				w.omega = 16.7 / car.wheel_radius
		if c.kind != "brake" and c.kind != "stop on the brake":
			Input.action_release("brake")
		if c.kind.ends_with("handbrake"):
			Input.action_press("handbrake", 1.0)
		if c.kind == "roll in neutral":
			car._gear = 0
		if c.kind == "go":
			Input.action_press("throttle", c.thr)
	var run_for: float = STOP_RUN if c.kind.begins_with("stop") else RUN
	if t > SETTLE + run_for - 1.0:
		shake = maxf(shake, car.linear_velocity.length())
		for w in car._wheels:
			spin = maxf(spin, absf(w.omega))
	if t < SETTLE + run_for:
		return
	var moved: float = (car.global_position - from).dot(-car.global_transform.basis.z)
	var v: float = car.linear_velocity.length() * 3.6
	var ok := true
	var id := "%s slope %.2f grip %.2f throttle %.2f" % [c.kind, c.slope, c.grip, c.thr]
	if c.kind == "go":
		if not c.hold:
			speeds[id] = moved
		else:                                            # as good as without the hold
			ok = moved > 0.8 * speeds[id] - 0.3
			id += " (without hold %.2f m)" % speeds[id]
	elif c.kind.begins_with("stop"):
		ok = shake < 0.01 and spin < 0.05
		id += " (shake %.4f m/s, wheels %.3f rad/s)" % [shake, spin]
	elif c.kind.begins_with("roll"):
		ok = moved < -2.0
	else:
		ok = absf(moved) < 0.03
	if not ok:
		bad += 1
	if not ok or OS.has_environment("VERBOSE"):
		print("%s %s: moved %.2f m, %.1f km/h, %.0f rpm" % ["ok  " if ok else "FAIL", id, moved, v, car._engine_rpm])
	next()
