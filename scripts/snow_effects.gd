extends Node3D
## Only instantiated on SNOW SHAKEDOWN. Five sources per effect, wheel
## contact patches and the centre of pressure of the buried bodywork.
var spray: Array[GPUParticles3D] = []
var powder: Array[GPUParticles3D] = []
var rates := PackedFloat32Array([0,0,0,0,0])

func _ready():
	for i in 5:
		spray.append(emitter(false,i==4))
		powder.append(emitter(true,i==4))

func emitter(haze: bool, body: bool) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.name = "SnowPowder" if haze else "SnowSpray"
	node.local_coords = false
	node.lifetime = 2.2 if haze else 0.85
	node.amount = (90 if haze else 260)*(2 if body else 1)
	node.amount_ratio = 0
	node.fixed_fps = 0
	node.visibility_aabb = AABB(Vector3(-75,-5,-75),Vector3(150,15,150))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3.DOWN*(0.38 if haze else 9.81)
	pm.spread = 38
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.36 if body else 0.095,0.04,0.08)
	pm.scale_min = 1.1 if haze else 0.03
	pm.scale_max = 2.6 if haze else 0.12
	if haze:
		# A snow cloud leaves the tyre compact and opens as it slows down.
		pm.damping_min = 1.2
		pm.damping_max = 2.4
		var grow := Curve.new()
		grow.add_point(Vector2(0,0.28))
		grow.add_point(Vector2(0.35,0.75))
		grow.add_point(Vector2(1,1))
		pm.scale_curve = CurveTexture.new()
		pm.scale_curve.curve = grow
	var gradient := Gradient.new()
	var white := Color(0.90,0.94,1,0.42 if haze else 0.95)
	gradient.colors = PackedColorArray([white,white,Color(white,0)])
	gradient.offsets = PackedFloat32Array([0,0.19 if haze else 0.63,1])
	pm.color_ramp = GradientTexture1D.new()
	pm.color_ramp.gradient = gradient
	node.process_material = pm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5,0.5)
	tex.fill_to = Vector2(1.0,0.5)
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	tex.gradient.offsets = PackedFloat32Array([0.0 if haze else 0.30,1])
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE if haze else Vector2(1.0,0.65)
	# Light a clump like the snow it came from. A billboard's own normal
	# faces the camera, which turned flying snow into grey dots at noon.
	var arrays := quad.get_mesh_arrays()
	var normals := PackedVector3Array()
	normals.resize(4)
	normals.fill(Vector3(0,0.92,0.39))
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	node.draw_pass_1 = mesh
	add_child(node)
	return node

func throw_snow(car, snow, delta: float):
	var wheels: Array = car.get_wheels()
	var speed: float = car.linear_velocity.length()
	var span: float = maxf(snow.thrown_time,0.001)
	# Thrown snow leaves with part of the car's own motion.
	var carry: Vector3 = car.linear_velocity*0.34
	for i in 5:
		var body := i == 4
		var w = null if body else wheels[i]
		var rate: float = snow.thrown[i]/span
		var at: Vector3 = snow.thrown_at if body else w.contact_point+Vector3.UP*0.08
		if body and rate <= 0:
			at = car.global_position
		var outward: Vector3 = car.global_basis.x*(-1 if i%2==0 else 1)
		if body:
			outward = (at-car.global_position).normalized()
		var slip: float = 1 if body else minf(1,w.slip+absf(sin(w.slip_angle)))
		# Smooth over a few grid crossings. A bank displaces much more
		# volume than a wheel, so its source saturates at a higher rate.
		var demand := 1.0-exp(-rate*(1.0+slip*2.0)/(2.5 if body else 0.17))
		rates[i] = lerpf(rates[i],demand,1-exp(-delta*24))
		for node in [spray[i],powder[i]]:
			var haze: bool = node == powder[i]
			node.global_position = at
			node.amount_ratio = rates[i]
			var pm: ParticleProcessMaterial = node.process_material
			var kick: float = 2.4+speed*0.07 if haze else minf(8,2.0+speed*(0.09+0.14*slip))
			var toss: Vector3 = (Vector3.UP+outward*(1.0 if body else 0.68)+car.global_basis.z*0.45).normalized()*kick+carry
			pm.direction = toss.normalized()
			pm.spread = 38.0*kick/maxf(kick,toss.length())
			pm.initial_velocity_max = toss.length()*1.15
			pm.initial_velocity_min = toss.length()*0.55
	if snow.thrown_time > 0:
		snow.thrown.fill(0)
		snow.thrown_time = 0
