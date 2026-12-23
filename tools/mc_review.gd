extends SceneTree
var world; var area; var cl; var cam; var tag; var dir; var poses:={}
func _initialize() -> void: call_deferred("run")
func at(km: float) -> Dictionary: return cl.point_at(area.gen.timed_start_s+km*1000.0)
func shot(name: String, eye: Vector3, look: Vector3, fov:=65.0) -> void:
	world._car.global_transform=Transform3D(Basis(),eye+Vector3.UP*60.0); area.chunks.prime(eye)
	cam.fov=fov; cam.current=true; cam.global_position=eye; cam.look_at(look)
	for j in 24: await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image(); im.resize(1440,int(1440.0*im.get_height()/im.get_width()),Image.INTERPOLATE_LANCZOS); im.save_jpg(dir+"/"+name+".jpg",0.9); print("SHOT ",name)
func spot(km: float, lat: float, up: float) -> Vector3:
	var a: Dictionary=at(km); return a.pos+Vector3(-a.heading.y,0,a.heading.x)*lat+Vector3.UP*up
func run() -> void:
	tag="new"
	world=load("res://main.tscn").instantiate(); root.add_child(world); await process_frame
	Engine.max_fps=0; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	area=world._stage_area; cl=area.gen.centreline; world._car.freeze=true; world.get_node("RoadReset").set_physics_process(false); world._car.stage_chunk_budget_ms=12.0
	cam=Camera3D.new(); cam.far=25000; world.add_child(cam)
	for n in world.find_children("*","CanvasLayer",true,false): n.visible=false
	for j in 60: await process_frame
	var section: int=area.gen.section
	dir=ProjectSettings.globalize_path("res://.mc-cache/after/MC"+str(section))
	DirAccess.make_dir_recursive_absolute(dir)
	var default_weather: float=world._car.mc_winter
	if section!=2:
		var stations: Array={1:[.19,1.68,3.04],3:[.45,2.84,4.85],4:[1.72,3.52,5.47],5:[.45,3.98,6.71],6:[.2,3.1,5.82],7:[1.28,3.5,6.42],8:[.42,3.47,6.4],9:[.7,4.,8.04]}[section]
		for w in [default_weather,.75]:
			world._car.mc_winter=w
			for km in stations:
				var forward: float=.004 if section==4 and km==1.72 else .018
				await shot("w%.2f_km%.2f"%[w,km],spot(km,0,1.55),spot(km+forward,0,1.55-forward*66.67))
		world._car.mc_winter=default_weather
		world._apply_tod(2)
		var sunset: float=stations[2] if section in [1,4] else stations[1]
		await shot("evening",spot(sunset,0,1.55),spot(sunset+.018,0,.35))
		world._apply_tod(3)
		await shot("night",spot(sunset,0,1.55),spot(sunset+.018,0,.35))
		quit()
		return
	if section==2:
		var L:=[["rockwall_0930",spot(.914,1.2,2),spot(.930,-7,0)],["legcliff_1320",spot(1.308,-.5,2),spot(1.320,-5,0)],["wall_1430",spot(1.436,-1,2.2),spot(1.426,-4.3,0)],["wall_1430_top",spot(1.4255,-2,30),spot(1.426,-4.3,0)],["bump_4344",spot(4.334,1.6,.8),spot(4.344,2.4,0)],["bump_5910",spot(5.898,0,1.6),spot(5.914,1,0)],["hairpin_top_1595",spot(1.594,.2,55),spot(1.595,0,0)],["hairpin_road_1595",spot(1.570,0,1.5),spot(1.600,0,0)],["mountains_col",spot(5.91,0,85),spot(5.91,0,85)+Vector3(170,26,-150)],["mountains_open",spot(4.0,0,60),spot(4.0,0,60)+Vector3(200,10,-60)],["col_buildings",spot(5.770,0,2.5),spot(5.799,0,0)],["start_buildings",spot(.125,0,2.5),spot(.150,-3,0)],["eye_5750",spot(5.750,0,1.2),spot(5.780,0,.6)],["eye_3000",spot(3.0,0,1.2),spot(3.03,0,.6)],["eye_2217",spot(2.205,-.5,1.6),spot(2.217,4,0)]]
		for v in L: poses[v[0]]=[v[1],v[2]]
	for k in poses: await shot(k,poses[k][0],poses[k][1])
	if tag=="new":
		for i in 5: await shot("move_%d"%i,spot(3.30+i*.006,0,1.2),spot(3.34+i*.006,0,.8))
		world._car.mc_winter=.75; for j in 40: await process_frame
		await shot("ice_line_3000",spot(3.0,0,1.6),spot(3.02,0,0)); await shot("ice_line_top",spot(3.02,0,16),spot(3.03,0,0)); world._car.mc_winter=0.0; for j in 40: await process_frame
		await shot("dash_dry_0300",spot(.3,0,1.6),spot(.32,0,0)); world._car.mc_winter=.48
	for w in [.48,.75,1.]:
		world._car.mc_winter=w
		for km in [1.55,3.,5.70]:
			await shot("weather%.2f_km%.2f"%[w,km],spot(km,0,1.8),spot(km+.02,0,0))
	world._car.mc_winter=.48
	world._apply_tod(2)
	await shot("evening",spot(5.75,0,1.5),spot(5.78,0,.6))
	world._apply_tod(3)
	await shot("night",spot(5.75,0,1.5),spot(5.78,0,.6))
	world._apply_tod(0)
	world._sun.rotation_degrees=Vector3(-19,37,0)
	world._sun.light_color=Color("ffebd1")
	# the real cockpit view, car on the road
	for layer in [0,1]:
		var q:=at(5.70); world._car.global_transform=Transform3D(Basis(),q.pos+Vector3.UP*.5).looking_at(q.pos+Vector3.UP*.5+Vector3(q.heading.x,0,q.heading.y),Vector3.UP); area.chunks.prime(q.pos); world._cam_mode=layer; world._apply_camera()
		world._car.freeze=false; for j in 120: await process_frame
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image(); im.resize(1440,int(1440.0*im.get_height()/im.get_width()),Image.INTERPOLATE_LANCZOS); im.save_jpg(dir+"/car_%s.jpg"%["chase","cockpit"][layer],0.9)
	print("DONE"); quit()
