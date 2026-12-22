extends SceneTree
## Export the exact stations the game uses, including the timing gates.
func _initialize() -> void:
	for i in range(1,10):
		var road = preload("res://scripts/monte_road.gd").new(StageDef.new())
		road.read_section(i)
		var cl: Centreline = road.centreline
		var file := FileAccess.open("res://.mc-cache/MC%d.csv" % i,FileAccess.WRITE)
		for j in cl.sample_count():
			var p: Vector3 = cl.point_index(j) - road.def.origin
			file.store_line("%.6f,%.6f,%.6f,%.6f,%.6f" % [p.x,-p.z,p.y,cl.s_index(j),cl.halfwidth_index(j)*2])
		file.close()
	quit()
