extends SceneTree
var world; var car; var area; var cl; var cam: Camera3D
func _initialize(): call_deferred("go")
func arg(n, d):
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+n+"="): return a.get_slice("=",1)
	return d
func go():
	world = load("res://main.tscn").instantiate(); root.add_child(world)
	car = world._car; area = world._stage_area
	RenderingServer.render_loop_enabled=false
	for i in 60: await physics_frame
	cl = area.gen.centreline; Engine.max_physics_steps_per_frame=8; print("PATCH up ",Time.get_ticks_msec())
	cam = Camera3D.new(); cam.fov=70; cam.far=4000; cam.near=0.05; root.add_child(cam)
	for job in arg("jobs","a").split(","): await call("job_"+job)
	quit()
func place(s,lat,ang,v,slide:=0.0):
	var pt: Dictionary = cl.point_at(s); var fw := Vector3(pt.heading.x,0,pt.heading.y); var p: Vector3 = pt.pos+fw.cross(Vector3.UP)*lat
	p.y = area.height_at(p.x,p.z)+0.5; var d := fw.rotated(Vector3.UP,-ang)
	var xf := Transform3D(Basis.looking_at(d.rotated(Vector3.UP,slide)),p)
	car.global_transform=xf; PhysicsServer3D.body_set_state(car.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,xf)
	car.linear_velocity=d*v; car.angular_velocity=Vector3.ZERO; car._prev_vel=d*v
	for w in car.get_wheels(): w.omega=v*cos(slide)/car.wheel_radius
	area.snow.last.clear()
	area.chunks.prime(p)
func tod(i): world._tod=i; world._apply_tod(i)
func run(n):
	for i in n: await physics_frame
func snap(nm, mode:="chase"):
	var f: Vector3 = -car.global_basis.z; var flat := Vector3(f.x,0,f.z).normalized(); var c: Vector3 = car.global_position
	match mode:
		"chase": cam.fov=70; cam.global_position=c-flat*5.6+Vector3.UP*2.0; cam.look_at(c+flat*6+Vector3.UP*0.4)
		"eye": cam.fov=75; cam.global_position=c+car.global_basis*Vector3(-0.0,0.42,-2.3); cam.look_at(cam.global_position+f*10)
		"cockpit": cam.fov=85; cam.global_position=c+car.global_basis*Vector3(-0.35,0.62,0.25); cam.look_at(cam.global_position+f*10+Vector3.DOWN*0.6)
		"bonnet": cam.fov=75; cam.global_position=c+Vector3.UP*1.15-flat*0.2; cam.look_at(cam.global_position+flat*10+Vector3.DOWN*0.8)
		"back": cam.fov=65; cam.global_position=c-flat*3.2+Vector3.UP*2.2; cam.look_at(c-flat*16)
		"side": cam.fov=60; cam.global_position=c+flat.cross(Vector3.UP)*side*5.5+flat*2.5+Vector3.UP*1.9; cam.look_at(c)
		"low": cam.fov=55; cam.global_position=c-flat*4+Vector3.UP*0.9+flat.cross(Vector3.UP)*0.8; cam.look_at(c-flat*9+Vector3.UP*-0.4)
	cam.make_current()
	Engine.time_scale=0.0001
	RenderingServer.render_loop_enabled=true
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/shots/%s.jpg"%nm,0.9)
	RenderingServer.render_loop_enabled=false
	Engine.time_scale=1.0
	print("SHOT ",nm," ",Time.get_ticks_msec())
var side := 1.0
func job_day():
	place(470,0,0,0); await run(200); await snap("day_chase"); await snap("day_eye","eye"); await snap("day_cockpit","cockpit")
func job_even():
	tod(2); place(470,0,0,0); await run(150); await snap("even_chase"); tod(1); await run(5); await snap("morn_chase")
