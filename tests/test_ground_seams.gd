extends SceneTree
## The car's solid body is dragged along the middle of the road at 94 km/h, its floor pressed into the ground like
## in a hard dip. The seams between ground chunks used to stop it dead and throw it up. No tick may take more than
## MAX_LOSS off its speed, and the ground its body touches must be the ground that is drawn. Prints PASS (about 20 s).
##   GODOT --headless --path . --fixed-fps 120 --script res://tests/test_ground_seams.gd
const RIDES := [["SHAKEDOWN", 1900.0, 2500.0], ["GREECE SHAKEDOWN", 3300.0, 3900.0]]
const SPEED := 26.0                        # m/s
const DEEP := 0.10                         # m the floor is under the road's surface
const MAX_LOSS := 5.0                      # m/s in one tick

var bad := 0

func _initialize():
	call_deferred("go")

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL  ", what)

func go():
	var w = load("res://main.tscn").instantiate()
	root.add_child(w)
	await process_frame
	for r in RIDES:
		w._stage_area.load_stage(r[0])
		await ride(w._car, w._stage_area, r)
	print("PASS the road has no seams" if bad == 0 else "%d FAILED" % bad)
	quit(0 if bad == 0 else 1)

func ride(car, area, r: Array) -> void:
	var cl = area.gen.centreline
	var s: float = r[1]
	car.set_physics_process(false)             # no wheels, no engine: only the solid body
	area.set_physics_process(false)
	for i in 1500:
		area.chunks.update(cl.point_at(s)["pos"])
	area.set_physics_process(true)
	var worst := 0.0
	var worst_s := 0.0
	var caught := 0
	var off := 0.0
	var ticks := 0
	while s < r[2]:
		s += SPEED / 120.0
		ticks += 1
		var p: Vector3 = cl.point_at(s)["pos"]
		var ahead: Vector3 = cl.point_at(s + 1.5)["pos"] - cl.point_at(s - 1.5)["pos"]
		var b := Basis.looking_at(ahead)
		p.y = area.height_at(p.x, p.z)
		car.global_transform = Transform3D(b, p + b.y * (car.body_size.y * 0.5 - DEEP))
		var v := -b.z * SPEED
		car.linear_velocity = v
		car.angular_velocity = Vector3.ZERO
		await physics_frame
		var loss: float = SPEED - car.linear_velocity.dot(-b.z)
		if ticks > 5:
			caught += int(loss > MAX_LOSS)
			if loss > worst:
				worst = loss
				worst_s = s
		if ticks % 60 == 0:
			off = maxf(off, compare(area, p))
	print("  %s %d to %d m: %d ticks caught, worst -%.1f m/s at %.0f m, body ground against drawn ground %.4f m"
			% [r[0], r[1], s, caught, worst, worst_s, off])
	ok(caught == 0, "%s: the road stops the car" % r[0])
	ok(off < 0.02,                         # the physics engine stores heights in steps of a few mm
			"%s: the ground under the body is not the ground under the wheels" % r[0])

## Largest height difference between the two grounds within 15 m of the car.
func compare(area, p: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = area.get_world_3d().direct_space_state
	var d := 0.0
	for i in 12:
		var at := p + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (1.3 * i)
		var y := []
		for layer in [1, 8]:
			var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 30.0, layer)
			var skip: Array[RID] = []
			var hit := {}
			while true:                       # past the trees and rocks, down to the ground
				q.exclude = skip
				hit = space.intersect_ray(q)
				if hit.is_empty() or layer == 8 or hit["collider"] == area:
					break
				skip.append(hit["rid"])
			y.append(hit["position"].y if not hit.is_empty() else 1.0e6 * layer)
		d = maxf(d, absf(y[0] - y[1]))
	return d
