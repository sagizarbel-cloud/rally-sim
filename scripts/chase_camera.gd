extends Camera3D
## Simple smoothed chase camera. Sits behind + above the target and looks at it.

var target: Node3D

@export var distance := 4.0     # metres behind (8.0 until 2026-12-21: the user asked for half)
@export var height := 1.6       # metres above (halved with distance, so the angle onto the car is kept)
@export var look_height := 1.0  # aim point above target origin
@export var smooth := 6.0       # position lerp speed
## How much the car's SPEED pulls the camera back, 0..1. A plain position lerp trails a moving
## target by speed / smooth metres - 5 m at 108 km/h on top of `distance` - so the faster you went
## the further away the car got. Before the lerp the camera is now carried along by
## (1 - speed_lag) of the car's own velocity: 1.0 is the old behaviour, 0 is no speed pull at all.
## Turns, bumps and braking still ease in through `smooth`, which is the part worth keeping.
@export var speed_lag := 0.25

# Right-stick look (driven by world.gd): the camera ORBITS the car rather than turning in place,
# so third person keeps the car in frame while you look around it. Yaw is taken about world UP,
# not the car's own up, so the orbit doesn't tumble when the car rolls or pitches.
var orbit_yaw := 0.0            # rad, 0 = directly behind
var orbit_pitch := 0.0          # rad, + = rise and look down on the car

func _ready() -> void:
	current = true

func _physics_process(delta: float) -> void:
	if target == null:
		return
	var t := target.global_transform
	# target forward is -Z, so +Z (t.basis.z) is directly behind it
	var behind := t.basis.z.rotated(Vector3.UP, orbit_yaw)
	var desired := t.origin + behind * distance + Vector3.UP * (height + sin(orbit_pitch) * distance)
	var vel := Vector3.ZERO
	if target is RigidBody3D:
		vel = (target as RigidBody3D).linear_velocity
	var carried := global_position + vel * delta * (1.0 - clampf(speed_lag, 0.0, 1.0))
	global_position = carried.lerp(desired, clampf(smooth * delta, 0.0, 1.0))
	look_at(t.origin + Vector3.UP * look_height, Vector3.UP)
