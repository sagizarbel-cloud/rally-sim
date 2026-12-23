extends SceneTree
## Compare Jolt to the intended road at independent quarter-metre stations.
class Settings:
	var mc_winter := 0.48
	var mc_damp := 0.8
	var mc_snow := 0.38
	var mc_ice := 0.17
	var mc_clean := 0.55
	var asphalt_grip := 1.45
	var grass_grip := 0.8
	var dirt_grip := 1.1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var area := StageArea.new()
	area.def = StageDef.new()
	area.gen = preload("res://scripts/monte_road.gd").new(area.def)
	var number := 2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mc="):
			number = arg.substr(5).to_int()
	area.gen.read_section(number)
	area.imported = true
	root.add_child(area)
	area.set_process(false)
	area.set_physics_process(false)
	var cl := area.gen.centreline
	var ch := area.chunks
	var strip: bool = not area.gen.ribbon.is_empty()
	if not strip:
		var keys := {}
		for i in cl.sample_count():
			var p := cl.point_index(i)
			for x in [-14,0,14]:
				for z in [-14,0,14]:
					keys[ch.key_at(p.x+x,p.z+z)] = true
		for k in keys:
			ch._pq = ch.chunk_origin(k)+Vector3.ONE
			if not ch._live.has(k):
				ch._build_chunk(k,1)
			ch._sync_collider(k)
		area.collision_layer = 5
	else:
		ch.call("load_test_corridor")
	var car := Settings.new()
	area.car = car
	var gm := GroundMap.new(car)
	gm.areas.append(area)
	await physics_frame
	await physics_frame
	var settings := [0.,.25,.48,.66,.75,1.]
	var losses := [0,0,0,0,0,0]
	for m in floori(area.gen.timed_end_s-area.gen.timed_start_s):
		var p: Dictionary = area.gen.section_at(area.gen.timed_start_s+m)
		var side := Vector3(-p.heading.y,0,p.heading.x)
		for signum in [-1,1]:
			var verge: Vector3 = p.pos+side*float(signum)*(p.width*.5+.35)
			var edge: Vector3 = p.pos+side*float(signum)*(p.width*.5-.2)
			var wheel: Vector3 = p.pos+side*(p.line+.75*signum)
			for i in settings.size():
				car.mc_winter = settings[i]
				var g := gm.grip_at(verge.x,verge.z)
				var limit := minf(gm.grip_at(edge.x,edge.z),minf(gm.grip_at(wheel.x,wheel.z),gm.grip_at(p.pos.x,p.pos.z)))
				losses[i] += int(g>=limit or g<=0)
	print("VERGE MC",number," weather=",settings," failures=",losses)
	quit(int(losses.max()>0))
