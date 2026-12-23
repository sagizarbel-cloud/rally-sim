class_name CloseFog
extends Node
## CLOSE FOG (sagi, 2026-12-22): draw only what is near the car, and let thick fog hide the cut.
##   sideways - everything fades out over the last part of `gfx_fog_range_m` and is gone at it;
##   downhill - ground more than `gfx_fog_height_m` BELOW the car is gone (hairpin legs, the valley);
##   on a climb the vertical part turns over: what is that far ABOVE the car is gone instead.
##
## The saving is not the fog, which costs the same per pixel at any distance. It is what the fog lets
## the renderer skip: the cameras' far plane comes in to the fog's end, so chunks, trees and walls past
## it are culled whole; meshes that span a stage and can never be culled by distance (the backdrop)
## are switched off through the group HIDES; and the sky shader is replaced by one flat colour.
##
## Everything here is put back exactly when it is switched off. [F] or the Tab panel.

const HIDES := "fog_hides"           ## GeometryInstance3Ds that only ever show beyond the fog
const CLEAR_SHARE := 0.3             ## share of the range that stays free of fog
const CLEAR_HEIGHT := 0.6            ## share of the height that stays free: the trees beside the road keep their tops
const FULL := 3.0                    ## exponent at the vertical limit: 1 - exp(-3) = 95% fog
const GRADE_FLAT := 0.01             ## at or below this climb the vertical fog lies BELOW the car...
const GRADE_CLIMB := 0.04            ## ...and from this climb on it hangs ABOVE; it swaps through zero between
const GRADE_TAU_S := 1.0             ## a crest or a bump must not turn the fog over

var world: Node                      ## world.gd: _env, _car, _sun and the cameras
var car: Node3D
var on := false

var _saved := {}
var _cams: Array = []                ## [camera, its own far]
var _grade := 0.0
var _key := false

func _process(delta: float) -> void:
	var k := Input.is_key_pressed(KEY_F)
	if k and not _key:
		car.set("gfx_close_fog", not bool(car.get("gfx_close_fog")))
	_key = k
	var want := bool(car.get("gfx_close_fog"))
	if want != on:
		if want:
			_switch_on()
		else:
			_switch_off()
	if on:
		_follow(delta)

func range_m() -> float:
	return maxf(float(car.get("gfx_fog_range_m")), 30.0)

func _switch_on() -> void:
	on = true
	var env: Environment = world._env
	for p in ["background_mode", "background_color", "reflected_light_source", "fog_mode", "fog_density", "fog_depth_begin",
			"fog_depth_end", "fog_depth_curve", "fog_height", "fog_height_density", "fog_aerial_perspective", "fog_sun_scatter"]:
		_saved[p] = env.get(p)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_curve = 1.0
	# One flat fog colour in every direction. Tinting it by the sky or the sun would make the fogged
	# ground differ from the background behind it, and the far plane would show as an edge.
	env.fog_aerial_perspective = 0.0
	env.fog_sun_scatter = 0.0
	env.background_mode = Environment.BG_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY    # as before: ambient and reflections stay the sky's
	_cams.clear()
	for c in world.find_children("*", "Camera3D", true, false):
		if c.get_viewport() == world.get_viewport() or c == world._rear_cam:
			_cams.append([c, (c as Camera3D).far])
	_grade = -(car.global_transform.basis.z).y

func _switch_off() -> void:
	on = false
	for p in _saved:
		world._env.set(p, _saved[p])
	_saved.clear()
	for e in _cams:
		if is_instance_valid(e[0]):
			(e[0] as Camera3D).far = e[1]
	_cams.clear()
	for n in get_tree().get_nodes_in_group(HIDES):
		if n.has_meta("fog_layers"):
			(n as VisualInstance3D).layers = int(n.get_meta("fog_layers"))
			n.remove_meta("fog_layers")

func _follow(delta: float) -> void:
	var env: Environment = world._env
	var r := range_m()
	env.fog_depth_begin = r * CLEAR_SHARE
	env.fog_depth_end = r
	# The background is drawn without fog, so it is handed the colour full fog has. Read live: the time
	# of day changes it. Encoded TWICE because Godot 4.4's Forward+ decodes a background colour twice
	# (measured 2026-12-22: encoded once, 125,161,199 on screen beside fog at 175,190,206). If fogged
	# trees ever stand out from the background again, on another engine version, look here first.
	var e: float = env.fog_light_energy
	var l: Color = env.fog_light_color.srgb_to_linear()
	env.background_color = Color(l.r * e, l.g * e, l.b * e).linear_to_srgb().linear_to_srgb()
	for c in _cams:
		if is_instance_valid(c[0]):
			(c[0] as Camera3D).far = minf(float(c[1]), r * 1.02)
	# By layers, not `visible`: the streamer owns the backdrop's visibility and would switch it back.
	for n in get_tree().get_nodes_in_group(HIDES):
		if not n.has_meta("fog_layers"):
			n.set_meta("fog_layers", (n as VisualInstance3D).layers)
			(n as VisualInstance3D).layers = 0
	# Godot has ONE height fog: below `fog_height` for a positive density, above it for a negative one.
	_grade = lerpf(_grade, -(car.global_transform.basis.z).y, 1.0 - exp(-delta / GRADE_TAU_S))
	var h := maxf(float(car.get("gfx_fog_height_m")), 5.0)
	var side := 1.0 - 2.0 * clampf(inverse_lerp(GRADE_FLAT, GRADE_CLIMB, _grade), 0.0, 1.0)   # +1 below .. -1 above
	var start := h * CLEAR_HEIGHT
	env.fog_height = car.global_position.y - (start if side >= 0.0 else -start)
	env.fog_height_density = side * FULL / (h - start)
