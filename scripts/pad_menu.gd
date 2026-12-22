extends CanvasLayer
## Drives the on-screen menus from a pad: the HUD menu and the tuning panel.
##
## Menu button (START): open the HUD menu, or close whatever is open. D-pad up/down moves the
## selection, left/right changes the selected value, A presses it, B goes back.
##
## Godot's own focus navigation is not used: it also listens to the arrow keys and the left stick,
## which drive the car while a menu is open. That is why every menu control is FOCUS_NONE.
##
## The game keeps running behind a menu, so while one is open the d-pad, A and B are taken off the
## driving actions and given back when it closes: otherwise "select" would also change gear.

var hud                                  ## hud.gd
var tuning                               ## tuning_panel.gd

const NAV := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const REPEAT_DELAY := 0.35               ## s a d-pad direction is held before it repeats
const REPEAT_EVERY := 0.07

var _open: Control = null                ## the panel being navigated
var _sel: Control = null
var _taken: Array = []                   ## [action, event] pairs to give back
var _held := -1                          ## d-pad button being held
var _repeat_t := 0.0
var _from_menu := false                  ## tuning was reached from the HUD menu, so B returns there
var _mark: Panel

func _ready() -> void:
	layer = 50
	_mark = Panel.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.75, 0.2, 0.15)
	sb.border_color = Color(1.0, 0.75, 0.2)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	_mark.add_theme_stylebox_override("panel", sb)
	_mark.visible = false
	add_child(_mark)

func _exit_tree() -> void:
	_give_back()                         # InputMap is global: never leave it stripped

func _process(delta: float) -> void:
	_sync()
	if _open == null:
		return
	if _held >= 0:
		_repeat_t -= delta
		if _repeat_t <= 0.0:
			_repeat_t = REPEAT_EVERY
			if _held in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN] or _sel is Slider:
				_dpad(_held)             # a held press must not race through maps or cars
	_mark.visible = _sel != null
	if _sel != null:
		var r := _sel.get_global_rect().grow(4.0)
		_mark.position = r.position
		_mark.size = r.size

func _input(e: InputEvent) -> void:
	if not (e is InputEventJoypadButton) or hud._rebinding:
		return
	var b: int = (e as InputEventJoypadButton).button_index
	if not e.pressed:
		if b == _held:
			_held = -1
		return
	_sync()
	if b == JOY_BUTTON_START and not InputMap.event_is_action(e, "hud_menu"):
		if _open != null:
			_close()
		else:
			hud.set_menu_open(true)
		_sync()
	elif _open == null:
		return
	elif b == JOY_BUTTON_A:
		_press()
	elif b == JOY_BUTTON_B:
		var back: bool = _from_menu and _open == tuning._panel
		_close()
		if back:
			hud.set_menu_open(true)
		_sync()
	elif b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_held = b
		_repeat_t = REPEAT_DELAY
		_dpad(b)

func _close() -> void:
	hud.set_menu_open(false)
	tuning.set_open(false)

## Follow whichever panel is showing, however it was opened (pad, keyboard or mouse).
func _sync() -> void:
	var now: Control = null
	if tuning._panel.visible:
		now = tuning._panel
	elif hud._menu.visible:
		now = hud._menu
	if now == _open:
		return
	_from_menu = now == tuning._panel and _open == hud._menu
	_select(null)
	_open = now
	_held = -1
	_mark.visible = false
	if now == null:
		_give_back()
		return
	_take()
	var items := _items(now)
	if not items.is_empty():
		_select(items[0])

func _take() -> void:
	if not _taken.is_empty():
		return
	for action in InputMap.get_actions():
		if action == &"hud_menu" or String(action).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton and ev.button_index in NAV:
				_taken.append([action, ev])
	for t in _taken:
		InputMap.action_erase_event(t[0], t[1])   # also releases the action if it is held

func _give_back() -> void:
	for t in _taken:
		InputMap.action_add_event(t[0], t[1])
	_taken.clear()

func _items(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if (c is BaseButton or c is Slider) and (c as Control).is_visible_in_tree():
			out.append(c)
		else:
			out += _items(c)
	return out

func _select(c: Control) -> void:
	if _sel != null:
		_sel.mouse_exited.emit()         # the tuning panel's help banner follows hover
	_sel = c
	if c == null:
		return
	c.mouse_entered.emit()
	var p := c.get_parent()
	while p != null and p != _open:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
		p = p.get_parent()

func _dpad(b: int) -> void:
	if b == JOY_BUTTON_DPAD_UP or b == JOY_BUTTON_DPAD_DOWN:
		var items := _items(_open)
		if items.is_empty():
			return
		var i := items.find(_sel)
		_select(items[posmod(i + (1 if b == JOY_BUTTON_DPAD_DOWN else -1), items.size())])
		return
	var dir := 1 if b == JOY_BUTTON_DPAD_RIGHT else -1
	if _sel is Slider:
		_sel.value += dir * _sel.step
	elif _sel is OptionButton:
		_pick(_sel, dir)
	elif _sel is BaseButton and _sel.toggle_mode:
		_sel.button_pressed = dir > 0

func _press() -> void:
	if _sel is OptionButton:
		_pick(_sel, 1)
	elif _sel is BaseButton and _sel.toggle_mode:
		_sel.button_pressed = not _sel.button_pressed
	elif _sel is BaseButton:
		_sel.pressed.emit()
	_sync()                              # the button may have closed this menu or opened the other

func _pick(o: OptionButton, dir: int) -> void:
	var i := posmod(o.selected + dir, o.item_count)
	o.select(i)
	o.item_selected.emit(i)              # select() alone does not tell anyone
