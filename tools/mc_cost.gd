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
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	for j in 80:
		await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("SCREEN ",root.size," scale=",root.scaling_3d_scale)
	if root.size!=Vector2i(2880,1800) or not is_equal_approx(root.scaling_3d_scale,1.):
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
