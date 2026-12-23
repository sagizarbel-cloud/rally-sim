extends SceneTree
## Driver survey at 500 m, plus the sharpest bend, high point and horizon.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var car = world._car
	var road = world._stage_area.gen
	var name: String = road.title.get_slice(" ",0)
	var path := "res://.mc-cache/views/"+name+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	car.freeze = true
	world.get_node("RoadReset").set_physics_process(false)
	world._cam_mode = 1
	world._apply_camera()
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	var shots := {}
	var high := -INF
	var bend := -1.0
	var length := floori(road.timed_end_s-road.timed_start_s)
	for metre in range(0,length,500):
		shots["eye-%04d" % metre] = metre
	for metre in range(0,length,5):
		var s: float = road.timed_start_s+metre
		var p: Dictionary = road.centreline.point_at(s)
		if p.pos.y>high:
			high=p.pos.y
			shots.high=metre
			shots.horizon=metre
		var angle: float = absf(road.centreline.point_at(s-20).heading.angle_to(road.centreline.point_at(s+20).heading))
		if angle>bend:
			bend=angle
			shots.bend=metre
	shots.finish=length-45
	if name=="MC4":
		shots.tunnel=3520
	if name=="MC1":
		shots.tunnel=1680
	var camera := Camera3D.new()
	camera.far = 26000
	world.add_child(camera)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for key in shots:
		var s: float = road.timed_start_s + shots[key]
		var p: Vector3 = road.centreline.point_at(s).pos
		var q: Vector3 = road.centreline.point_at(s+5).pos
		var origin := p + Vector3.UP*0.72
		car.place_at(Transform3D(Basis(),origin).looking_at(origin+q-p,Vector3.UP))
		world._stage_area.chunks.prime(p)
		if key in ["bend","high","horizon"]:
			camera.current = true
			camera.global_position = p + Vector3(0,65,1) if key=="bend" else p+Vector3(0,45,40) if key=="high" else p+Vector3(0,85,0)
			camera.look_at(p if key!="horizon" else p+Vector3(170,97,-150))
		else:
			world._cockpit_cam.current=true
		for j in (45 if shots[key]==0 else 10):
			await process_frame
		await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png(path+key+".png")
		if err!=OK:
			quit(1)
			return
		print("CAPTURE ",name," ",key," ",shots[key])
	quit()
