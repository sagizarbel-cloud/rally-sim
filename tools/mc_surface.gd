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
	var space := area.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 4
	var gaps := 0
	var bumps := 0
	var steep := 0
	var worst := 0.0
	var verge := 0.0
	var tracks := [0,0,0,0,0]
	var asphalt := 0
	var samples := 0
	var pilot := OS.get_cmdline_user_args().has("--pilot")
	var start := 5750 if pilot else 0
	var end := 6050 if pilot else floori(area.gen.timed_end_s-area.gen.timed_start_s)
	for n in range(start*4,end*4):
		var m := n*0.25
		var s := area.gen.timed_start_s+m
		var p: Dictionary = area.gen.call("section_at",s) if strip else cl.point_at(s)
		var h: Vector2 = p.heading
		var pos: Vector3 = p.pos
		var side := Vector3(-h.y,0,h.x)
		var w: float = p.width*0.5
		var bank: float = p.bank if strip else clampf(area.gen.bank_curvature_at(s)*area.bank_gain,-area.bank_max,area.bank_max)
		var peak := 0.0
		var rise := 0.0
		for signum in [-1,1]:
			var history := PackedFloat32Array([0,0,0,0])
			var panels := 0
			for j in range(-ceili(w*4),33):
				var d := maxf(w+j*0.25,0.0)
				var q := pos+side*d*float(signum)
				var expected := pos.y-bank*d*float(signum)-0.02*d
				ray.from = q+Vector3.UP*32
				ray.to = q-Vector3.UP*32
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					gaps += 1
					if gaps<=5:
						print("Missing collider at ",m," offset ",j*.25*signum)
					continue
				var y: float = hit.position.y
				if j <= 0:
					var error := absf(y-expected)
					samples += 1
					bumps += int(error>0.03)
					peak = maxf(peak,error)
				if j >= 0:
					ray.collision_mask = 8
					var face := space.intersect_ray(ray) if strip else {}
					ray.collision_mask = 4
					panels = ((panels<<1) | int(not face.is_empty() and absf(face.position.y-y)<.025)) & 31
					if j >= 4 and panels==0:
						var change := absf(y-history[j%4])
						rise = maxf(rise,change)
						steep += int(change>0.3)
					history[j%4] = y
			if n%4==0:
				var outer: Vector3 = pos+side*(w+0.35)*float(signum)
				asphalt += int(gm.is_tarmac_at(outer.x,outer.z))
				var line: float = p.line if strip else 0.0
				var wheel := pos+side*(line+0.75*float(signum))
				var adjacent := pos+side*line
				for t in 5:
					car.mc_winter = t*0.25
					tracks[t] += int(gm.grip_at(wheel.x,wheel.z)+0.00001 < gm.grip_at(adjacent.x,adjacent.z))
		worst = maxf(worst,peak)
		verge = maxf(verge,rise)
		if m in [738.0,875.0,930.0,971.0,1302.0,1320.0,1342.0,1437.0,1451.0,1528.0,1550.0,1678.0,1934.0,2078.0,2141.0,4344.0,5844.0,5914.0]:
			print("AT ",m," road=",peak," verge=",rise)
	print("SURFACE samples=",samples," gaps=",gaps," bumps=",bumps," max=",worst," steep=",steep," max_verge=",verge," grip=",tracks," asphalt_verge=",asphalt)
	quit(int(gaps+bumps+steep+asphalt+tracks.max()>0))
