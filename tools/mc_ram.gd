extends SceneTree
# Drive the real car into the barrier at an angle and see whether it holds.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var world=load("res://main.tscn").instantiate(); root.add_child(world); await process_frame
	var car=world._car; var gen=world._stage_area.gen; var cl: Centreline=gen.centreline
	world.get_node("RoadReset").set_physics_process(false)
	for j in 60: await physics_frame
	var sp=world.get_world_3d().direct_space_state
	var total:=0
	var success:=0
	for c in [[20.0,15.0],[20.0,30.0],[30.0,20.0],[30.0,45.0],[40.0,30.0]]:
		var held:=0; var over:=[]; var n:=0; var up:=0
		for i in range(8):
			for sgn in [-1.0,1.0]:
				# next spot with a rail in front at 0.5 m height and a drop behind it
				var m:=150.0+i*730.0; var q: Dictionary; var o: Vector3; var sd: Vector3; var ok:=false; var guard:=false
				while m<6000.0 and not ok:
					q=cl.point_at(gen.timed_start_s+m); o=q.pos; sd=Vector3(-q.heading.y,0,q.heading.x)*sgn
					var e: Vector3=o+sd*(q.width*0.5); var r:=PhysicsRayQueryParameters3D.create(e+Vector3.UP*0.5,e+sd*2.5+Vector3.UP*0.5,1)
					var hit=sp.intersect_ray(r); ok=not hit.is_empty() and hit.collider.collision_layer&4==0
					if ok: guard=hit.collider.is_in_group("mc_guard")
					m+=5.0
				if not ok: continue
				var dir:=(Vector3(q.heading.x,0,q.heading.y)*cos(deg_to_rad(c[1]))+sd*sin(deg_to_rad(c[1]))).normalized()
				car.place_at(Transform3D(Basis(),o+Vector3.UP*0.6).looking_at(o+Vector3.UP*0.6+dir,Vector3.UP)); await physics_frame
				car.linear_velocity=dir*c[0]; var far:=0.0; var crossed:=false
				for t in 180:
					await physics_frame
					var np: Dictionary=cl.nearest_point(car.global_position.x,car.global_position.z); far=maxf(far,absf(np.lateral)-np.width*0.5)
					if far>=2.0 and not crossed:
						crossed=true
						print("EXIT origin=",m-5," side=",sgn," initial_rail=",guard," same_side=",np.lateral*sgn<0," station=",np.s-gen.timed_start_s," above=",car.global_position.y-cl.point_at(np.s).pos.y)
				n+=1
				if far<2.0: held+=1
				else: over.append("%s%.2f:%.1f" % ["R" if sgn>0 else "L",m/1000.0,far])
				if car.global_transform.basis.y.y<0.5: up+=1
		total+=n
		success+=held
		print("RAM %.0f m/s at %.0f deg: held %d of %d, on its side after %d, past the barrier %s" % [c[0],c[1],held,n,up,str(over)])
	quit(int(total!=80 or success!=total))
