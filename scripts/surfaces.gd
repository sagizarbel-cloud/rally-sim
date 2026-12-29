extends RefCounted
## Makes the materials of built things and props: a colour, with relief and light and dark from one of the
## tiling pictures that tools/ground_detail/make.py paints. Tab "Ground detail" OFF (the global shader value
## ground_detail) turns every one of them back to its plain colour.

## picture -> [metres one tile covers, steepest slope it holds]: the scale() and the last number of save() in make.py
const PICTURES := {"gravel": [4.0, 1.2], "verge": [4.0, 3.0], "asphalt": [2.5, 0.6], "concrete": [4.0, 0.35],
		"bark": [1.0, 1.5]}
static var _props := {}                  ## one material per look, however many posts share it

static func flat(picture: String, col: Color, rough: float) -> ShaderMaterial:
	## For boxes and near-level sheets: one reading, on the axes the face lies along.
	var m := _make("res://shaders/built_surface.gdshader", picture, col, rough)
	m.set_shader_parameter("wide", 1.0 if picture == "asphalt" else 0.0)      # a turned reading would set concrete's joints askew
	return m

static func prop(picture: String, col: Color, rough := 1.0, relief := 1.0, zoom := 1.0) -> ShaderMaterial:
	## For round things (trunks, posts, crowns): three readings blended by which way the surface faces.
	## zoom > 1 draws the picture smaller. Meant for things that share a look, so equal ones share a material.
	var key := [picture, col, rough, relief, zoom]
	if not _props.has(key):
		var m := _make("res://shaders/prop_surface.gdshader", picture, col, rough)
		m.set_shader_parameter("relief", relief)
		m.set_shader_parameter("per_metre", zoom / float(PICTURES[picture][0]))
		_props[key] = m
	return _props[key]

static func _make(shader: String, picture: String, col: Color, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("tex", load("res://assets/ground/%s.png" % picture))
	m.set_shader_parameter("per_metre", 1.0 / float(PICTURES[picture][0]))
	m.set_shader_parameter("slope_max", float(PICTURES[picture][1]))
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("rough", rough)
	return m