func job_patch():
	var p: Vector3 = area.snow.patches[1]; print("PATCH ",p)
	for q in area.snow.patches:
		if q.z==0: p=q; break
	place(p.x-12,0,0,0); await run(150); await snap("patch_before","eye")
	place(p.x-2,0,0,18); await run(140); await snap("patch_after","back"); await snap("patch_low","low")
func job_drift():
	place(600,0,0,0); await run(150)
	place(560,1.0,0.05,20,0.6); await run(60); await snap("drift_chase"); await run(40); await snap("drift_back","back"); await snap("drift_low","low")
func job_bank():
	place(300,0,0,0); await run(150)
	place(300,2.5,0.3,24); 
	await run(22); side=-1.0; await snap("bank_in","side"); await snap("bank_in_chase")
	await run(160); await snap("bank_end","side"); await snap("bank_end_back","back"); await snap("bank_cockpit","cockpit")
func job_night():
	tod(3); place(470,0,0,0); await run(160); await snap("night_still","eye"); await snap("night_still_chase")
	place(440,0,0,33); await run(45); await snap("night_fast","eye"); await snap("night_fast_cockpit","cockpit"); await snap("night_fast_chase")
func job_t():
	print("JOB ",Time.get_ticks_msec()); place(470,0,0,0); print("PLACED ",Time.get_ticks_msec()); await run(20); print("RAN ",Time.get_ticks_msec()); await snap("t")
func live(n):
	# particles advance only on drawn frames: 8 ticks per drawn frame
	RenderingServer.render_loop_enabled=true
	for i in n: await process_frame
	RenderingServer.render_loop_enabled=false
func job_spray():
	place(560,0,0,0); await run(100)
	place(560,1.0,0.05,24,0.6); await live(9); await snap("spray_drift")
	var p: Vector3
	for q in area.snow.patches:
		if q.z==0: p=q; break
	place(p.x,0,0,0); await run(60)
	place(p.x+5,0,0,24,0.5); await live(9); await snap("spray_fresh")
func job_plough():
	place(300,0,0,0); await run(100)
	place(300,2.0,0.25,24); await live(7); side=-1.0; await snap("plough_side","side"); await snap("plough_chase")
func find(n, out):
	if n is GPUParticles3D and str(n.name).begins_with("Snow"): out.append(n)
	for c in n.get_children(): find(c,out)
func job_dbg():
	place(300,0,0,0); await run(60)
	place(300,2.0,0.25,24)
	RenderingServer.render_loop_enabled=true
	for i in 7:
		await process_frame
		var o := []; find(root,o)
		print("PATCH f",i," n ",o.size()," flow ",area.snow.body_flow," wheels ",car.get_wheels().map(func(w): return snappedf(w.snow_flow,0.001)))
		for n in o: if n.amount_ratio>0.02: print("PATCH   ",n.get_parent().name," ",n.name," r ",n.amount_ratio," em ",n.emitting," vis ",n.is_visible_in_tree()," p ",n.global_position," v ",n.process_material.initial_velocity_max," ld ",n.speed_scale)
	RenderingServer.render_loop_enabled=false
	side=-1.0; await snap("dbg","side")
func job_fresh():
	var p: Vector3
	for q in area.snow.patches:
		if q.z==0: p=q; break
	place(p.x,0,0,0); await run(60)
	place(p.x+5,0,0,24,0.5)
	RenderingServer.render_loop_enabled=true
	for i in 16:
		await process_frame
		if i%4==3: print("PATCH thrown ",area.snow.thrown," t ",area.snow.thrown_time," rates ",root.find_child("SnowSpray",true,false).get_parent().rates, " v ",car.linear_velocity.length())
	RenderingServer.render_loop_enabled=false
	await snap("fresh_chase"); side=1.0; await snap("fresh_side","side")
func job_nfast():
	tod(3); place(470,0,0,0); await run(60)
	place(440,0,0,33); await run(45); await snap("night_fast_cockpit","cockpit"); await snap("night_fast_chase")
	cam.fov=70; var f: Vector3 = -car.global_basis.z
	await snap("night_road","bonnet")
