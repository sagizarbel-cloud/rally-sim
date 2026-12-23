extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var car=world._car
	car.freeze=true
	world.get_node("RoadReset").set_physics_process(false)
	for j in 60:
		await process_frame
	var vp=root.get_viewport_rid()
	for source in [null,world._stage,world._stage_area,car,world]:
		var restore={}
		if source!=null:
			for obj in source.find_children("*","GeometryInstance3D",true,false):
				if obj.cast_shadow!=0 and obj.is_visible_in_tree():
					restore[obj]=obj.cast_shadow
					if source==car or source==world._stage_area:
						print("CAST ",obj.get_path()," ",obj.get_aabb().size)
					obj.cast_shadow=0
		for j in 10:
			await process_frame
		print("SHADOW exclude=",source.name if source!=null else "none"," nodes=",restore.size()," draws=",RenderingServer.viewport_get_render_info(vp,1,2)," tris=",RenderingServer.viewport_get_render_info(vp,1,1))
		for obj in restore:
			obj.cast_shadow=restore[obj]
	quit()
