extends StageChunks
## Offline constrained terrain. A batch has one index buffer for both Jolt and drawing.
const ROAD := """
shader_type spatial;
uniform sampler2D asphalt : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D snow : source_color,filter_linear_mipmap_anisotropic;
uniform float winter;
uniform float clean;
varying vec3 road_pos;
void vertex(){road_pos=VERTEX;}
""" + CAR_GLSL + """
void fragment(){
	float d=UV2.x-abs(UV.y);
	float cold=clamp(COLOR.r*24.-12.+winter*12.-6.,0.,3.);
	float wheel=exp(-pow(abs(abs(UV.y-UV2.y)-.75)/.42,2.));
	vec3 base=texture(asphalt,UV/6.).rgb;
	base*=mix(.79,1.,smoothstep(0.,.8,d));
	float aa=max(.008,fwidth(d)*.5);
	float paint=1.-smoothstep(.075-aa,.075+aa,abs(d-.225));
	float dash=abs(mod(UV.x+1.75,6.5)-3.25);
	float pixel=max(.01,fwidth(UV.x));
	float mask=mix(1.-smoothstep(1.5-pixel,1.5+pixel,dash),.462,smoothstep(1.,4.,pixel));
	base=mix(base,vec3(.94),paint*mask*step(.5,COLOR.b)*(1.-smoothstep(1.,2.,cold))*clamp(base.r*15.,.75,.98));
	base*=1.-.08*COLOR.g*(1.-wheel);
	float ice=smoothstep(.8,2.,cold)*(1.-clean*wheel);
	base=mix(base,vec3(.34,.42,.49),ice*.67);
	base=mix(base,texture(snow,UV/5.).rgb,smoothstep(2.,3.,cold)*(1.-clean*wheel));
	ALBEDO=base*(1.-.12*wheel*clean);
	ALBEDO*=car_sun(road_pos);
	AO=car_ao(road_pos);
	ROUGHNESS=1.-.75*ice;
}
"""
var materials := {}
var stream: PackedByteArray
var cursor := 0
var colliders := {}

static func picture(key: String) -> Texture2D:
	var ext := ".png" if key in ["grove","trees","beam"] else ".jpg"
	var image := Image.load_from_file("res://monte/art/"+key+ext)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = ROAD
	_mat.set_shader_parameter("asphalt",picture("road"))
	_mat.set_shader_parameter("snow",picture("snow"))
	materials.road = _mat
	stream = area.gen.ribbon
	cursor = area.gen.exposure.size()*32
	while cursor < stream.size():
		_batch()
	stream = PackedByteArray()
	# One continuous shape across material boundaries. Only the checker needs
	# a second query mask for determining which triangles have rock artwork.
	colliders.ground.append_array(colliders.cut)
	for category in colliders:
		if category=="cut" and not OS.get_cmdline_args().has("res://tools/mc_surface.gd"):
			continue
		var body := StaticBody3D.new()
		if category in ["ground","cut"]:
			body.collision_layer = 5
		if category=="cut":
			body.collision_layer = 8
			body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(colliders[category])
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
	colliders.clear()

func _take(n: int) -> PackedByteArray:
	cursor += n
	return stream.slice(cursor-n,cursor)

func _array(n: int, kind: int, stride: int) -> Variant:
	var a := PackedByteArray()
	a.resize(8)
	a.encode_u32(0,kind)
	a.encode_u32(4,n)
	a.append_array(_take(stride*n))
	return bytes_to_var(a)

func _batch() -> void:
	var key := _take(12).get_string_from_ascii()
	var count := _take(4).decode_u32(0)
	var indices := _take(4).decode_u32(0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _array(count,TYPE_PACKED_VECTOR3_ARRAY,12)
	if key=="trunk":
		var trunk := CylinderShape3D.new()
		trunk.radius = .15
		trunk.height = 3.5
		var body := StaticBody3D.new()
		for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			var cs := CollisionShape3D.new()
			cs.shape = trunk
			cs.position = p+Vector3.UP*1.75
			body.add_child(cs)
		add_child(body)
		return
	arr[Mesh.ARRAY_TEX_UV] = _array(count,TYPE_PACKED_VECTOR2_ARRAY,8)
	if key=="road":
		arr[Mesh.ARRAY_TEX_UV2] = _array(count,TYPE_PACKED_VECTOR2_ARRAY,8)
		arr[Mesh.ARRAY_COLOR] = _array(count,TYPE_PACKED_COLOR_ARRAY,16)
	if key=="snow":
		arr[Mesh.ARRAY_COLOR] = _array(count,TYPE_PACKED_COLOR_ARRAY,16)
	arr[Mesh.ARRAY_INDEX] = _take(indices*4).to_int32_array()
	var normals := PackedVector3Array()
	normals.resize(count)
	normals.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	if not materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = picture(key)
		m.vertex_color_use_as_albedo = key=="snow"
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if key in ["trees","grove","beam"]:
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .52
		materials[key] = m
	mesh.surface_set_material(0,materials[key])
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if key!="snow":
		node.visibility_range_end = 420.0 if key!="trees" else 185.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if key in ["trees","grove"]:
		node.name = "TreesMC"+str(get_child_count())
	node.add_to_group("mc_"+key)
	add_child(node)
	if key in ["trees","grove"]:
		return
	var category := "ground" if key in ["road","grit","litter","snow"] else key
	if not colliders.has(category):
		colliders[category] = PackedVector3Array()
	colliders[category].append_array(mesh.get_faces())

func set_shadow_bake(mode: int, dir: Vector3) -> void:
	shadow_mode = mode
	_mat.set_shader_parameter("sun_toward",dir.normalized())

func configure() -> void:
	pass

func rebake() -> void:
	pass

func prime(_p: Vector3) -> void:
	pass

func update(_p: Vector3) -> void:
	_mat.set_shader_parameter("clean",car.mc_clean)

func load_test_corridor() -> void:
	pass
