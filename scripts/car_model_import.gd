extends RefCounted
## Arc E-d - loads an externally made car body / wheel (.glb) in place of the primitive-built one.
##
## THE RULE (docs/ROADMAP.md, E-d): the physics must not move. Nothing here touches the collision
## box, mass, CoM, wheel mounts, wheelbase, track or wheel_radius - it only swaps what is DRAWN.
## The physical car is the authority and the art is fitted to it, never the other way round:
## an imported wheel is SCALED to wheel_radius, and an imported body that disagrees with body_size
## is reported, not obeyed.
##
## Contract with the model (written down in the asset brief, assets/car/README.md):
## - glTF 2.0 binary, metres, Godot axes: +Y up, forward = -Z, origin at the BODY origin (the
##   centre of the physics box), which is the same frame the primitive shell is built in.
## - Body: exterior + hollow cabin shell only. The dash, seats, cage, steering wheel and gauges stay
##   the game's own (they animate and the cockpit camera is tuned against them).
## - Material named "Livery" (and optionally "Flare") is recoloured per drive mode, as now.
## - Wheel: one wheel at its own origin, any axle orientation (the axle is found as the AABB's
##   thinnest axis). Baked into one mesh, all vertex arrays kept, that the four wheels share.
##
## Used through `preload`, without a `class_name`, for the same reason as mesh_merge.gd.

const MeshMerge := preload("res://scripts/mesh_merge.gd")

## Instantiates the body under `car` as "ImportedBody". Returns it, or null when the file is
## missing or not a scene - the caller then builds the primitive shell, so a missing asset can
## never leave the car invisible.
static func attach_body(car: Node3D, path: String, body_size: Vector3) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		push_warning("car_model_import: no body model at %s - using the primitive shell" % path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("car_model_import: %s is not a scene - using the primitive shell" % path)
		return null
	var body := ps.instantiate() as Node3D
	if body == null:
		return null
	body.name = "ImportedBody"
	car.add_child(body)
	# Size check against the physics box. 15% is loose on purpose: real bodies have mirrors, wings
	# and flares the box leaves out. Outside it, the model was exported in the wrong units or axes.
	var bb := _aabb(body, body)
	var ratio := Vector3(bb.size.x / body_size.x, bb.size.y / body_size.y, bb.size.z / body_size.z)
	if absf(ratio.z - 1.0) > 0.15 or absf(ratio.x - 1.0) > 0.25:
		push_warning("car_model_import: body is %.2f x %.2f x %.2f m against a %.2f x %.2f x %.2f m physics box - check units/axes"
			% [bb.size.x, bb.size.y, bb.size.z, body_size.x, body_size.y, body_size.z])
	return body

## First material under `root` whose resource_name is `mat_name` (as named in Blender), or null.
static func find_material(root: Node, mat_name: String) -> StandardMaterial3D:
	for mi in _mesh_instances(root):
		for si in range(mi.mesh.get_surface_count()):
			var m := mi.get_active_material(si) as StandardMaterial3D
			if m != null and m.resource_name == mat_name:
				return m
	return null

## The cabin's inside at height `y`, measured from the "Glass" surfaces (the glasshouse IS the cabin
## outline at roll-cage height): {"half_width", "z_front", "z_rear"}, or {} when there is no glass
## there. The game's own roll cage is fitted to this instead of to the primitive shell's numbers,
## so it stays inside whatever body is loaded.
static func cabin_band(root: Node, y: float, dy := 0.05) -> Dictionary:
	var hw := 0.0
	var z0 := INF
	var z1 := -INF
	for mi in _mesh_instances(root):
		var xf := Transform3D.IDENTITY
		if root is Node3D:
			xf = MeshMerge._relative(root as Node3D, mi)
		for si in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(si)
			if m == null or m.resource_name != "Glass":
				continue
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for k in range(v.size()):
				var p: Vector3 = xf * v[k]
				if absf(p.y - y) <= dy:
					hw = maxf(hw, absf(p.x))
					z0 = minf(z0, p.z)
					z1 = maxf(z1, p.z)
	if hw == 0.0:
		return {}
	return {"half_width": hw, "z_front": z0, "z_rear": z1}

## Loads a wheel model and returns ONE mesh in the frame the wheel code expects: centred, axle
## along +Y, outer radius exactly `radius`. Null when the file is missing (caller keeps its own).
static func wheel_mesh(path: String, radius: float) -> Mesh:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	var scratch := Node3D.new()
	scratch.add_child(inst)
	var bb := _aabb(inst, scratch)
	# the axle is the thinnest axis of a wheel; turn it onto +Y
	var s := bb.size
	var turn := Basis.IDENTITY
	if s.x <= s.y and s.x <= s.z:
		turn = Basis(Vector3(0, 0, 1), PI * 0.5)     # X -> Y
	elif s.z <= s.x and s.z <= s.y:
		turn = Basis(Vector3(1, 0, 0), -PI * 0.5)    # Z -> Y
	var dia := maxf(maxf(s.x, s.y), s.z)             # tread diameter = the widest extent
	var k := (2.0 * radius) / maxf(dia, 0.001)
	var centre := bb.get_center()
	inst.transform = Transform3D(turn.scaled(Vector3(k, k, k)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -centre) * inst.transform
	var mesh := _bake(scratch, _mesh_instances(inst))
	scratch.free()
	return mesh

## Bakes each part's transform (relative to `root`) into a copy of its surfaces, one output surface
## per input surface. Unlike mesh_merge.gd this keeps EVERY vertex array - colours, tangents, UV2 -
## because imported models use them: Astra's wheel carries its colour in COLOR_0 on a white
## material, and dropping that array rendered the tyres white.
static func _bake(root: Node3D, parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for p in parts:
		var mi := p as MeshInstance3D
		var xf := MeshMerge._relative(root, mi)
		var nb := xf.basis.inverse().transposed()
		for si in range(mi.mesh.get_surface_count()):
			var a: Array = mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for k in range(v.size()):
				v[k] = xf * v[k]
			a[Mesh.ARRAY_VERTEX] = v
			if a[Mesh.ARRAY_NORMAL] != null:
				var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				for k in range(n.size()):
					n[k] = (nb * n[k]).normalized()
				a[Mesh.ARRAY_NORMAL] = n
			if a[Mesh.ARRAY_TANGENT] != null:
				var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
				for k in range(0, t.size(), 4):
					var tv := (xf.basis * Vector3(t[k], t[k + 1], t[k + 2])).normalized()
					t[k] = tv.x; t[k + 1] = tv.y; t[k + 2] = tv.z
				a[Mesh.ARRAY_TANGENT] = t
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(out.get_surface_count() - 1, mi.get_active_material(si))
	return out

static func _mesh_instances(root: Node) -> Array:
	var out: Array = []
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append(root)
	for c in root.get_children():
		out.append_array(_mesh_instances(c))
	return out

## Bounding box of every mesh under `node`, in `space`'s frame, from local transforms only (works
## before the nodes are in the tree).
static func _aabb(node: Node, space: Node3D) -> AABB:
	var have := false
	var out := AABB()
	for mi in _mesh_instances(node):
		var xf := MeshMerge._relative(space, mi)
		var b: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		out = b if not have else out.merge(b)
		have = true
	return out
