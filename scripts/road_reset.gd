extends Node
## ROAD RESET - puts a car that has left a point-to-point stage back on the road where it left.
##
## Driver, 2026-12-22 (Col de Turini): "respawing limits are to far - after 10-15 meters the car
## should respawn - on the track so it wont get stuck and need to restart it". Until now the only
## nets were [R], which goes back to the START, and world.gd's VOID RESCUE, which needs a 25 m fall.
##
## Three ways to be off the stage, each with its own test:
##   1. more than `off_road_m` outside the road's EDGE (not its centreline - road widths differ);
##   2. on the road again, but on a DIFFERENT LEG: stacked hairpin legs can be closer together than
##      `off_road_m`, so a car that slides down the bank never gets far from "a" road. The arc length
##      gives it away: it moved further along the road than the car itself travelled;
##   3. on its roof or side for `overturned_s`: it cannot drive out of that.
## Only generated / imported stages. The calibration map stays open ground on purpose.

var car                                   ## vehicle_m2
var area                                  ## StageArea (anything with gen.centreline, in_area, height_at)

@export var off_road_m := 12.0            ## metres outside the road edge before the car is put back
@export var leg_skip_m := 40.0            ## road gained beyond the distance driven that means another leg.
                                          ## Clipping the inside of one hairpin gains less than this.
@export var overturned_s := 3.0
@export var set_back_m := 5.0             ## placed this far before the point where it left

const EVERY := 6                          ## physics ticks between checks: 20 Hz, 2 m of travel at 150 km/h
const TELEPORT_M := 25.0                  ## moved further than this between checks: [R], [B] or a tunnel

var resets := 0
var last_reason := ""
var _tick := 0
var _have := false
var _road_s := 0.0                        ## arc length where the car was last on the road
var _leg_s := 0.0
var _leg_travel := 0.0
var _off_dist := 0.0                      ## metres driven since then
var _last_p := Vector3.ZERO
var _over_t := 0.0

func _physics_process(delta: float) -> void:
	_tick += 1
	if _tick % EVERY != 0:
		return
	if car == null or area == null or area.gen == null or area.gen.centreline == null:
		return
	var p: Vector3 = car.global_position
	if not area.in_area(p.x, p.z):
		_have = false
		return
	var cl: Centreline = area.gen.centreline
	var np: Dictionary = cl.nearest_point(p.x, p.z)
	var s: float = float(np["s"])
	var moved: float = p.distance_to(_last_p)
	_last_p = p
	if moved > TELEPORT_M:
		_have = false
	# past either END of the road there is only the map edge and the tunnel, which stay open
	if s <= 0.5 or s >= cl.length() - 0.5:
		_have = false
		return
	var outside: float = absf(float(np["lateral"])) - float(np["width"]) * 0.5
	if not _have:
		if outside > 0.0:
			return                            # not seen on this road yet: nowhere to put it back
		_have = true
		_road_s = s
		_leg_s = s
		_leg_travel = 0.
		_off_dist = 0.0
		_over_t = 0.0
		return
	_off_dist += moved
	_leg_travel += moved
	# On the inside of a bend the car travels a shorter arc than the
	# centreline. Account for the missing arc (offset times turn angle).
	if area.imported:
		var turning: float=absf(float(np.curvature)*float(np.lateral))
		_leg_travel+=moved*minf(turning,1.)
	# Follow the same leg along its shoulder without moving the manual
	# recovery point. A switchback shortcut can shorten the travelled arc.
	if area.imported and absf(np.lateral)<=maxf(6.1,np.width*.5+3.1) and (absf(s-_leg_s)<=_leg_travel+leg_skip_m or (_leg_travel>leg_skip_m and absf(s-_leg_s)<1.5*_leg_travel)):
		var local: Dictionary=cl.point_at(s)
		if absf(p.y-local.pos.y)<1.6:
			_leg_s=s
			_leg_travel=0.
	_over_t = _over_t + delta * float(EVERY) if car.global_transform.basis.y.y < 0.35 else 0.0
	if _over_t >= overturned_s:
		_put_back(cl, "overturned")
	elif outside > off_road_m:
		_put_back(cl, "%.0f m off the road" % outside)
	elif outside <= 0.0 and absf(s - _leg_s) > _leg_travel + leg_skip_m:   # ON the other leg, not just nearer it
		# In plan view a car on the upper shoulder can already be
		# "on" the lower deck. Require arrival at its elevation too.
		if area.imported:
			var deck: Dictionary = cl.point_at(s)
			if absf(p.y - deck.pos.y) > 1.6 or _near_own_verge(cl,p):
				return
		_put_back(cl, "fell to another leg of the road")
	elif outside <= 0.0:
		_road_s = s
		_leg_s = s
		_leg_travel = 0.
		_off_dist = 0.0

# Only run on a proposed jump. Test reachable pavement in three
# dimensions, allowing the body height and crossfall above its deck.
func _near_own_verge(cl: Centreline,p: Vector3) -> bool:
	var reach := _leg_travel + leg_skip_m
	var last := minf(cl.length(),_leg_s+reach)
	var test := maxf(0.,_leg_s-reach)
	while test <= last:
		var q: Dictionary=cl.point_at(test)
		var offset: Vector3=p-q.pos
		if absf(offset.y)<1.6 and Vector2(offset.x,offset.z).length()<=maxf(6.1,q.width*.5+3.1):
			return true
		test+=.75
	return false

## The driver asks for it (Y on the pad): the nearest point of the road the car was ON. Nearest road by
## map position alone can be the other leg of a stacked hairpin. False = no stage road seen yet.
func back_to_road() -> bool:
	if not _have:
		return false
	var cl: Centreline = area.gen.centreline
	var p: Vector3 = car.global_position
	var reach: float = _off_dist + leg_skip_m
	var s: float = maxf(_road_s - reach, 0.0)
	var best_s: float = _road_s
	var best := INF
	while s <= minf(_road_s + reach, cl.length()):
		var q: Vector3 = cl.point_at(s)["pos"]
		var d: float = Vector2(q.x - p.x, q.z - p.z).length_squared() + (q.y - p.y) * (q.y - p.y)
		if d < best:
			best = d
			best_s = s
		s += 1.0
	_place(cl, best_s, "asked for")
	_road_s = best_s
	return true

## Arc length where the car was last on the road, or -1 when it has not been on it yet.
func road_s() -> float:
	return _road_s if _have else -1.0

## Stand the car on the road at arc length `s` (stage_jump.gd).
func jump_to(s: float) -> void:
	_place(area.gen.centreline, s, "jumped")
	_road_s = s
	_have = true

func _put_back(cl: Centreline, why: String) -> void:
	_place(cl, _road_s - set_back_m, why)

func _place(cl: Centreline, s: float, why: String) -> void:
	var pt: Dictionary = cl.point_at(clampf(s, 0.0, cl.length()))
	var pos: Vector3 = pt["pos"]
	var h: Vector2 = pt["heading"]
	var o := Vector3(pos.x, float(area.height_at(pos.x, pos.z)) + 1.0, pos.z)
	car.place_at(Transform3D(Basis(), o).looking_at(o + Vector3(h.x, 0.0, h.y), Vector3.UP))
	_last_p = o
	_leg_s=s
	_leg_travel=0.
	_off_dist = 0.0
	_over_t = 0.0
	resets += 1
	last_reason = why
