extends StageChunks
## Offline constrained terrain. A batch has one index buffer for both Jolt and drawing.
const ROAD := """
shader_type spatial;
uniform sampler2D asphalt : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D snow : source_color,filter_linear_mipmap_anisotropic;
uniform float winter;
uniform float direct;
uniform float clean;
varying vec3 road_pos;
void vertex(){road_pos=VERTEX;}
""" + CAR_GLSL + """
void fragment(){
	float d=UV2.x-abs(UV.y);
	float cold=clamp(COLOR.r*24.-12.+winter*12.-6.,0.,3.);
	float wheel=exp(-pow(abs(abs(UV.y-UV2.y)-.75)/.42,2.));
	vec2 lane=vec2(UV.x*.102,UV.y*.155);
	vec3 coarse=texture(asphalt,lane.yx*vec2(-1.,.63)).rgb;
	vec3 base=mix(texture(asphalt,lane+coarse.rg*.083).rgb,coarse,smoothstep(.06,.3,coarse.g)*.76);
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
	ALBEDO=base*mix(1.,COLOR.a,direct)*(1.-.12*wheel*clean);
	ALBEDO*=car_sun(road_pos);
	AO=car_ao(road_pos);
	ROUGHNESS=1.-.75*ice;
}
"""
## Lamps and sun see different normals on the hillside, rock and masonry. Their daylight look was baked
## and tuned for straight-up normals, so the sun keeps those (Godot's own Burley term, unchanged). A
## headlight is BELOW a surface that rises away from it when the normal is straight up, and lit none of
## it, so lamps use `lamp_n`, the real surface, which each fragment() sets in view space.
const LAMP_GLSL := """
varying vec3 lamp_n;
void light(){
	if(LIGHT_IS_DIRECTIONAL){
		float nl=clamp(dot(NORMAL,LIGHT),0.,1.);
		float nv=max(dot(NORMAL,VIEW),1e-4);
		float lh=clamp(dot(LIGHT,normalize(VIEW+LIGHT)),0.,1.);
		float f=2.*lh*lh*ROUGHNESS-.5;
		DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*nl*(1.+f*pow(1.-nv,5.))*(1.+f*pow(1.-nl,5.))/PI;
	} else {
		DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*clamp(dot(lamp_n,LIGHT),0.,1.)/PI;
	}
}
"""
## Flat faces (rock, walls): the drawn triangle's own normal, turned to the side being looked at.
const LAMP_FACET := """
	lamp_n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(lamp_n,VIEW)<0.) lamp_n=-lamp_n;
"""
const SLOPE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ground_image : source_color, filter_linear_mipmap;
uniform sampler2D snow_image : source_color, filter_linear_mipmap;
uniform float weather;
uniform bool shoulder;
uniform bool rock_face;
uniform vec3 rock_tint;
uniform sampler2D rock_image : source_color, filter_linear_mipmap;
uniform float direct;
varying vec2 plane;
varying float edge_light;
varying vec3 slope_n;
""" + LAMP_GLSL + """
void vertex(){
	slope_n=MODELVIEW_NORMAL_MATRIX*NORMAL;
	NORMAL=vec3(0.,1.,0.);
	plane=VERTEX.xz/23.;
	edge_light=floor(UV.x*.25)/24.;
	if(shoulder) UV.x=mod(UV.x,4.);
}
void fragment(){
	lamp_n=normalize(slope_n);
	if(rock_face){""" + LAMP_FACET + """}
	vec3 drift=texture(snow_image,plane).rgb;
	vec3 soil=texture(ground_image,plane*3.).rgb;
	float grain=clamp(dot(soil,vec3(1.5)),0.,1.);
	float cold=(COLOR.a-.5)*24.+weather*12.-6.;
	if(shoulder){
		float berm=smoothstep(.05,.62,UV.x+.25*(grain-.5));
		cold=UV.y+weather*12.-6.+berm*1.2;
	}
	float snow=smoothstep(.26,2.32,cold+(grain-.32)*1.35);
	vec3 land=mix(soil,drift,snow)*(shoulder ? .86 : COLOR.r);
	if(rock_face){
		// The same fractured limestone photo at two unrelated scales.
		vec3 plates=texture(rock_image,UV*vec2(.43,.75)).rgb;
		vec3 rock=texture(rock_image,UV+plates.rg*.13).rgb;
		float L=dot(rock,vec3(.27,.58,.15));
		rock=mix(rock,vec3(L),.83)*rock_tint*(.66+plates.g);
		rock*=1.-.34*smoothstep(.15,.66,weather);
		float ledge=smoothstep(.32,.70,COLOR.b+plates.g*.37);
		rock=mix(rock,drift,snow*ledge);
		land=mix(land,rock*COLOR.r,smoothstep(.05,.67,COLOR.g+.33*(plates.g-.25)));
	}
	if(shoulder) land*=mix(1.,edge_light,direct);
	else if(!rock_face){
		vec3 canopy=(vec3(.028,.051,.038)+soil*.22)*(1.+snow*.85);
		land=mix(land,canopy,COLOR.b*.85);
		land*=1.-.36*direct*COLOR.g;
	}
	ALBEDO=land;
	ROUGHNESS=1.;
	SPECULAR=0.;
}
"""
const FOLIAGE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D crowns : source_color,filter_linear_mipmap;
uniform float winter;
varying float frost;
varying float variation;
""" + LAMP_GLSL + """
void vertex(){
	frost=smoothstep(1.,2.9,(VERTEX.y-1208.)*.0065+winter*12.-6.);
	variation=.92+.08*sin(VERTEX.y*.18);
}
void fragment(){
	vec4 dry=texture(crowns,UV);
	vec4 coat=texture(crowns,UV+vec2(0.,.25));
	ALBEDO=mix(dry.rgb,coat.rgb,frost)*variation;
	NORMAL=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	lamp_n=VIEW*.25;             // needles face every way: the mean of max(0,cos) over a sphere
	SPECULAR=0.;
	ROUGHNESS=1.;
	ALPHA=mix(dry.a,coat.a,frost);
	ALPHA_SCISSOR_THRESHOLD=.52;
}
"""
const MASONRY := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D blocks : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stain : source_color, filter_linear_mipmap;
""" + LAMP_GLSL + """
void fragment(){
""" + LAMP_FACET + """
	vec3 patina=texture(stain,UV*.43).rgb;
	vec3 rock=texture(blocks,UV*2.6+patina.rg*.08).rgb;
	ALBEDO=(mix(rock,vec3(dot(rock,vec3(.3,.5,.2))),.5)*(.56+patina.g*.65)+vec3(.014,.016,.017));
	SPECULAR=0.;
}
"""
var materials := {}
var stream: PackedByteArray
var cursor := 0
var colliders := {}


static func picture(key: String) -> Texture2D:
	if key=="chalet" or key=="inn":
		return load("res://monte/art/"+key+".svg") as Texture2D
	if key=="catch":
		return load("res://monte/art/catch.svg") as Texture2D
	if key=="fans":
		return load("res://monte/art/fans.svg") as Texture2D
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
	var hillside := ShaderMaterial.new()
	hillside.shader = Shader.new()
	hillside.shader.code = SLOPE
	hillside.set_shader_parameter("ground_image",picture("litter"))
	hillside.set_shader_parameter("snow_image",_mat.get_shader_parameter("snow"))
	materials.snow = hillside
	var verge := hillside.duplicate() as ShaderMaterial
	verge.set_shader_parameter("ground_image",picture("grit"))
	verge.set_shader_parameter("shoulder",true)
	materials.grit = verge
	var cut := hillside.duplicate() as ShaderMaterial
	cut.set_shader_parameter("rock_face",true)
	cut.set_shader_parameter("rock_image",picture("cut"))
	cut.set_shader_parameter("rock_tint",Vector3(.97,.96,.91) if area.gen.sisteron else Vector3(.75,.81,.89))
	materials.ledge = cut
	var leaves := ShaderMaterial.new()
	leaves.shader=Shader.new()
	leaves.shader.code=FOLIAGE
	leaves.set_shader_parameter("crowns",picture("trees"))
	materials.trees=leaves
	var stone := ShaderMaterial.new()
	stone.shader=Shader.new()
	stone.shader.code=MASONRY
	stone.set_shader_parameter("blocks",picture("stone"))
	stone.set_shader_parameter("stain",cut.get_shader_parameter("rock_image"))
	materials.retaining=stone
	materials.plinth=stone
	stream = area.gen.ribbon
	cursor = area.gen.exposure.size()*32
	while cursor < stream.size():
		_batch()
	stream = PackedByteArray()
	# Weld the actual panel faces to the road and soil before Jolt cooks
	# the BVH. Otherwise rays through a shared edge can miss both bodies.

	for key in ["retaining","ledge"]:
		if colliders.has(key):
			colliders.ground.append_array(colliders[key])
	for category in colliders:
		if category in ["retaining","ledge"]:
			continue
		var body := StaticBody3D.new()
		if category=="ground":
			body.collision_layer = 5
		if category in ["web","beam","stone"]:
			# Joining the sides keeps internal edges out of the slide.
			body.add_to_group("mc_guard")
			var slide := PhysicsMaterial.new()
			slide.friction = .19 if category!="stone" else .38
			body.physics_material_override = slide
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

## The surface's own normals, so a lamp near the road lights it on a climb. With every normal straight
## up, a road rising g per metre is shaded as if the lamp were below it once distance > height / g:
## the WRC97's lamps (0.63 m) on Turini's 7% went black 9 m ahead while the walls stayed lit.
static func _slope_normals(verts: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var sum := PackedVector3Array()
	sum.resize(verts.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var b := idx[i+1]
		var c := idx[i+2]
		var face := (verts[b]-verts[a]).cross(verts[c]-verts[a])     # area-weighted
		if face.y < 0.0:
			face = -face                                             # the ground faces up
		sum[a] += face
		sum[b] += face
		sum[c] += face
	for i in sum.size():
		sum[i] = sum[i].normalized() if sum[i].length_squared() > 1e-12 else Vector3.UP
	return sum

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
	var material_key:=key
	if key=="front":
		var coords: PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var style:=clampi(floori(coords[0].x/100.),0,2)
		material_key=["front","chalet","inn"][style]
		for j in count:
			coords[j].x-=100.*style
		arr[Mesh.ARRAY_TEX_UV]=coords
		var palette := PackedColorArray([Color(.91,.81,.71),Color(1.,.91,.8),Color(.82,.88,.92),Color(.86,.72,.59)])
		var colour := PackedColorArray()
		for uv: Vector2 in arr[Mesh.ARRAY_TEX_UV]:
			colour.append(palette[clampi(int(uv.x/10.),0,3)])
		arr[Mesh.ARRAY_COLOR]=colour
	if key=="road":
		arr[Mesh.ARRAY_TEX_UV2] = _array(count,TYPE_PACKED_VECTOR2_ARRAY,8)
		arr[Mesh.ARRAY_COLOR] = _array(count,TYPE_PACKED_COLOR_ARRAY,16)
	if key in ["snow","ledge"]:
		arr[Mesh.ARRAY_COLOR] = _array(count,TYPE_PACKED_COLOR_ARRAY,16)
	arr[Mesh.ARRAY_INDEX] = _take(indices*4).to_int32_array()
	var normals := PackedVector3Array()
	normals.resize(count)
	normals.fill(Vector3.UP)
	if key in ["road","grit","snow"]:
		normals = _slope_normals(arr[Mesh.ARRAY_VERTEX],arr[Mesh.ARRAY_INDEX])
	arr[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	if not materials.has(material_key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = picture("stone" if key in ["vault","retaining","plinth","coping","web"] else ("cut" if key=="ledge" else material_key))
		if key in ["coping","web"]:
			m.albedo_color = Color(.49,.51,.55)
		if key=="vault":
			m.albedo_color = Color(.29,.31,.34)
		m.vertex_color_use_as_albedo = key=="front"
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if key in ["trees","grove","beam","fans","catch"]:
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .52
		materials[material_key] = m
	mesh.surface_set_material(0,materials[material_key])
	if key in ["trees","front","roof","beam","stone"]:
		# Reuse the two-triangle silhouettes and their alpha masks.
		# Hysteresis avoids toggling a batch on the edge of the range.
		var proxy := MeshInstance3D.new()
		proxy.mesh = mesh
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.visibility_range_end = 52.
		proxy.visibility_range_end_margin = 5.
		add_child(proxy)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if key!="snow":
		node.visibility_range_end = 420.0 if key!="trees" else 185.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if key in ["trees","grove"]:
		node.name = "TreesMC"+str(get_child_count())
	node.add_to_group("mc_"+key)
	add_child(node)
	# The horizontal trim is narrower than the tyre. Do not give the
	# suspension ray a second road on top of the vertical barrier.
	if key in ["trees","grove","fans","coping"]:
		return
	var category := "beam" if key=="catch" else "ground" if key in ["road","grit","litter","snow","cut"] else key
	if not colliders.has(category):
		colliders[category] = PackedVector3Array()
	colliders[category].append_array(mesh.get_faces())

func set_shadow_bake(mode: int, dir: Vector3) -> void:
	shadow_mode = mode
	var alignment := dir.normalized().dot(Vector3(.569,.326,.755))
	for key in ["road","snow","grit","ledge"]:
		materials[key].set_shader_parameter("direct",smoothstep(.91,.998,alignment))
	_mat.set_shader_parameter("sun_toward",dir.normalized())

func configure() -> void:
	pass

func rebake() -> void:
	pass

func prime(_p: Vector3) -> void:
	pass

func update(_p: Vector3) -> void:
	_mat.set_shader_parameter("clean",car.mc_clean)
	materials.trees.set_shader_parameter("winter",car.mc_winter)
	if materials.get("snow") is ShaderMaterial:
		materials.grit.set_shader_parameter("weather",car.mc_winter)
		materials.snow.set_shader_parameter("weather",car.mc_winter)
		materials.ledge.set_shader_parameter("weather",car.mc_winter)

func load_test_corridor() -> void:
	pass
