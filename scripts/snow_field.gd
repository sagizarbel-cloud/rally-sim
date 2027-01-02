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
	if road == car.snow_road and fresh == car.snow_fresh and bank == car.snow_bank:
		return
	road = car.snow_road
	fresh = car.snow_fresh
	bank = car.snow_bank
	area.chunks._set_u("depths", Vector3(road, fresh, bank))

const OUTSIDE := Vector4(0.76,0,10,0)

func vertex(x: float, z: float, edge: float, line: float) -> Vector4:
	var key := Vector2i(roundi(x/cell), roundi(z/cell))
	if edge >= 9.0:
		return OUTSIDE
	if grid.has(key):
		return grid[key]
	var v := OUTSIDE
	var np: Dictionary = area._nearest(x,z)
	var s: float = np.s
	var bend := clampf(area.gen.bank_curvature_at(s) / area.def.max_curvature(), -1, 1)
	var ridge := smoothstep(-0.45, 1.65, edge)
	var lee := maxf(0, signf(np.lateral)*bend)
	var crest := 1.0 + 0.28*lee + 0.09*sin(s*0.83) + 0.06*cos(s*1.7)
	# The plough throws a lumpy windrow beside the road. Undisturbed snow
	# behind it is lower, so the crest stands out from the driver's seat.
	var lump := float(hash(key) & 1023)/1023.0 - 0.5
	crest *= 1.24 + 0.34*lump
	v = Vector4(ridge * lerpf(crest, 0.76+0.08*lump, smoothstep(1.7,4.2,edge)), 0, line, absf(bend))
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
	var a := Vector4(0.76,0,10,0)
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
const STRIDE := N+2 # one-texel apron shared by bilinear filtering across tile edges
var populated := {}
class Tile:
	var h := PackedFloat32Array()
	func _init():
		h.resize(STRIDE*STRIDE)

var tiles := {}
var dirty := {}
var pages := Texture2DArray.new()
var centre := Vector2i(100000,100000)
var blank := Image.create_empty(STRIDE,STRIDE,false,Image.FORMAT_RF)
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
		var layer: int = (k.x&15)+16*(k.y&15)
		if tile == null:
			if populated.erase(layer):
				pages.update_layer(blank,layer)
		else:
			pages.update_layer(Image.create_from_data(STRIDE,STRIDE,false,Image.FORMAT_RF,tile.h.to_byte_array()),layer)
			populated[layer] = true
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
	var u := x&127
	var v := z&127
	var idx := u+1+STRIDE*(v+1)
	if add != 0:
		t.h[idx] += add
		dirty[k] = true
		var i := -1 if u == 0 else (1 if u == N-1 else 0)
		var j := -1 if v == 0 else (1 if v == N-1 else 0)
		if i: _apron(k,idx,i,0,t.h[idx])
		if j: _apron(k,idx,0,j,t.h[idx])
		if i and j: _apron(k,idx,i,j,t.h[idx])
	return t.h[idx]

func _apron(k: Vector2i, idx: int, i: int, j: int, value: float):
	var key := k+Vector2i(i,j)
	var tile: Tile = tiles.get(key)
	if tile == null:
		tile = Tile.new()
		tiles[key] = tile
	tile.h[idx-N*(i+j*STRIDE)] = value
	dirty[key] = true

func deposit(p: Vector2, amount: float):
	# Split between adjacent cell centres. A fan should form a continuous
	# windrow even where the blade is almost parallel to a grid axis.
	var uv := p/DX-Vector2(0.5,0.5)
	var f := uv-uv.floor()
	var q := (uv.floor()+Vector2(0.5,0.5))*DX
	change(q, amount*(1-f.x)*(1-f.y))
	change(q+Vector2(DX,0),amount*f.x*(1-f.y))
	change(q+Vector2(0,DX),amount*(1-f.x)*f.y)
	change(q+Vector2(DX,DX),amount*f.x*f.y)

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
					deposit(at+side*(sign_side*(half+1+j)*DX),lip/3)
					piled += lip/3*DX*DX
		total += cut*DX*DX
	removed += total
	packed += total*compact
	flow += total
	return total

# Snow thrown since the last drawn frame (m³): four wheels, then the body.
# Cutting is lumpy from tick to tick, so the spray needs the sum, not a sample.
var thrown := PackedFloat32Array([0,0,0,0,0])
var thrown_time := 0.0
var thrown_at := Vector3.ZERO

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
		thrown[car.get_wheels().find(w)] += moved
		# Work per metre = compressed section times mean crush pressure,
		# plus the momentum flux of displaced snow, including side thrust.
		var drag: float = width*cut*(car.snow_crush+0.23*car.snow_density*speed*speed)
		var side := dir.orthogonal()
		var wall: float = (change(p-side*width*0.6)-change(p+side*width*0.6))*w.Fz*0.42
		var f := (-dir*drag+side*clampf(wall,-180,180))*smoothstep(0,1.5,speed)
		resist(car,Vector3(f.x,0,f.y),w.contact_point-car.global_position)
	return w.snow_height

