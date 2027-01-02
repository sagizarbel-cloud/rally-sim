extends RefCounted
## Static samples belong to the global terrain lattice. Only the road builder
## projects to the centreline. Rays interpolate the same two triangles as the GPU.
var area
var grid := {}
var patches: Array[Vector3] = [] # start, length, side (0 spans both)
var cell: float
var track: float
var road := 0.035
var fresh := 0.20
var bank := 0.54

func _init(a):
	area = a
	cell = a._cs
	track = a.gen.line_half_car_m
	var rng := RandomNumberGenerator.new()
	rng.seed = a.def.seed
	var cl = a.gen.centreline
	var spacing: float = (a.gen.timed_end_s - a.gen.timed_start_s) / 11.0
	for i in 11:
		var best := INF
		var start := -1.0
		var span := rng.randf_range(48, 66)
		# Prefer sheltered hollows within each sector. Reject approaches to
		# tight turns (including a 60 m buffer beyond the drift).
		for j in 16:
			var s: float = a.gen.timed_start_s + spacing * (i + rng.randf_range(0.14, 0.65))
			var score: float = cl.point_at(s + span * 0.5).pos.y
			for k in range(0, int(span) + 65, 4):
				if absf(cl.point_at(s + k).curvature) > 1.0 / 22.0:
					score = INF
					break
			if score < best:
				best = score
				start = s
		if start >= 0:
			patches.append(Vector3(start, span, [0,1,0,-1][i%4]))

func sync(car) -> void:
	road = car.snow_road
	fresh = car.snow_fresh
	bank = car.snow_bank
	area.chunks._set_u("depths", Vector3(road, fresh, bank))

func vertex(x: float, z: float, edge: float, line: float) -> Vector4:
	var key := Vector2i(roundi(x/cell), roundi(z/cell))
	var v := Vector4(0.88, 0, 10, 0)
	if edge < 9.0:
		var np: Dictionary = area._nearest(x,z)
		var s: float = np.s
		var bend := clampf(area.gen.bank_curvature_at(s) / area.def.max_curvature(), -1, 1)
		var ridge := smoothstep(-0.45, 1.65, edge)
		var lee := maxf(0, signf(np.lateral)*bend)
		var crest := 1.0 + 0.28*lee + 0.09*sin(s*0.83) + 0.06*cos(s*1.7)
		v = Vector4(ridge * lerpf(crest, 0.88, smoothstep(2,6,edge)), 0, line, absf(bend))
		for p in patches:
			var d := minf(s-p.x,p.x+p.y-s)
			if d > 0:
				v.y = smoothstep(0,7,d) * (1.0 if p.z == 0 else smoothstep(-1,1,np.lateral*p.z))
				break
	grid[key] = v
	return v

func profile(p: Vector2) -> Vector4:
	var uv := p / cell
	var k := Vector2i(uv.floor())
	var f := uv - Vector2(k)
	var a := Vector4(0.88,0,10,0)
	var b: Vector4 = grid.get(k+Vector2i.RIGHT,a)
	var c: Vector4 = grid.get(k+Vector2i.DOWN,a)
	if f.x+f.y <= 1:
		return grid.get(k,a)*(1-f.x-f.y)+b*f.x+c*f.y
	return grid.get(k+Vector2i.ONE,a)*(f.x+f.y-1)+b*(1-f.y)+c*(1-f.x)

func traffic(v: Vector4) -> float:
	var d := (absf(v.z)-track)/(0.42+0.18*v.w)
	return exp(-d*d)*(1-v.y)

func depth(v: Vector4) -> float:
	return lerpf(lerpf(road*(1-0.68*traffic(v)),fresh,v.y),bank*v.x,smoothstep(0,0.9,v.x))

func grip(p: Vector2) -> float:
	var v := profile(p)
	var car = area.car
	if car == null:
		return 0.4
	var polished := smoothstep(0.68,1,traffic(v))*smoothstep(0.45,0.9,v.w)
	var base := lerpf(car.snow_packed,car.snow_ice,polished)
	return lerpf(base,car.snow_loose,smoothstep(0.008,0.055,depth(v)))
