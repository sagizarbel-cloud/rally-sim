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

# Build an independent probe from the welded collider. Neither material names
# nor runtime collision masks confer an exemption. A retaining course has
# a steep face, a bounded rise, and a nonzero run with an upward-facing normal.
func collect_courses(ch: Node) -> void:
	var tris := PackedVector3Array()
	for obj in ch.get_children():
		if not obj is StaticBody3D or (obj.collision_layer & 4)==0:
			continue
		var cs0 := obj.get_child(0) as CollisionShape3D
		if cs0==null or not cs0.shape is ConcavePolygonShape3D:
			continue
		var points: PackedVector3Array = cs0.shape.get_faces()
		for i in range(0,points.size(),3):
			var a := points[i]
			var b := points[i+1]
			var c := points[i+2]
			var rise := maxf(a.y,maxf(b.y,c.y))-minf(a.y,minf(b.y,c.y))
			if rise<.16 or rise>2.45:
				continue
			var normal := (b-a).cross(c-a).normalized()
			if absf(normal.y)>.707107 or absf(normal.y)<.00001:
				continue
			tris.append(a)
			tris.append(b)
			tris.append(c)
	if tris.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer=16
	body.collision_mask=0
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(tris)
	shape.backface_collision=true
	cs.shape=shape
	body.add_child(cs)
	ch.add_child(body)

# Independent transverse profiles, offset from the bake stations.
# Accumulate a monotone face across every mesh and triangle boundary.
func continuous_faces(gen,space,begin:int,end:int)->int:
	var ray:=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=4
	var bad:=0
	var highest:=0.0
	var station:=0.0
	var side:=0
	var missing:=0
	for i in range(begin,end):
		var m:=i+.37
		var p:Dictionary=gen.section_at(gen.timed_start_s+m)
		var lateral:=Vector3(-p.heading.y,0,p.heading.x)
		for sg in [-1,1]:
			var prev:float=p.pos.y
			var run:=0.0
			var peak:=0.0
			for j in range(floori(p.width*2),floori(p.width*2)+37):
				var v:Vector3=p.pos+lateral*(j*.25*sg)
				ray.from=v+Vector3.UP*32
				ray.to=v-Vector3.UP*32
				var hit:Dictionary=space.intersect_ray(ray)
				if hit.is_empty():
					missing+=1
					break
				var delta:float=hit.position.y-prev
				prev=hit.position.y
				if j*.25<=p.width*.5 or absf(delta)<=.25*sqrt(3.0):
					run=0.
					continue
				run=delta+(run if run*delta>0 else 0.)
				peak=maxf(peak,absf(run))
			if peak>highest:
				highest=peak
				station=m
				side=sg
			if peak>2.5:
				bad+=1
				if bad<=3 or i==3102:
					print("FACE ",m," side=",sg," rise=",peak)
	print("FACES max=",highest," station=",station," side=",side," over_2.5=",bad," missing=",missing)
	return bad+missing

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
	collect_courses(ch)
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
	var faces:=continuous_faces(area.gen,space,start,end) if strip else 0
	if OS.get_cmdline_user_args().has("--faces-only"):
		quit(int(faces>0))
		return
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
					if j>=4:
						var change := absf(y-history[j%4])
						var covered := false
						if change>.30:
							# Crossing the face sideways catches real narrow risers
							# even if all vertical sample rays landed on treads.
							ray.collision_mask=16
							# At either extreme a probe can graze only the
							# toe or coping. Include both ends of the interval.
							for fraction in [.5,.15,.85,.01,.99,.33,.67]:
								ray.from=q
								ray.from.y=lerpf(y,history[j%4],float(fraction))
								ray.to=ray.from-side*float(signum)
								if not space.intersect_ray(ray).is_empty():
									covered=true
									break
							ray.collision_mask=4
						if not covered:
							rise=maxf(rise,change)
							if change>.30:
								steep+=1
								if steep<=8:
									print("BARE ",m," side=",signum," outside=",j*.25," change=",change)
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
	quit(int(faces+gaps+bumps+steep+asphalt+tracks.max()>0))
