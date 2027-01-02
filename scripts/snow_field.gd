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
	return lerpf(base,car.snow_loose,smoothstep(0.008,0.055,maxf(0,depth(v)+change(p))))

# Sparse displacement in metres. A tile is 6.4 m square. Keep the CPU pages
# for the run, mirror only a 16x16 window to the GPU (one layer per dirty tile).
const DX := 0.05
const N := 128
class Tile:
	var h := PackedFloat32Array()
	func _init():
		h.resize(N*N)

var tiles := {}
var dirty := {}
var pages := Texture2DArray.new()
var centre := Vector2i(100000,100000)
var blank := Image.create_empty(N,N,false,Image.FORMAT_RF)
var removed := 0.0
var packed := 0.0
var piled := 0.0
var flow := 0.0
var last := {}
var force_sum := 0.0

func reset():
	tiles.clear()
	dirty.clear()
	last.clear()
	centre = Vector2i(100000,100000)
	removed = 0
	packed = 0
	piled = 0
	flow = 0

func upload(pos: Vector3):
	if DisplayServer.get_name() == "headless":
		return
	var next := Vector2i((Vector2(pos.x,pos.z)/(DX*N)).floor())
	if next != centre:
		if pages.get_layers() == 0:
			var layers: Array[Image] = []
			layers.resize(256)
			layers.fill(blank)
			pages.create_from_images(layers)
			area.chunks._set_u("worked",pages)
		for j in range(-8,8):
			for i in range(-8,8):
				var k := next+Vector2i(i,j)
				var old := k-centre
				if old.x < -8 or old.x >= 8 or old.y < -8 or old.y >= 8:
					dirty[k] = true
		centre = next
		area.chunks._set_u("page_centre",Vector2(next)*6.4)
	for k in dirty:
		var d: Vector2i = k-centre
		if d.x < -8 or d.x >= 8 or d.y < -8 or d.y >= 8:
			continue
		var tile: Tile = tiles.get(k)
		var img := blank if tile == null else Image.create_from_data(N,N,false,Image.FORMAT_RF,tile.h.to_byte_array())
		pages.update_layer(img,(k.x&15)+16*(k.y&15))
	dirty.clear()

func change(p: Vector2, add := 0.0) -> float:
	var x := floori(p.x/DX)
	var z := floori(p.y/DX)
	var k := Vector2i(x>>7,z>>7)
	var t: Tile = tiles.get(k)
	if t == null:
		if add == 0:
			return 0
		t = Tile.new()
		tiles[k] = t
	var idx := (x&127)+N*(z&127)
	if add != 0:
		t.h[idx] += add
		dirty[k] = true
	return t.h[idx]

func loose(p: Vector2) -> float:
	return maxf(0,depth(profile(p))+change(p))

# Swept footprint. Cutting to a target avoids accumulating extra sinkage
# just because the tick rate went up. The remainder builds two lips.
func sweep(id, p: Vector2, direction: Vector2, width: float, floor_h: float, compact: float) -> float:
	var start: Vector2 = last.get(id,p-DX*direction)
	last[id] = p
	var delta := p-start
	var length := delta.length()
	if length > 1.5 or length < 0.0001:
		return 0
	var side := delta.orthogonal().normalized()
	var steps := ceili(length/DX)
	var half := ceili(width*0.5/DX)
	var total := 0.0
	for i in range(1,steps+1):
		var at := start+delta*(float(i)/steps)
		var cut := 0.0
		var base := depth(profile(at))
		for j in range(-half,half+1):
			var q := at+side*(j*DX)
			var dig := maxf(0,base+change(q)-floor_h)*clampf(width*0.5/DX+0.5-absf(j),0,1)
			if dig > 0:
				change(q,-dig)
				cut += dig
		var lip := cut*(1-compact)*0.5
		if lip > 0:
			for sign_side in [-1,1]:
				for j in 3:
					change(at+side*(sign_side*(half+1+j)*DX),lip/3)
					piled += lip/3*DX*DX
		total += cut*DX*DX
	removed += total
	packed += total*compact
	flow += total
	return total

func begin_tick():
	flow = 0
	force_sum = 0

func resist(car, force: Vector3, offset: Vector3):
	force.y = 0
	# All snow faces share a finite bearing capacity. Never reverse motion
	# in one step, even when the vehicle has almost stopped.
	var cap: float = car.mass*minf(2.65*9.81,car.linear_velocity.length()*30)
	var f := force.limit_length(maxf(0,cap-force_sum))
	force_sum += f.length()
	car.apply_force(f,Vector3(offset.x,0,offset.z))

func wheel(car,w,p: Vector2,dt: float) -> float:
	var v: Vector3 = car.linear_velocity+car.angular_velocity.cross(w.contact_point-car.global_position)
	var velocity := Vector2(v.x,v.z)
	var speed := velocity.length()
	var dir := velocity.normalized()
	var lateral := absf(sin(w.slip_angle))
	var width: float = car.snow_tread + 0.32*lateral
	var h := loose(p)
	# Bekker-type sinkage, capped by available cover. Estimated contact
	# length 15 cm. The crust hardens as voids close under repeated traffic.
	var pressure: float = w.Fz/(0.15*car.snow_tread)
	var strain := pow(maxf(pressure,0)/car.snow_modulus,1.0/1.3)
	var slip := minf(w.slip+lateral,1)
	var residual := depth(profile(p))*clampf(1-strain-0.44*slip,0.035,1)
	var support := minf(minf(h,residual),0.045)
	w.snow_height = move_toward(w.snow_height,support,dt*0.32)
	if w.Fz > 0 and speed > 0.01:
		var cut := maxf(0,h-residual)
		var moved := sweep(w,p,dir,width,residual,0.76-0.32*slip)
		w.snow_flow = moved/dt
		# Work per metre = compressed section times mean crush pressure,
		# plus the momentum flux of displaced snow, including side thrust.
		var drag: float = width*cut*(car.snow_crush+0.23*car.snow_density*speed*speed)
		var side := dir.orthogonal()
		var wall: float = (change(p-side*width*0.6)-change(p+side*width*0.6))*w.Fz*0.42
		var f := (-dir*drag+side*clampf(wall,-180,180))*smoothstep(0,1.5,speed)
		resist(car,Vector3(f.x,0,f.y),w.contact_point-car.global_position)
	return w.snow_height
