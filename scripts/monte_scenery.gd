extends RefCounted
## Survey footprints, with inferred wall treatment and protective parapets.
var faces := SurfaceTool.new()
var area
var count := 0

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	faces.set_color(color)
	for v in [a,b,c,b,d,c]:
		faces.add_vertex(v)
	count += 1

func build(stage) -> void:
	area = stage
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	_spectators()
	for house in area.gen.buildings:
		_building(house)
	var road: Centreline = area.gen.centreline
	for side in [-1,1]:
		var last := Vector3.ZERO
		var last_type := 0
		for i in range(0,road.sample_count(),2):
			var p: Dictionary = road.point_at(road.s_index(i))
			var h: Vector2 = p.heading
			var outward := Vector3(-h.y,0,h.x)*float(side)
			var edge: Vector3 = p.pos + outward*(p.width*0.5+1.25)
			var hill := edge + outward*4
			var rise: float = area.def.elevation_at(hill.x,hill.z)-p.pos.y
			var kind := 1 if rise < -2.0 else (2 if rise > 3.5 else 0)
			var nearest: Dictionary = area._nearest(edge.x,edge.z)
			if absf(nearest.lateral) < nearest.width*0.5+0.85:
				kind = 0
			edge.y = area.height_at(edge.x,edge.z)
			if kind != 0 and last_type == kind and last.distance_to(edge)<3.0:
				var top := Vector3.UP * (0.72 if kind==1 else 2.1)
				var rim := outward*0.36
				var stone := Color("93887b") if kind==1 else Color("796f63")
				quad(last-Vector3.UP,edge-Vector3.UP,last+top,edge+top,stone)
				quad(last+top,edge+top,last+top+rim,edge+top+rim,Color("c0b8aa"))
				quad(last+rim+top,edge+rim+top,last+rim-Vector3.UP,edge+rim-Vector3.UP,stone)
			last = edge
			last_type = kind
	if count == 0:
		return
	faces.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = faces.commit()
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 n = abs((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz);
	vec2 p = vec2(n.x > n.z ? world.z : world.x, world.y);
	float row = floor(p.y*3.5);
	vec2 courses = p*vec2(1.55,3.5)+vec2(fract(row*0.47),0.);
	vec2 edge = abs(fract(courses)-0.5);
	float mortar = smoothstep(0.43,0.49,max(edge.x,edge.y));
	float stone = fract(sin(dot(floor(courses),vec2(25.7,68.3)))*5471.3);
	vec3 base = pow(COLOR.rgb,vec3(2.2));
	if (abs(COLOR.r-COLOR.g)<0.1 && COLOR.r>0.4 && COLOR.r<0.8 && n.y<0.6) {
		base *= (0.65+stone*0.43)*(1.0-mortar*0.36);
	}
	ALBEDO = base;
	ROUGHNESS = 0.9;
}
"""
	mat.shader = shader
	mi.material_override = mat
	area.add_child(mi)
	mi.create_trimesh_collision()
	var shape: ConcavePolygonShape3D = mi.get_child(0).get_child(0).shape
	shape.backface_collision = true
	_split(mi, mat)

# One mesh for the whole stage is always "in view", so every wall was drawn, and twice more for the
# shadow map, wherever the car was. Same triangles in 90 m pieces: the renderer skips the unseen ones.
func _split(whole: MeshInstance3D, mat: Material) -> void:
	var src := whole.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = src[Mesh.ARRAY_COLOR]
	var cells := {}
	for i in range(0, v.size(), 3):
		var key := Vector2i(floori(v[i].x / 90.0), floori(v[i].z / 90.0))
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	for key in cells:
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		var pc := PackedColorArray()
		for i in cells[key]:
			pv.append_array(v.slice(i, i + 3))
			pn.append_array(n.slice(i, i + 3))
			pc.append_array(c.slice(i, i + 3))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pv
		arr[Mesh.ARRAY_NORMAL] = pn
		arr[Mesh.ARRAY_COLOR] = pc
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var part := MeshInstance3D.new()
		part.name = "Scenery_%d_%d" % [key.x, key.y]
		part.mesh = mesh
		part.material_override = mat
		area.add_child(part)
	whole.mesh = null            # its collision body stays

func _building(house: Array) -> void:
	var ring := PackedVector2Array()
	var floor_y := INF
	var highest := -INF
	for point in house[1]:
		var v := Vector2(point[0],point[1]+area.def.origin.z)
		var np: Dictionary = area._nearest(v.x,v.y)
		if absf(np.lateral)<np.width*0.5+0.5:
			return
		var ground: float = area.height_at(v.x,v.y)
		floor_y = minf(floor_y,ground)
		highest = maxf(highest,ground)
		ring.append(v)
	var roof_y := highest + maxf(2.5,house[0])
	for i in ring.size():
		var a := Vector3(ring[i-1].x,roof_y,ring[i-1].y)
		var b := Vector3(ring[i].x,roof_y,ring[i].y)
		var down := Vector3.DOWN*(roof_y-floor_y+1)
		quad(a,b,a+down,b+down,Color("d6c5a6"))
		var span := a.distance_to(b)
		var axis := a.direction_to(b)
		var inset := axis.cross(Vector3.UP)*0.03
		for j in range(floori(span/3)):
			for level in range(1,floori(house[0]),3):
				var start := a+axis*(j*3+1)+Vector3.DOWN*level
				for off in [inset,-inset]:
					var v: Vector3 = start+off
					quad(v,v+axis,v+Vector3.DOWN*1.4,v+axis+Vector3.DOWN*1.4,Color("394248"))
	faces.set_color(Color("8a6653"))
	for i in Geometry2D.triangulate_polygon(ring):
		faces.add_vertex(Vector3(ring[i].x,roof_y,ring[i].y))

# Observer groups are decorative. Use only flat, unoccupied verge outside
# the surveyed carriageway, with a tape line between spectators and road.
func _spectators() -> void:
	var groups := 0
	var palette := [Color("ac3428"),Color("34485a"),Color("cd852d"),Color("32554c")]
	for i in range(5900,6100,9):
		var p: Dictionary = area.gen.centreline.point_at(i)
		var h: Vector2 = p.heading
		var dir := Vector3(h.x,0,h.y)
		for side in [-1,1]:
			var outwards := Vector3(-h.y,0,h.x)*float(side)
			var base: Vector3 = p.pos + outwards*(p.width*0.5+2.8)
			var on_verge := true
			for offset in [-3,0,3]:
				var test: Vector3 = base + dir*float(offset)
				var np: Dictionary = area._nearest(test.x,test.z)
				if absf(np.lateral)<np.width*0.5+2 or absf(area.height_at(test.x,test.z)-base.y)>0.6:
					on_verge = false
			if not on_verge:
				continue
			var tape := base-outwards*0.85+Vector3.UP
			for j in 12:
				var v := tape+dir*(j*0.5-3.0)
				quad(v,v+dir*0.5,v+Vector3.UP*0.09,v+dir*0.5+Vector3.UP*0.09,Color.WHITE if j%2 else Color("d53024"))
			for j in 5:
				var feet := base+dir*(j-2.0)
				feet.y = area.height_at(feet.x,feet.z)
				for leg in [-0.11,0.11]:
					_column(feet+dir*float(leg),0.85,0.08,0.10,Color("2c3240"))
				_column(feet+Vector3.UP*0.75,0.76,0.26,0.21,palette[(i+j)%4])
				_column(feet+Vector3.UP*1.51,0.22,0.13,0.12,Color("c99876"))
				_column(feet+Vector3.UP*1.69,0.13,0.14,0.065,palette[(i+j+1)%4])
			groups += 1
			if groups >= 3:
				return

func _column(origin: Vector3,height: float,r: float,r2: float,color: Color) -> void:
	var top := origin+Vector3.UP*height
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/8.0)
		var b := a.rotated(Vector3.UP,TAU/8.0)
		quad(origin+a*r,origin+b*r,top+a*r2,top+b*r2,color)
		for v in [top,top+a*r2,top+b*r2]:
			faces.add_vertex(v)
