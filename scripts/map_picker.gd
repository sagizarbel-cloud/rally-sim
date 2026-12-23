extends HBoxContainer
## The "Map" row at the top of the menus, laid out like the tuning panel's car picker. Picking one does
## what [B] does: the car goes to that map's start and the clock is reset.

const STAGE := 3                         ## time_trial's slot for the stage, after the three circuits

var time_trial                           ## time_trial.gd: owns the list of maps and the active one
var pick := OptionButton.new()
var _want := -1                          ## chosen, waiting for the next physics tick

func _ready() -> void:
	var lbl := Label.new()
	lbl.text = "Map"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.focus_mode = Control.FOCUS_NONE
	for n in time_trial.NAMES.slice(0, STAGE if _imported() else time_trial.NAMES.size()):
		pick.add_item(String(n))
	if _imported():                      # started with --mc=N: all nine sections, one loaded at a time
		for i in range(1, 10):
			pick.add_item(time_trial.area.gen.title_of(i))
	pick.item_selected.connect(func(i: int): _want = i)
	add_child(lbl)
	add_child(pick)

## Switching MOVES THE CAR, and that only sticks inside a physics tick. Done straight from the menu's
## input event, the track changed but the car stayed where it was (measured: 181 m from the start).
func _physics_process(_delta: float) -> void:
	if _want >= 0:
		if _imported() and _want >= STAGE:
			var section := _want - STAGE + 1
			if section != time_trial.area.gen.section:
				time_trial.area.load_section(section)      # holds the game while the ground is built
			time_trial._switch_circuit(STAGE)
		else:
			time_trial._switch_circuit(_want)
		_want = -1

func _imported() -> bool:
	return time_trial.area != null and time_trial.area.imported

func _row() -> int:
	if _imported() and time_trial._active == STAGE:
		return STAGE + time_trial.area.gen.section - 1
	return time_trial._active

func _process(_delta: float) -> void:
	if _want < 0 and is_visible_in_tree() and pick.selected != _row():
		pick.select(_row())      # changed by [B], the d-pad or the other menu's row
