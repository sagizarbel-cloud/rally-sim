extends SceneTree
# Drive the real car into the barrier at an angle and see whether it holds.
func _initialize() -> void: call_deferred("run")
# Sample continuous coverage independently of the launch search.
func protected_run(space,cl,s:float,signum:float)->float:
	var length:=0.0
	for j in 41:
		var q:Dictionary=cl.point_at(s+j*.5)
		var right:=Vector3(-q.heading.y,0,q.heading.x)*signum
		var edge:Vector3=q.pos+right*q.width*.5
		var rail:=false
		for y in [.45,.20,.70]:
			var a:Vector3=edge+Vector3.UP*y
			var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(a,a+right*1.8,1))
			if not hit.is_empty() and hit.collider.is_in_group("mc_guard"):
				rail=true
				break
		if not rail: break
		length=j*.5
	return length

func run() -> void:
	var world=load("res://main.tscn").instantiate(); root.add_child(world); await process_frame
	var car=world._car; var gen=world._stage_area.gen; var cl: Centreline=gen.centreline
	world.get_node("RoadReset").set_physics_process(false)
	for j in 60: await physics_frame
	var sp=world.get_world_3d().direct_space_state
	var spots:Dictionary={1:[-3680,4440],2:[-3170],3:[860,-1530,-2340,-2800,-3550,-570,-2350,2670,-4620,-5370],4:[1450,-4670,-150,-890,3140],5:[-6870,-150],7:[150,-200,-3730,-5510,6100,3080],8:[-5280,5380,-6140,200],9:[890]}
	var specific:=OS.get_cmdline_user_args().has("--spots")
	var places:Array=spots.get(gen.section,[])
	var failures:=0
	var total:=0
	var success:=0
	for c in [[20.0,15.0],[20.0,30.0],[30.0,20.0],[30.0,45.0],[40.0,30.0]]:
		var held:=0; var over:=[]; var n:=0; var up:=0
		for i in range(places.size() if specific else 8):
			for sgn in [-1.0,1.0]:
				if specific and signf(places[i])!=sgn: continue
				# next spot with a rail in front at 0.5 m height and a drop behind it
				var m:=150.0+i*730.0; var q: Dictionary; var o: Vector3; var sd: Vector3; var ok:=false; var guard:=false
				if specific: m=maxf(0,absf(places[i])-5)
				while m<(absf(places[i])+5 if specific else 6000.0) and not ok:
					q=cl.point_at(gen.timed_start_s+m); o=q.pos; sd=Vector3(-q.heading.y,0,q.heading.x)*sgn
					var e: Vector3=o+sd*(q.width*0.5); var r:=PhysicsRayQueryParameters3D.create(e+Vector3.UP*0.5,e+sd*2.5+Vector3.UP*0.5,1)
					var hit=sp.intersect_ray(r); ok=not hit.is_empty() and hit.collider.collision_layer&4==0
					if ok: guard=hit.collider.is_in_group("mc_guard")
					m+=5.0
				if not ok:
					print("NO RAIL ",m, " side=",sgn)
					continue
				var dir:=(Vector3(q.heading.x,0,q.heading.y)*cos(deg_to_rad(c[1]))+sd*sin(deg_to_rad(c[1]))).normalized()
				car.place_at(Transform3D(Basis(),o+Vector3.UP*0.6).looking_at(o+Vector3.UP*0.6+dir,Vector3.UP)); await physics_frame
				car.linear_velocity=dir*c[0]; var far:=0.0; var crossed:=false; var started:={}
				for t in 180:
					await physics_frame
					var np: Dictionary=cl.nearest_point(car.global_position.x,car.global_position.z); far=maxf(far,absf(np.lateral)-np.width*0.5)
					var side:float=-signf(np.lateral)
					if absf(np.lateral)>np.width*.5 and not started.has(side):
						started[side]=np.s
					if far>=2.0 and not crossed:
						var first:float=started[side]
						var coverage:=protected_run(sp,cl,first,side)
						failures+=int(coverage>=11)
						print("ESCAPE speed=",c," at=",first-gen.timed_start_s," side=",side," covered=",coverage)
						crossed=true
						print("EXIT origin=",m-5," side=",sgn," initial_rail=",guard," same_side=",np.lateral*sgn<0," station=",np.s-gen.timed_start_s," above=",car.global_position.y-cl.point_at(np.s).pos.y)
				n+=1
				if far<2.0: held+=1
				else: over.append("%s%.2f:%.1f" % ["R" if sgn>0 else "L",m/1000.0,far])
				if car.global_transform.basis.y.y<0.5: up+=1
		total+=n
		success+=held
		print("RAM %.0f m/s at %.0f deg: held %d of %d, on its side after %d, past the barrier %s" % [c[0],c[1],held,n,up,str(over)])
	print("RESULT held=",success," attempts=",total," continuous_exits=",failures)
	quit(int(failures>0 or total==0) if specific else int(total!=80 or success!=total))
