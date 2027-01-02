extends SceneTree
## Every car lands on its roof, its sides, and tumbles through the air onto flat ground. The roof must not sink
## into the ground, and each hit must be traceable to a named part. Prints PASS (about 5 s).
##   GODOT --headless --path . --fixed-fps 120 --script res://tests/test_car_collision.gd
const Car = preload("res://scripts/vehicle_m2.gd")
const CASES := {"roof": 180.0, "left side": 90.0, "right side": -90.0, "tumble": 0.0}
const SINK_M := 0.12                       # mirrors, aerial and wing ends are not solid

var runs := []
var tick := 0
var bad := false

func _initialize():
	call_deferred("go")

func go():
	# Standalone cars poll actions that the main scene normally registers.
	var world = preload("res://scripts/world.gd").new()
	world._setup_input()
	world.free()
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	b.add_child(cs)
	root.add_child(b)
	var n := 0
	for model in 4:
		for c in CASES:
			var car = Car.new()
			car.car_model = model
			var at := Vector3((n % 4) * 150.0 - 300.0, 0.0, (n / 4) * 60.0 - 100.0)
			n += 1
			car.spawn_transform = Transform3D(Basis(), at + Vector3.UP)
			root.add_child(car)
			car.contact_monitor = true
			car.max_contacts_reported = 8
			car.global_transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(CASES[c])), at + Vector3.UP * 1.6)
			if c == "tumble":                      # thrown through the air sideways at 54 km/h, turning over
				car.global_position = at + Vector3.UP * 2.5
				car.linear_velocity = Vector3(15, 0, 0)
				car.angular_velocity = Vector3(0, 0, -4)
			var pts := PackedVector3Array()
			gather(car, car, pts)
			var parts := {}
			car.body_shape_entered.connect(func(_r, _b, _bs, mine):
				parts[str(car.shape_owner_get_owner(car.shape_find_owner(mine)).name)] = true)
			runs.append({"car": car, "what": "model %d, %s" % [model, c], "pts": pts, "parts": parts,
				"sink": 0.0, "up": 1.0, "top": 0.0, "case": c})

## Points of the solid-looking body: no wheels, no cockpit, no mirrors or aerial (outside the roof's width).
func gather(node: Node, car, pts: PackedVector3Array) -> void:
	for ch in node.get_children():
		if car._wheels.any(func(w): return w.vis == ch):
			continue
		if ch is MeshInstance3D and ch.mesh != null:
			var xf: Transform3D = car.global_transform.affine_inverse() * ch.global_transform
			for s in ch.mesh.get_surface_count():
				var v: PackedVector3Array = ch.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, v.size(), 7):
					var p := xf * v[i]
					if p.y > -0.2 and (absf(p.x) < 0.90 or p.y < 0.45) and p.y < 1.12:
						pts.append(p)
		gather(ch, car, pts)

func _physics_process(_d):
	if runs.is_empty():
		return false
	tick += 1
	for r in runs:
		var xf: Transform3D = r.car.global_transform
		r.up = minf(r.up, xf.basis.y.y)
		r.top = maxf(r.top, xf.origin.y)
		if tick % 6 == 0 or tick == 599:
			var low := INF
			for p in r.pts:
				low = minf(low, xf.origin.y + xf.basis.x.y * p.x + xf.basis.y.y * p.y + xf.basis.z.y * p.z)
			r.sink = maxf(r.sink, -low)
			r["rest"] = -low
	if tick < 600:
		return false
	for r in runs:
		var v: float = r.car.linear_velocity.length()
		var ok: bool = r.rest < SINK_M and r.sink < SINK_M + 0.08 and r.top < 4.0 and v < 1.0 \
			and (r.case != "tumble" or r.up < 0.0) and (r.case != "roof" or r.parts.has("SolidRoof"))
		bad = bad or not ok
		print("%s %-20s in the ground at rest %.2f m, worst %.2f m, highest %.1f m, still moving %.1f m/s, up %.2f, hit %s" % [
			"ok  " if ok else "FAIL", r.what, maxf(r.rest, 0.0), r.sink, r.top, v, r.car.global_transform.basis.y.y, r.parts.keys()])
	print("FAIL" if bad else "PASS roof and sides are solid on every car")
	quit(1 if bad else 0)
	return false
