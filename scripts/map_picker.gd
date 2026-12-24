extends HBoxContainer
## The "Map" row at the top of the menus, laid out like the tuning panel's car picker. Picking one does
## what [B] does: the car goes to that map's start and the clock is reset.

var time_trial                           ## time_trial.gd: owns the list of maps and the active one
var pick := OptionButton.new()
var _want := -1                          ## chosen, waiting for the next physics tick

func _ready() -> void:
	var lbl := Label.new()
	lbl.text = "Map"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.focus_mode = Control.FOCUS_NONE
	for n in time_trial.NAMES:
		pick.add_item(String(n))
	pick.item_selected.connect(func(i: int): _want = i)
	add_child(lbl)
	add_child(pick)

## Switching MOVES THE CAR, and that only sticks inside a physics tick. Done straight from the menu's
## input event, the track changed but the car stayed where it was (measured: 181 m from the start).
func _physics_process(_delta: float) -> void:
	if _want >= 0:
		time_trial._switch_circuit(_want)
		_want = -1

func _process(_delta: float) -> void:
	if _want < 0 and is_visible_in_tree() and pick.selected != time_trial._active:
		pick.select(time_trial._active)      # changed by [B], the d-pad or the other menu's row
