extends SceneTree
## Exercise the actual OptionButton, including the deferred physics-tick change.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var pickers=[]
	for node in world.find_children("*","HBoxContainer",true,false):
		if node.get_script()==preload("res://scripts/map_picker.gd"):
			pickers.append(node)
	if pickers.size()!=2:
		printerr("Missing menu rows")
		quit(1)
		return
	var area=world._stage_area
	for number in [3,1,4,8,7,5,6,9,2]:
		var old=weakref(area.chunks)
		var sky=world._env.sky
		var pick=pickers[number%2].pick
		pick.select(2+number)
		pick.item_selected.emit(2+number)
		for j in 4:
			await physics_frame
			await process_frame
		var dist: float=world._car.global_position.distance_to(area.spawn_transform().origin)
		var ok: bool=old.get_ref()==null and world._env.sky!=sky and area.gen.section==number and dist<3.0
		ok=ok and is_equal_approx(world._car.mc_winter,.66 if number>=5 else .48)
		print("PICK MC",number," ok=",ok," winter=",world._car.mc_winter," skyline=",area.gen.ridge," spawn=",dist)
		if not ok:
			quit(1)
			return
	quit()
