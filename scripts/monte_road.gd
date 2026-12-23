extends StageGen
## Local X east, Z south. Ground blocks store signed decimetres with one sample of apron.
const TITLES := ["LA BOLLENE", "COL DE TURINI", "TURINI DESCENT", "MOULINET", "SISTERON", "SAINT-GENIEZ", "AUTHON", "FONTBELLE", "THOARD"]
var title: String
var ridge: String
var sisteron := false
var section := 0                          ## 1..9
var tight := {}
var interior := {}
var blocks := {}
var data: PackedByteArray
var distant: PackedByteArray
var offset: Vector2
var exposure := PackedFloat32Array()
var buildings: Array
var ribbon := PackedByteArray()

func section_at(s: float) -> Dictionary:
	var p := centreline.point_at(s)
	var j := mini(centreline.sample_count()-2,centreline._find_segment(s))
	var t := inverse_lerp(centreline.s_index(j),centreline.s_index(j+1),s)
	var i := j*32
	var side := Vector2(ribbon.decode_float(i+16),ribbon.decode_float(i+20)).lerp(Vector2(ribbon.decode_float(i+48),ribbon.decode_float(i+52)),t)
	p.heading = Vector2(side.y,-side.x).normalized()
	p.bank = lerpf(ribbon.decode_float(i+24),ribbon.decode_float(i+56),t)
	p.line = lerpf(ribbon.decode_float(i+28),ribbon.decode_float(i+60),t)
	p.cold = (p.pos.y-1200.0)*0.0065-lerpf(exposure[j],exposure[j+1],t)*1.6
	return p

static func title_of(index: int) -> String:
	return "MC%d %s" % [index, TITLES[index - 1]]

func read_section(index: int) -> void:
	var path := "res://monte/MC%d" % index
	sisteron = index >= 5
	ridge = "ridge" if index==2 else "MC%d" % index
	section = index
	title = title_of(index)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	buildings = info.buildings
	offset = Vector2(info.offset[0], info.offset[1])
	distant = FileAccess.get_file_as_bytes("res://monte/MC%d.dem" % (2 if index <= 4 else 7))
	def.origin = Vector3(0, 0, -5000)
	def.area_size = 7200
	def.elevation_source = elevation
	data = FileAccess.get_file_as_bytes(path + ".bin")
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	var cursor := 8
	for i in data.decode_u32(0):
		points.append(def.origin + Vector3(data.decode_float(cursor), data.decode_float(cursor+4), data.decode_float(cursor+8)))
		widths.append(data.decode_float(cursor+12) * 0.5)
		exposure.append(data.decode_float(cursor+16))
		cursor += 20
	for i in data.decode_u32(4):
		blocks[Vector2i(data.decode_s32(cursor), data.decode_s32(cursor+4))] = cursor + 8
		cursor += 8 + 8450 + 256
	if FileAccess.file_exists(path+".ribbon") and not OS.get_cmdline_user_args().has("--before"):
		var packed := FileAccess.get_file_as_bytes(path+".ribbon")
		ribbon = packed.slice(4).decompress(packed.decode_u32(0),FileAccess.COMPRESSION_ZSTD)
		for j in points.size():
			var pos := j*32
			points[j] = def.origin+Vector3(ribbon.decode_float(pos),ribbon.decode_float(pos+8),ribbon.decode_float(pos+4))
			widths[j] = ribbon.decode_float(pos+12)
	centreline = Centreline.from_points(points, widths, false)
	timed_start_s = centreline.s_index(150)
	timed_end_s = centreline.s_index(points.size()-151)
	_sealed = [{"s0":0.0, "s1":centreline.length()}]
	_build_bank_curvature()
	if not ribbon.is_empty():
		return
	_mark_stacked(points, widths)
	# Certify whole 1 m squares inside the minimum sealed half-width. The
	# nearest vertex cannot be farther than this witness, and projection
	# onto an adjacent segment only reduces distance. Edges use full queries.
	var radius := widths[0] + 1.0
	for half in widths:
		radius = minf(radius,half+1.0)
	for p in points:
		var key := Vector2i(floori(p.x),floori(p.z))
		var reach := ceili(radius)
		for dx in range(-reach,reach+1):
			for dz in range(-reach,reach+1):
				var cell := key + Vector2i(dx,dz)
				if interior.has(cell):
					continue
				var x := absf(cell.x+0.5-p.x)+0.5
				var z := absf(cell.y+0.5-p.z)+0.5
				if x*x+z*z < radius*radius:
					interior[cell] = true

