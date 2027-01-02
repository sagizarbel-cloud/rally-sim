extends SceneTree
## GREECE SHAKEDOWN: switching to it and back, the narrow road, the bank and the valley, and the tree wall.
##   Godot --headless --path . --script res://tests/test_greece_shakedown.gd

var fails := 0

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		if fails < 25:
			print("FAIL  ", what)

func _init() -> void:
	change_scene_to_file("res://main.tscn")
	for i in range(8):
		await process_frame
	var w = current_scene
	var area = w._stage_area
	var tt = w._time_trial
	var car = w._car
	var pn = w.get_node("PaceNotes")
	# --- there and back again
	var old_road: int = area.gen.centreline.fingerprint()
	car.stage_sinuosity = 0.8                       # a slider moved on SHAKEDOWN must be there again afterwards
	area._last_params = area._params()
	area.def.sinuosity = 0.8
	tt._switch_circuit(tt.NAMES.find("GREECE SHAKEDOWN"))
	var t0 := Time.get_ticks_msec()
	while area.def.name == "SHAKEDOWN" and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	for i in range(3):
		await physics_frame
	print("  loaded in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	ok(area.def.name == "GREECE SHAKEDOWN" and tt.active_info()["name"] == "GREECE SHAKEDOWN", "the stage was not loaded")
	ok(tt.centrelines[3] == null and tt.centrelines[4] == area.gen.centreline, "the lap timer holds the wrong road")
	ok(pn.notes_of("GREECE SHAKEDOWN").size() > 10 and pn.notes_of("SHAKEDOWN").is_empty(), "the co-driver reads the wrong road")
	ok(float(car.stage_elevation) == 1.0, "the sliders do not show the loaded stage")
	var at0: Dictionary = area.gen.centreline.nearest_point(car.global_position.x, car.global_position.z)
	ok(absf(float(at0["s"]) - area.gen.timed_start_s + 45.0) < 8.0 and absf(float(at0["lateral"])) < 1.5, "the car is not at the start")
	area.set_physics_process(false)
	var cl = area.gen.centreline
	var hill = area.hill
	# --- the road: about half SHAKEDOWN's 7.5 m, wider in the bends
	var straight: Array = []
	var bend: Array = []
	for s in range(int(area.gen.timed_start_s) + 20, int(area.gen.timed_end_s) - 20, 3):
		var p: Dictionary = cl.point_at(s)
		if absf(float(p["curvature"])) < 0.004:
			straight.append(float(p["width"]))
		elif absf(float(p["curvature"])) > 0.02:
			bend.append(float(p["width"]))
	straight.sort()
	bend.sort()
	print("  road %.1f m wide on the straights, %.1f m in the bends, %.1f m at most" % [straight[straight.size() / 2], bend[bend.size() / 2], bend[-1]])
	ok(straight[straight.size() / 2] > 3.4 and straight[straight.size() / 2] < 4.3, "the straights are not half as wide")
	ok(bend[bend.size() / 2] > straight[straight.size() / 2] + 0.8, "the bends are not wider")
	# --- the pace: every grade is there, and no one or two of them make up the stage
	var grades := {}
	var bends := 0
	for c in pn.notes_of("GREECE SHAKEDOWN"):
		if int(c["dir"]) != 0:
			grades[int(c["sev"])] = int(grades.get(int(c["sev"]), 0)) + 1
			bends += 1
	print("  bends by grade (0 = hairpin): ", grades)
	ok(int(grades.get(0, 0)) == 3, "not three hairpins")
	for g in range(1, 7):
		ok(int(grades.get(g, 0)) >= 2, "fewer than two bends of grade %d" % g)
	ok(int(grades.get(3, 0)) + int(grades.get(4, 0)) < bends * 0.45, "every turn is a 3 or a 4")
	for s in range(200, int(cl.length()) - 200, 10):
		var k0: float = area.gen.bank_curvature_at(s)
		if absf(k0) > 0.03:
			ok(hill.apron_at(s, -signf(k0)) > 0.5 and hill.apron_at(s, signf(k0)) == 0.0, "no room at the apex at %d m" % s)
	# --- bank on one side, valley on the other; the road itself without steps
	var sides := {1.0: 0, -1.0: 0}
	var step_max := 0.0
	var step_at := 0
	for s in range(200, int(cl.length()) - 200, 10):
		var p: Dictionary = cl.point_at(s)
		var pos: Vector3 = p["pos"]
		var hd: Vector2 = p["heading"]
		var half: float = float(p["width"]) * 0.5
		var last := INF
		for c in range(-20, 21):
			var lat: float = half * float(c) / 20.0
			var y: float = area.height_at(pos.x + hd.y * lat, pos.z - hd.x * lat)
			if last != INF:
				var slope: float = absf(y - last) / (half / 20.0)
				if slope > step_max:
					step_max = slope
					step_at = s
			last = y
		if absf(hill.up_at(s)) < 0.95:
			continue
		var side: float = hill.bank_side(s)
		sides[side] += 1
		var bank := Vector3(pos.x + hd.y * side * (half + 5.0), 0, pos.z - hd.x * side * (half + 5.0))
		var fall := Vector3(pos.x - hd.y * side * (half + 9.0), 0, pos.z + hd.x * side * (half + 9.0))
		if area.sample_at(bank.x, bank.z).z > 4.9:       # not where another leg of the road is nearer
			ok(area.height_at(bank.x, bank.z) > pos.y + 1.0, "no bank at %d m" % s)
		if area.sample_at(fall.x, fall.z).z > 8.9:
			ok(area.height_at(fall.x, fall.z) < pos.y - 1.5, "no valley at %d m" % s)
	print("  hill on the left for %d m, on the right for %d m; steepest cross slope of the road %.0f %% at %d m" % [sides[1.0] * 10, sides[-1.0] * 10, step_max * 100.0, step_at])
	ok(step_max < 0.35, "a step across the road")
	# --- the wall
	var span: float = area.chunks.span
	var trees := 0
	var near := 0
	var closest := 99.0
	for k in area.chunks.forest._wall:
		var rec: Dictionary = area.chunks.forest.chunk_trees(k, area.chunks.chunk_origin(k), span)
		for t in rec["trunks"]:
			var e: float = area.sample_at(t.x, t.z).z
			trees += 1
			near += int(e < 3.0)
			closest = minf(closest, e)
	print("  %d solid trunks, %d of them within 3 m of the gravel, closest %.1f m; longest view %.0f m" % [trees, near, closest, hill.longest_sight()])
	ok(closest >= 1.5 and near > 300, "the trees are not where they should be")
	for b in area.scenery.boards:
		var at: Vector3 = (b["xf"] as Transform3D).origin
		ok(area.sample_at(at.x, at.z).z > 0.6, "a board stands on the road")
	# --- the ground between the grid's fourth points is blended, and only out of sight
	var worst := 0.0
	for s in range(300, 4700, 40):
		var pos: Vector3 = cl.point_at(s)["pos"]
		for dz in range(-34, 35, 3):
			for dx in range(-34, 35, 3):
				var gx: int = int(pos.x / area._cs) + dx
				var gz: int = int(pos.z / area._cs) + dz
				var a: Vector3 = area.lattice_at(gx, gz)
				var b: Vector3 = area.sample_at(float(gx) * area._cs, float(gz) * area._cs)
				if b.z < 14.0:
					worst = maxf(worst, absf(a.x - b.x))
	ok(worst < 1e-4, "the ground is off by %.3f m where the trees stand" % worst)
	# --- back
	tt._switch_circuit(3)
	while area.def.name != "SHAKEDOWN":
		await process_frame
	await physics_frame
	ok(float(car.stage_sinuosity) == 0.8 and float(car.stage_elevation) == 0.6, "SHAKEDOWN's sliders were not put back")
	ok(area.hill == null and tt.centrelines[4] == null, "something of the other stage is left")
	car.stage_sinuosity = 0.85
	var p: Array = area._params()
	area._regenerate(p)
	ok(area.gen.centreline.fingerprint() == old_road, "SHAKEDOWN is not the road it was")
	print("PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
