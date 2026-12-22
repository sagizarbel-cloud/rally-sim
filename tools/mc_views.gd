extends SceneTree
## Fixed, reproducible camera survey. Separate from the physics run.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var car = world._car
	var area = world._stage_area
	var road = area.gen
	car.freeze = true
	car.stage_chunk_budget_ms = 12.0
	world._cam_mode = 1
	world._apply_camera()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.mc-cache/views"))
	var shots := {}
	for metre in range(0,6100,500):
		shots["eye-%04d" % metre] = metre
	shots["hairpin"] = 167
	shots["col"] = 5880
	shots["horizon"] = 5910
	var camera := Camera3D.new()
	camera.far = 26000
	world.add_child(camera)
	for key in shots:
		var s: float = road.timed_start_s + shots[key]
		var p: Vector3 = road.centreline.point_at(s).pos
		var q: Vector3 = road.centreline.point_at(s+4).pos
		var origin := p + Vector3.UP*0.72
		car.global_transform = Transform3D(Basis(),origin).looking_at(origin+q-p,Vector3.UP)
		area.chunks.prime(p)
		if key in ["hairpin","col","horizon"]:
			camera.current = true
			camera.global_position = p + Vector3(0,65,1) if key=="hairpin" else p+Vector3(0,63,45) if key=="col" else p+Vector3(0,85,0)
			camera.look_at(p if key!="horizon" else p+Vector3(170,111,-150))
		for j in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("res://.mc-cache/views/"+key+".png")
		print("CAPTURE ",key)
	quit()
