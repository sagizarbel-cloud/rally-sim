extends SceneTree
## Build every full-detail road collider. Check matching block borders and
## ray-test the carriageway at one-metre intervals, including both edges.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var failed := false
	for index in range(1,10):
		var area := StageArea.new()
		area.def = StageDef.new()
		area.gen = preload("res://scripts/monte_road.gd").new(area.def)
		area.gen.read_section(index)
		area.imported = true
		root.add_child(area)
		if index == 2 and area.gen.ribbon.is_empty():
			preload("res://scripts/monte_scenery.gd").new().build(area)
		var ch := area.chunks
		var cl := area.gen.centreline
		var keys := {}
		var samples := PackedVector3Array()
		for i in cl.sample_count():
			var p := cl.point_index(i)
			var dir: Vector2 = cl.point_at(cl.s_index(i)).heading
			var side := Vector3(-dir.y,0,dir.x)
			var hw := cl.halfwidth_index(i)
			var steps := ceili(hw*2.0)
			for j in range(-steps,steps+1):
				var q := p + side*(hw-0.05)*float(j)/steps
				if area.gen.ribbon.is_empty():
					keys[ch.key_at(q.x,q.z)] = true
				samples.append(q)
		var borders := {}
		var worst := 0.0
		for k in keys:
			ch._pq = ch.chunk_origin(k)+Vector3(1,0,1)
			if not ch._live.has(k):
				ch._build_chunk(k,1)
			ch._sync_collider(k)
			var entry: Dictionary = ch._live[k]
			var heights: PackedFloat32Array = entry.col.shape.map_data
			var n: int = entry.col.shape.map_width
			for j in n:
				for xy in [Vector2i(j,0),Vector2i(j,n-1),Vector2i(0,j),Vector2i(n-1,j)]:
					var id: Vector2i = k*ch.chunk_cells*4+xy*int(ch.chunk_cells*4/(n-1))
					var y := heights[xy.y*n+xy.x]
					worst = maxf(worst,absf(y-borders.get(id,y)))
					borders[id] = y
		await physics_frame
		await physics_frame
		var space := area.get_world_3d().direct_space_state
		var gaps := 0
		var objects := 0
		var max_error := 0.0
		var location := Vector3.ZERO
		for q in samples:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*4,q-Vector3.UP*4))
			if hit.is_empty():
				gaps += 1
			elif hit.collider != area and (hit.collider.collision_layer & 4)==0:
				objects += 1
			else:
				if absf(hit.position.y-q.y)>max_error:
					location = q
					max_error = absf(hit.position.y-q.y)
		print("COLLISION MC%d rays=%d gaps=%d objects=%d seam=%.6f max_crossfall_or_error=%.3f at=%.1f" % [index,samples.size(),gaps,objects,worst,max_error,cl.nearest_point(location.x,location.z).s])
		failed = failed or gaps>0 or objects>0 or worst>0.05
		area.queue_free()
		await process_frame
	quit(1 if failed else 0)
