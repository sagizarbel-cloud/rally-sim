extends SceneTree
## Matched driver camera. Reuse world-space transforms across builds.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var args := OS.get_cmdline_user_args()
	var tag := "before" if "--before" in args else ("pilot" if "--pilot" in args else "after")
	var path := "res://.mc-cache/"+tag+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var car = world._car
	var area = world._stage_area
	var road = area.gen
	car.freeze = true
	world.get_node("RoadReset").set_physics_process(false)
	car.stage_chunk_budget_ms = 12.0
	world._cam_mode = 1
	world._apply_camera()
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	var poses := "res://.mc-cache/mc-camera.var"
	var frames := {}
	if tag!="before":
		frames = FileAccess.open(poses,FileAccess.READ).get_var()
	var shots := [5750,5825,5910,5975,6050,-1]
	if not "--pilot" in args:
		shots.append_array([930,1320,1430,4340])
		for i in range(0,6100,500):
			shots.append(i)
	var camera := Camera3D.new()
	camera.far = 26000
	world.add_child(camera)
	var rid := root.get_viewport_rid()
	for metre in shots:
		var s: float = road.timed_start_s+float(metre if metre>=0 else 5910)
		var p: Vector3 = road.centreline.point_at(s).pos
		var q: Vector3 = road.centreline.point_at(s+5).pos
		var origin := p+Vector3.UP*0.72
		if tag=="before":
			frames[metre] = Transform3D(Basis(),origin).looking_at(origin+q-p,Vector3.UP)
		car.place_at(frames[metre])
		world._mirror_layer.visible = false
		area.chunks.prime(car.global_position)
		if metre<0:
			camera.current = true
			camera.global_position = car.global_position+Vector3.UP*85.0
			camera.look_at(camera.global_position+Vector3(170,26,-150))
		else:
			world._cockpit_cam.current = true
		for j in 90:
			await process_frame
		var times := PackedFloat32Array()
		var tris := 0
		var t := Time.get_ticks_usec()
		for j in (80 if metre>=5750 or metre<0 else 10):
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now-t)/1000.0)
			t = now
			tris += RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		times.sort()
		await RenderingServer.frame_post_draw
		var label := "%04d" % metre if metre>=0 else "horizon"
		root.get_texture().get_image().save_png(path+label+".png")
		print("VIEW %s %s %.2fms %d tris" % [tag,label,times[times.size()/2],tris/times.size()])
		if tag=="before":
			FileAccess.open(poses,FileAccess.WRITE).store_var(frames)
	quit()
