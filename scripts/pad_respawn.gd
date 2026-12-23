extends Node
## Y on the pad. TAP: back onto the nearest road, facing the way it runs, with the run, tyre wear and
## damage kept. HOLD for `hold_s`: restart the track, exactly as [R] does.

var car                                  ## vehicle_m2
var stage                                ## stage.gd, the calibration map
var stage_area                           ## StageArea, the generated stage
var time_trial                           ## knows the active circuit and owns the centrelines

@export var hold_s := 0.6

var _armed := false                      ## Y is down and has not done anything yet
var _t := 0.0

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("road_respawn"):
		_armed = true
		_t = 0.0
	if not _armed:
		return
	if not Input.is_action_pressed("road_respawn"):
		_armed = false
		_to_nearest_road()
		return
	_t += delta
	if _t >= hold_s:
		_armed = false
		_restart()

## Sent as the [R] action itself, because the car, the lap timer and the dirt patch each listen for it.
func _restart() -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = "reset"
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().physics_frame
		await get_tree().physics_frame

func _to_nearest_road() -> void:
	# On a stage, road_reset.gd (PR 13) knows which leg of a stacked hairpin the car was on; the nearest
	# road on the map alone can be the leg above or below. Absent until that PR merges.
	var rr := get_node_or_null("../RoadReset")
	if rr != null and rr.back_to_road():
		return
	var p: Vector3 = car.global_position
	var on_stage: bool = stage_area != null and stage_area.in_area(p.x, p.z)
	var cl: Centreline = null
	var s := 0.0
	if on_stage:
		cl = stage_area.gen.centreline
		# not the last metres at either end: the tunnel pads stand there (see spawn_transform)
		var lo: float = maxf(float(stage_area.gen.timed_start_s) - 45.0, 0.0)
		s = clampf(float(cl.nearest_point(p.x, p.z)["s"]), lo, cl.length() - 10.0)
	else:
		# the circuit being timed, or whichever is closest when that one is the stage
		var a: int = time_trial._active
		var best := INF
		for i in ([a] if a < 3 else [0, 1, 2]):
			var c: Centreline = time_trial.centrelines[i]
			var np: Dictionary = c.nearest_point(p.x, p.z)
			if absf(float(np["lateral"])) < best:
				best = absf(float(np["lateral"]))
				cl = c
				s = float(np["s"])
	var pt: Dictionary = cl.point_at(s)
	var pos: Vector3 = pt["pos"]
	var h: Vector2 = pt["heading"]
	var ground: float = stage_area.height_at(pos.x, pos.z) if on_stage else stage._height(pos.x, pos.z)
	var o := Vector3(pos.x, ground + 1.0, pos.z)
	car.place_at(Transform3D(Basis(), o).looking_at(o + Vector3(h.x, 0.0, h.y), Vector3.UP))
