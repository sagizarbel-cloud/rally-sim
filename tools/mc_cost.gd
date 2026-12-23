extends SceneTree
## Fullscreen, ordinary camera, renderer and game. Sample each 100 m,
## then replay the slowest candidates over a moving window.
var world
var car
var road
var mark := 0
var times := []
var triangles := []

func _initialize() -> void:
	call_deferred("run")

func pass_at(begin: float, span: float, count: int, label: String) -> float:
	times.clear()
	triangles.clear()
	var settle := 38 if count>20 else 5
	for j in range(-settle,count):
		var station := begin+span*maxi(j,0)/count
		var p: Dictionary=road.centreline.point_at(road.timed_start_s+station)
		var eye: Vector3=p.pos+Vector3.UP*.9
		var fwd:=Vector3(p.heading.x,0,p.heading.y)
		car.global_transform=Transform3D(Basis(),eye).looking_at(eye+fwd,Vector3.UP)
		car.linear_velocity=fwd*25.
		await process_frame
		var now:=Time.get_ticks_usec()
		if j>=0:
			times.append((now-mark)*.001)
			triangles.append(RenderingServer.viewport_get_render_info(root.get_viewport_rid(),0,1))
		mark=now
	times.sort()
	triangles.sort()
	print("COST ",label," ",begin," ",span," median=",times[count/2]," p95=",times[int(.95*count)]," tris=",triangles[count/2])
	return times[count/2]

func run() -> void:
	world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	car=world._car
	road=world._stage_area.gen
	car.freeze=true
	world.get_node("RoadReset").set_physics_process(false)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	root.borderless=true
	root.position=DisplayServer.screen_get_position()
	root.size=DisplayServer.screen_get_size()
	root.grab_focus()
	await process_frame
	root.mode=Window.MODE_FULLSCREEN
	await create_timer(1.0).timeout
	# macOS may report a smaller presentation area even in fullscreen.
	# Render the full native scene, then fit the resulting texture.
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size=Vector2i(2880,1800)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var deadline:=Time.get_ticks_msec()+5500
	var stable:=0
	while Time.get_ticks_msec()<deadline and stable<90:
		await process_frame
		var actual:=root.get_texture().get_size()
		if actual==Vector2(2880,1800) and DisplayServer.screen_get_size()==Vector2i(2880,1800):
			stable+=1
		else:
			stable=0
		if Engine.get_process_frames()%120==0:
			print("SETTLE ",actual," ",DisplayServer.screen_get_size()," ",DisplayServer.window_get_size())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rendered := Vector2(root.get_texture().get_image().get_size())
	print("SCREEN ",rendered," window=",DisplayServer.window_get_size()," mode=",DisplayServer.window_get_mode()," scale=",root.scaling_3d_scale)
	if stable<90 or rendered!=Vector2(2880,1800) or DisplayServer.window_get_mode() not in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN] or not is_equal_approx(root.scaling_3d_scale,1.):
		quit(1)
		return
	var stages: Array=[]
	var length: float=road.timed_end_s-road.timed_start_s
	if OS.get_cmdline_user_args().has("--item"):
		for m in [0.,1320.,3000.,5730.]:
			await pass_at(m,120.,110,"item")
	else:
		await pass_at(0,180,230,"start")
		for m in range(0,int(length),100):
			var cost: float=await pass_at(m,15.,12,"scan")
			stages.append([cost,m])
		stages.sort_custom(func(a,b):return a[0]>b[0])
		for j in 3:
			await pass_at(clampf(stages[j][1]-48.,0.,length-110.),110.,210,"heavy")
		if road.section==2:
			await pass_at(1280,440,650,"stack")
			await pass_at(5750,300,475,"col")
	quit()
