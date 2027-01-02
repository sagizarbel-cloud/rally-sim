extends SceneTree
## Punctures: leaks gradually, half pressure costs little, a flat tyre keeps puncture_grip, the corner
## sinks, [R] gives a fresh tyre and being put back on the road does not.
##   Godot --headless --fixed-fps 120 --path . --script res://tests/test_puncture.gd    (prints PASS)
const World = preload("res://scripts/world.gd")
const Car = preload("res://scripts/vehicle_m2.gd")
var car
var n := 0
var hole_at := 240
var bad := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, what: String):
	if not ok:
		bad += 1
		print("FAIL ", what)

func run():
	var world = World.new()
	world._setup_input()
	world.free()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	car = Car.new()
	car.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.75, 0))
	root.add_child(car)
	physics_frame.connect(tick)

func tick():
	n += 1
	var w = car._wheels[2]
	if n == hole_at:
		car._puncture(w, 1.0)
	var t := float(n - hole_at) / float(Engine.physics_ticks_per_second)
	if is_equal_approx(t, 1.0):
		check(w.pressure > 0.9 and w.tyre_grip > 0.93, "one second after the hole the tyre still works: %.2f, grip %.2f" % [w.pressure, w.tyre_grip])
	if is_equal_approx(t, 15.0):
		check(w.pressure > 0.4 and w.pressure < 0.6, "about half the air after 15 s: %.2f" % w.pressure)
		check(w.tyre_grip > 0.9 * car._wheels[3].tyre_grip, "half pressure costs under a tenth of the grip: %.2f" % w.tyre_grip)
	if is_equal_approx(t, car.puncture_leak_time):
		check(absf(w.pressure - 0.05) < 0.02, "5%% left at puncture_leak_time: %.3f" % w.pressure)
	if is_equal_approx(t, 55.0):
		check(w.pressure == 0.0, "empty in the end: %.3f" % w.pressure)
		check(absf(w.tyre_grip / car._wheels[3].tyre_grip - car.puncture_grip) < 0.02, "flat grip: %.2f" % w.tyre_grip)
		check(w.drop > 0.04 and w.drop < 0.085, "the corner sinks onto the rim: %.3f m" % w.drop)
		check(car.global_transform.basis.x.y > 0.01, "the car leans toward the flat")
		check(car._wheels[3].pressure == 1.0 and car._wheels[3].drop == 0.0, "the other tyres are untouched")
		car.place_at(car.global_transform)
		check(w.punctured and w.pressure == 0.0, "back on the road keeps the flat")
		car.respawn()
		check(not w.punctured and w.pressure == 1.0 and w.drop == 0.0, "[R] gives a fresh tyre")
		print("PASS" if bad == 0 else "%d FAILED" % bad)
		quit(0 if bad == 0 else 1)