# Where neighbouring carriageways are separated by less than two cell
# diagonals, a single terrain triangle can reach across the bank.
func _mark_stacked(points: PackedVector3Array,widths: PackedFloat32Array) -> void:
	var buckets := {}
	var pitch: float = def.area_size / def.area_cells
	var span := pitch * def.chunk_cells
	for i in range(0,points.size(),2):
		var p := points[i]
		var a := Vector2(p.x,p.z)
		var key := Vector2i((a/16.0).floor())
		for x in range(-1,2):
			for y in range(-1,2):
				for j in buckets.get(key+Vector2i(x,y),[]):
					if i-j < 24 or absf(p.y-points[j].y) < 1.0:
						continue
					var b := Vector2(points[j].x,points[j].z)
					if a.distance_to(b)-widths[i]-widths[j] > 2.0*sqrt(2.0)*pitch:
						continue
					var middle := (a+b)*0.5
					for dx in [-4.0,4.0]:
						for dz in [-4.0,4.0]:
							tight[Vector2i(((middle+Vector2(dx,dz))/span).floor())] = true
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)

func surface_mix(_s: float, _lateral: float, _curvature: float, _width: float) -> float:
	return 1.0

func far_height(x: float, z: float) -> float:
	var u := (x - offset.x) / 32.0 + 749.5
	var v := (offset.y - z) / 32.0 + 749.5
	if u < 0 or u >= 1499 or v < 0 or v >= 1499:
		return -3276.8
	return _bilinear(distant, (floori(v)*1500 + floori(u))*2, 3000, u-floor(u), v-floor(v))

func _bilinear(bytes: PackedByteArray, i: int, stride: int, u: float, v: float) -> float:
	return 0.1 * lerpf(lerpf(bytes.decode_s16(i), bytes.decode_s16(i+2), u),
			lerpf(bytes.decode_s16(i+stride), bytes.decode_s16(i+stride+2), u), v)

func elevation(x: float, z: float) -> float:
	z -= def.origin.z
	var key := Vector2i(floori(x/64), floori(z/64))
	var base: int = blocks.get(key, -1)
	if base < 0:
		return far_height(x, z)
	var i := (floori(z)-key.y*64)*65 + floori(x)-key.x*64
	return _bilinear(data, base+i*2, 130, x-floor(x), z-floor(z))

func forest_type(x: float, z: float) -> int:
	z -= def.origin.z
	var key := Vector2i(floori(x/64), floori(z/64))
	var base: int = blocks.get(key, -1)
	if base < 0:
		return 0
	return data[base+8450+(floori(z/4)-key.y*16)*16+floori(x/4)-key.x*16]

func winter_potential(np: Dictionary) -> float:
	var s: float = np.s
	var p: Vector3 = centreline.point_at(s).pos
	var index := clampf(s * (exposure.size()-1) / centreline.length(), 0, exposure.size()-1)
	var i := floori(index)
	var solar := lerpf(exposure[i],exposure[mini(i+1,exposure.size()-1)],index-i)
	# Approximate lapse rate, solar warming and traffic clearing along wheel paths.
	var cold := (p.y - 1200.0) * 0.0065 - solar * 1.6
	return cold - 1.1 * exp(-pow((absf(np.lateral) - 0.8) / 0.42, 2))
