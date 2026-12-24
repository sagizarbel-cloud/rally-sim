extends Node
## Monte Carlo sessions only (started with --mc=N): jump along the section being driven, and change
## section, without opening a menu.
##
##   [ and ]   or d-pad left / right : previous / next point, one every `step_m` from the start gate
##   ; and '   or d-pad down / up    : previous / next section, MC1-MC9
##
## world.gd only builds this node for an imported section, so in every other session the d-pad keeps
## what it does there (next circuit, time of day, HUD size). Here those stay on their keys.

var car                                  ## vehicle_m2
var area                                 ## StageArea holding the imported section
var time_trial                           ## time_trial.gd: owns the clock and the active track
var road_reset                           ## road_reset.gd: knows which hairpin leg the car is on
var pace_notes                           ## pace_notes.gd
var chase_camera                         ## chase_camera.gd

@export var step_m := 500.0              ## road between two points
@export var runup_m := 45.0              ## the first point is this far before the start gate, as a spawn is
@export var settle_s := 0.7              ## a section loads this long after the last press, so several
                                         ## presses skip ahead instead of loading each one on the way

const STAGE := 3                         ## time_trial's slot for the section
const SECTIONS := 9
const DPAD := {
	"jump_back": JOY_BUTTON_DPAD_LEFT, "jump_forward": JOY_BUTTON_DPAD_RIGHT,
	"section_prev": JOY_BUTTON_DPAD_DOWN, "section_next": JOY_BUTTON_DPAD_UP,
}
const KEYS := {
	"jump_back": KEY_BRACKETLEFT, "jump_forward": KEY_BRACKETRIGHT,
	"section_prev": KEY_SEMICOLON, "section_next": KEY_APOSTROPHE,
}

var _want := 0                           ## section waiting to load, 0 = none
var _wait := 0.0

func _ready() -> void:
	for action in InputMap.get_actions():
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton and ev.button_index in DPAD.values() \
					and not String(action).begins_with("ui_"):
				InputMap.action_erase_event(action, ev)
	for action in DPAD:
		InputMap.add_action(action)
		var b := InputEventJoypadButton.new()
		b.button_index = DPAD[action]
		InputMap.action_add_event(action, b)
		var k := InputEventKey.new()
		k.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, k)

## Both move the car, which only sticks inside a physics tick (see map_picker.gd).
func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("section_next"):
		_ask(1)
	elif Input.is_action_just_pressed("section_prev"):
		_ask(-1)
	elif Input.is_action_just_pressed("jump_forward"):
		_jump(1)
	elif Input.is_action_just_pressed("jump_back"):
		_jump(-1)
	if _want > 0:
		_wait -= delta
		if _wait <= 0.0:
			var section := _want
			_want = 0
			time_trial.go_to_section(section)      # holds the game for a few seconds
			_snap_camera()

func _ask(dir: int) -> void:
	var from: int = _want if _want > 0 else int(area.gen.section)
	_want = wrapi(from + dir, 1, SECTIONS + 1)
	_wait = settle_s
	time_trial.flash("Loading %s" % area.gen.title_of(_want), settle_s + 0.5)

func last_point() -> int:
	return int(floor((float(area.gen.timed_end_s) - float(area.gen.timed_start_s) - runup_m) / step_m))

## Which point a press goes to, from `rel` metres past the start gate. Back returns to the point just
## passed first, and to the one before it when the car is still close to that.
func target(rel: float, dir: int) -> int:
	var k: int
	if dir > 0:
		k = maxi(int(floor((rel + 60.0) / step_m)) + 1, 1)
	else:
		k = int(ceil((rel - 100.0) / step_m)) - 1
	return wrapi(k, 0, last_point() + 1)

func _jump(dir: int) -> void:
	var start: float = area.gen.timed_start_s
	if time_trial._active != STAGE:              # on one of the three circuits: back to the section
		time_trial.go_to_section(area.gen.section)
	else:
		var p: Vector3 = car.global_position
		# the leg the car is ON; the nearest road on the map can be another leg of the hairpins
		var s: float = road_reset.road_s()
		if s < 0.0:
			s = float(area.gen.centreline.nearest_point(p.x, p.z)["s"])
		var k := target(s - start, dir)
		road_reset.jump_to(start + (k * step_m if k > 0 else -runup_m))
		# A run that skipped road cannot be scored. The clock starts again at the start gate.
		time_trial._reset_lap(car.global_position)
		pace_notes.rearm()
		time_trial.flash("%s   km %.1f of %.1f" % [area.gen.title, k * step_m / 1000.0,
				(float(area.gen.timed_end_s) - start) / 1000.0], 2.5)
	_snap_camera()

## The chase camera eases after the car; over a jump that is a flight through the mountain.
func _snap_camera() -> void:
	var t: Transform3D = car.global_transform
	chase_camera.global_position = t.origin + t.basis.z * chase_camera.distance + Vector3.UP * chase_camera.height