var body_flow := 0.0
var spray_origin := Vector3.ZERO

# Project the bumper and leading sill onto travel. Each face feels the
# momentum flux through its own submerged section, at its centre of pressure.
func plough(car,dt: float):
	body_flow = 0
	thrown_time += dt
	spray_origin = Vector3.ZERO
	var vel: Vector3 = car.linear_velocity
	var speed := Vector2(vel.x,vel.z).length()
	if speed < 0.05 or car.global_basis.y.y < 0.5:
		return
	var right := Vector2(car.global_basis.x.x,car.global_basis.x.z).normalized()
	var front := Vector2(right.y,-right.x)
	var p := Vector2(car.global_position.x,car.global_position.z)
	var half: Vector3 = car.body_size*0.5
	var ride := 0.0
	var contacts := 0
	for w in car.get_wheels():
		if w.contact:
			ride += car.global_position.y-w.contact_point.y+w.snow_height
			contacts += 1
	if contacts == 0:
		return
	var clearance := maxf(0.08,ride/contacts-half.y)
	var travel := Vector2(vel.x,vel.z)
	var nose := front*signf(travel.dot(front))
	var side := right*signf(travel.dot(right))
	_face(car,p,nose,right,half.z,half.x,travel,clearance,dt,true)
	_face(car,p,side,front,half.x,half.z,travel,clearance+0.035,dt,false)
	if body_flow > 0:
		spray_origin /= body_flow
		thrown[4] += body_flow*dt
		thrown_at = spray_origin

func _face(car,p: Vector2,n: Vector2,axis: Vector2,reach: float,half: float,vel: Vector2,h: float,dt: float,bumper: bool):
	var speed := vel.dot(n)
	if speed < 0.04:
		return
	var count := 8 if bumper else 16
	var width := 2*half/count
	# The face stops the incident normal momentum (mass flux times
	# relative velocity). Add the depth-averaged pressure of the snow
	# wedge. Passive pressure factor 3 estimates 30° internal friction.
	var pressure: float = car.snow_yield+car.snow_density*speed*speed
	var steps := ceili(speed*dt/DX)
	var samples := ceili(width/DX)
	var load_sum := 0.0
	var moment := Vector2.ZERO
	for i in count:
		var x := width*(i+0.5)-half
		var off := n*reach+axis*x
		var at := p+off
		var floor_h := h
		if bumper and absf(x) < half*0.44:
			floor_h -= 0.025 # sump below bumper, estimated 25 mm
		var base := depth(profile(at))
		# At walking speed the blade can spend several ticks in one
		# already-cleared cell. Read the leading edge of its footprint.
		var bite := base+change(at+n*(DX*0.5))-floor_h
		if bite <= 0:
			continue
		var reaction: float = width*bite*car.snow_stiffness*(pressure+1.5*car.snow_density*9.81*bite)
		load_sum += reaction
		moment += off*reaction
		var cut := 0.0
		for j in steps:
			var row := at-vel*(dt*j/steps)
			for col in samples:
				var q := row+axis*width*((col+0.5)/samples-0.5)
				var dh := maxf(0,base+change(q)-floor_h)
				if dh > 0:
					change(q,-dh)
					cut += dh
		if cut == 0:
			continue
		# Half the bulk volume collapses. Spread the remainder in a fan
		# outside the body, never into the next bumper sample.
		var out := axis*signf(x) if bumper else n
		var lip := p+off+(out*(half-absf(x)) if bumper else Vector2.ZERO)
		var grains := maxi(4,ceili(cut/0.16))
		for j in grains:
			var t := fmod((j+0.5)/grains+i*0.61803,1.0)
			var target := lip+out*(0.18+t*0.86)-vel*dt*fmod(j*0.61803+i*0.38,1.0)
			deposit(target,cut*0.5/grains)
			piled += 0.5*cut*DX*DX/grains
		var volume := cut*DX*DX
		removed += volume
		packed += volume*0.5
		body_flow += volume/dt
		flow += volume
		spray_origin += (car.global_position+Vector3(off.x,0,off.y))*(volume/dt)
	if load_sum > 0:
		moment /= load_sum
		var drag := -n*load_sum*smoothstep(0,2,speed)
		resist(car,Vector3(drag.x,0,drag.y),Vector3(moment.x,0,moment.y))
