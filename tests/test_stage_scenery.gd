extends SceneTree
## SHAKEDOWN's scenery: boards at the right distance and side, people with room round them, stones off the road.
##   Godot --headless --path . --script res://tests/test_stage_scenery.gd

var fails := 0

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL  ", what)

func _init() -> void:
	change_scene_to_file("res://main.tscn")
	for i in range(8):
		await process_frame
	var w = current_scene
	var area = w._stage_area
	var sc = area.scenery
	var cl = area.gen.centreline
	# --- boards
	var stops: Array = w.get_node("PaceNotes").notes_of("SHAKEDOWN").filter(func(c): return bool(c.get("stop", false)))
	ok(sc.boards.size() >= 3, "only %d boards" % sc.boards.size())
	var marked := {}
	for b in sc.boards:
		var next: Dictionary = stops.filter(func(c): return float(c["s0"]) > float(b["s"]))[0]
		ok(absf(float(next["s0"]) - float(b["s"]) - float(b["m"])) < 0.01, "board %d at %.0f is not %d m from its bend" % [b["m"], b["s"], b["m"]])
		ok(StageScenery.heavy(next), "a board for a bend that is not a hairpin, a 1 or a 2, at %.0f m" % next["s0"])
		marked[next["s0"]] = marked.get(next["s0"], []) + [b["m"]]
		var at: Vector3 = (b["xf"] as Transform3D).origin
		var np: Dictionary = cl.nearest_point(at.x, at.z)
		var out: float = absf(float(np["lateral"])) - float(np["width"]) * 0.5
		ok(out > 1.5 and out < 2.6, "board at %.0f stands %.1f m from the road" % [b["s"], out])
		ok(absf(at.y - area.height_at(at.x, at.z)) < 0.01, "board at %.0f is not on the ground" % b["s"])
		# the bend turns away from the board: the bend's middle, seen from its start, lies on the other side
		var p0: Dictionary = cl.point_at(next["s0"])
		var p1: Dictionary = cl.point_at(next["s1"])
		var turn: float = (p0["heading"] as Vector2).cross(p1["heading"])       # > 0 turns right (x right, z toward you)
		ok(turn * float(b["side"]) > 0.0, "board at %.0f is on the inside of its bend" % b["s"])
	for c in stops:
		print("  braking bend at %5.0f m  %-34s boards %s" % [c["s0"], c["display"], marked.get(c["s0"], [])])
	# --- a board goes over when the car hits it, and stands again when the car is far off
	var car = w._car
	car.freeze = true
	w.get_node("RoadReset").set_physics_process(false)
	w.set_physics_process(false)
	area.set_physics_process(false)
	var hit: Dictionary = sc.boards[0]
	car.global_position = (hit["xf"] as Transform3D).origin + Vector3(0, 0.5, 0)
	for i in range(60):
		sc._physics_process(1.0 / 120.0)
	ok(float(hit["down"]) == 1.0, "the board did not fall")
	ok(sc.boards.filter(func(b): return float(b["down"]) > 0.0).size() == 1, "another board fell too")
	car.global_position += Vector3(0, 0, 900)
	sc._physics_process(1.0 / 120.0)
	ok(float(hit["down"]) == 0.0, "the board did not stand up again")
	# --- spectators
	ok(sc.sites.size() >= 6, "only %d groups of spectators" % sc.sites.size())
	for g in sc.sites:
		print("  spectators at %5.0f m, %.1f m from the road, %s" % [g["s"], g["gap"], "outside" if g["gap"] > 7.0 else "inside or straight"])
	for grp in sc.get_node("Spectators").get_children():
		var mm: MultiMesh = (grp.get_child(0) as MultiMeshInstance3D).multimesh
		for i in range(mm.instance_count):
			var at: Vector3 = (grp as Node3D).position + mm.get_instance_transform(i).origin
			var np: Dictionary = cl.nearest_point(at.x, at.z)
			ok(absf(float(np["lateral"])) - float(np["width"]) * 0.5 > 5.5, "a spectator stands %.1f m from the road" % (absf(float(np["lateral"])) - float(np["width"]) * 0.5))
			var k: Vector2i = area.chunks.key_at(at.x, at.z)
			for t in area.chunks.forest.chunk_trees(k, area.chunks.chunk_origin(k), area.chunks.span)["trunks"]:
				ok(Vector2(t.x - at.x, t.z - at.z).length() > 1.2, "a spectator stands in a tree")
	# --- plants and stones: same ones every time, on the ground, off the road
	var solid := 0
	for s in [600.0, 1900.0, 3400.0]:
		var p: Vector3 = cl.point_at(s)["pos"]
		var k: Vector2i = area.chunks.key_at(p.x, p.z)
		var got: Array = []
		for run in range(2):
			if area.chunks._live.has(k):
				area.chunks._unload(k)
			for ck in area.chunks._cache.keys():
				area.chunks._evict(ck)
			area.chunks._drain_task()
			area.chunks._build_chunk(k, 1)
			var t0 := Time.get_ticks_msec()
			while not sc._jobs.is_empty() and Time.get_ticks_msec() - t0 < 5000:
				sc.settle()
			var mi: Node = area.chunks._live[k]["mi"]
			var pl := mi.get_node_or_null("Plants") as MultiMeshInstance3D
			ok(pl != null, "no plants at %.0f m" % s)
			got.append([pl.multimesh.buffer if pl != null else null, area.chunks._live[k]["rocks"]])
			if run == 1 and pl != null:
				solid += (got[1][1] as PackedVector4Array).size()
				print("  chunk at %.0f m: %d plants, %d solid stones" % [s, pl.multimesh.instance_count, (got[1][1] as PackedVector4Array).size()])
				for i in range(0, pl.multimesh.instance_count, 7):
					var at: Vector3 = pl.multimesh.get_instance_transform(i).origin
					var smp: Vector3 = area.sample_at(at.x, at.z)
					ok(smp.z > 0.2, "a plant grows on the road")
					ok(absf(at.y - smp.x) < 0.35, "a plant is %.2f m off the ground" % (at.y - smp.x))
				for r in got[1][1]:
					ok(area.sample_at(r.x, r.z).z > 4.0, "a solid stone lies %.1f m from the road" % area.sample_at(r.x, r.z).z)
		ok(got[0] == got[1], "the same chunk grew differently the second time")
	ok(solid > 0, "no solid stones in three chunks")
	# --- young trees and bushes: there at every detail level (they must not appear in front of the car), off the road
	var young := 0
	for s in range(200, int(cl.length()) - 200, 400):
		var p: Vector3 = cl.point_at(float(s))["pos"]
		var k: Vector2i = area.chunks.key_at(p.x, p.z)
		var o: Vector3 = area.chunks.chunk_origin(k)
		var g: Dictionary = area.chunks.forest.chunk_trees(k, o, area.chunks.span)
		for kind in ["birch", "bush"]:
			young += g[kind][0].size()
			for t in g[kind][0]:
				var ed: float = area.sample_at(t.origin.x, t.origin.z).z
				ok(ed >= (area.chunks.forest.clearance if kind == "birch" else 3.0), "a %s stands %.1f m from the road" % [kind, ed])
		for t in g["trunks"]:
			ok(area.sample_at(t.x, t.z).z >= area.chunks.forest.clearance, "a solid trunk stands %.1f m from the road" % area.sample_at(t.x, t.z).z)
		for lod in [1, 2, 4]:
			var host := Node3D.new()
			area.chunks.forest.attach(host, g, lod)
			for kind in [["birch", "BirchesFar"], ["bush", "BushesFar"]]:
				var far := host.get_node_or_null(kind[1]) as MultiMeshInstance3D
				ok((far.multimesh.instance_count if far != null else 0) == g[kind[0]][0].size(), "%s missing at detail level %d" % [kind[0], lod])
			host.free()
	ok(young > 100, "only %d birches and bushes" % young)
	print("  %d birches and bushes along the road" % young)
	print("PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
