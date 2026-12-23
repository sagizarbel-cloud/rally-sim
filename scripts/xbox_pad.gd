extends Node
## Makes a WIRED Xbox One / Series pad drive the car on macOS.
##
## Godot 4.4 takes pads from Apple's GameController framework. On this Mac (macOS 15.0, Series X|S
## pad over USB) that framework lists the pad but never passes on its input: measured 2026-12-22,
## 436 raw reports reached the HID layer during a press test and GameController delivered 0 events.
## So the pad shows up as connected and is dead. It is NOT a missing button mapping:
## `is_joy_known()` is false for every pad on this path, and unmapped input passes straight through.
##
## tools/xbox_pad/xbox_pad reads the raw reports and sends them here over localhost UDP. They are
## fed in as ordinary joypad events on the pad's own device id, so the input map, get_joy_axis(), the
## HUD and the frame log need no special case. If macOS ever delivers the pad's input itself,
## `_input` sees an event that is not ours and this node stands down.

const HELPER := "res://tools/xbox_pad/xbox_pad"
const REPORT_LEN := 19
const TAG := &"xbox_pad"

## [byte in the report, bit, Godot button]
const BUTTONS := [
	[4, 0x04, JOY_BUTTON_START], [4, 0x08, JOY_BUTTON_BACK],
	[4, 0x10, JOY_BUTTON_A], [4, 0x20, JOY_BUTTON_B],
	[4, 0x40, JOY_BUTTON_X], [4, 0x80, JOY_BUTTON_Y],
	[5, 0x01, JOY_BUTTON_DPAD_UP], [5, 0x02, JOY_BUTTON_DPAD_DOWN],
	[5, 0x04, JOY_BUTTON_DPAD_LEFT], [5, 0x08, JOY_BUTTON_DPAD_RIGHT],
	[5, 0x10, JOY_BUTTON_LEFT_SHOULDER], [5, 0x20, JOY_BUTTON_RIGHT_SHOULDER],
	[5, 0x40, JOY_BUTTON_LEFT_STICK], [5, 0x80, JOY_BUTTON_RIGHT_STICK],
]

var _udp := PacketPeerUDP.new()
var _pid := -1
var _axes := {}       # last value sent, per axis
var _held := {}       # last state sent, per button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_name() != "macOS" or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	if _udp.bind(0, "127.0.0.1") != OK:
		push_warning("xbox_pad: no local port, a wired Xbox pad will not work")
		set_process(false)
		return
	_pid = OS.create_process(ProjectSettings.globalize_path(HELPER), [str(_udp.get_local_port())])
	if _pid <= 0:
		push_warning("xbox_pad: helper did not start, a wired Xbox pad will not work")

func _exit_tree() -> void:
	_stop()

func _stop() -> void:
	set_process(false)
	_udp.close()
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1

func _process(_delta: float) -> void:
	while _udp.get_available_packet_count() > 0:
		_apply(_udp.get_packet())

func _input(e: InputEvent) -> void:
	if _pid > 0 and (e is InputEventJoypadButton or e is InputEventJoypadMotion) \
			and not e.has_meta(TAG) and e.device == _xbox_device():
		print("xbox_pad: macOS is delivering the pad itself, helper stopped")
		_stop()

## The id Godot gave the Xbox pad, or -1. macOS calls the wired one just "Controller".
func _xbox_device() -> int:
	for id in Input.get_connected_joypads():
		var n := Input.get_joy_name(id).to_lower()
		if n == "controller" or n.contains("xbox"):
			return id
	return -1

## One packet: byte 0 = connected, then the raw report. Pulling the cable releases everything.
func _apply(p: PackedByteArray) -> void:
	var r := p.slice(1)
	if p.is_empty() or p[0] == 0:
		if _axes.is_empty():
			return                       # nothing was ever pressed, so there is nothing to release
		r.resize(REPORT_LEN)
		r.fill(0)
	if r.size() < REPORT_LEN:
		return
	var dev := maxi(_xbox_device(), 0)
	_axis(dev, JOY_AXIS_TRIGGER_LEFT, r.decode_u16(6) / 1023.0)
	_axis(dev, JOY_AXIS_TRIGGER_RIGHT, r.decode_u16(8) / 1023.0)
	_axis(dev, JOY_AXIS_LEFT_X, r.decode_s16(10) / 32767.0)
	_axis(dev, JOY_AXIS_LEFT_Y, -r.decode_s16(12) / 32767.0)      # the pad's up is +, Godot's is -
	_axis(dev, JOY_AXIS_RIGHT_X, r.decode_s16(14) / 32767.0)
	_axis(dev, JOY_AXIS_RIGHT_Y, -r.decode_s16(16) / 32767.0)
	for b in BUTTONS:
		var down: bool = (r[b[0]] & b[1]) != 0
		if down != _held.get(b[2], false):
			_held[b[2]] = down
			var e := InputEventJoypadButton.new()
			e.button_index = b[2]
			e.pressed = down
			e.pressure = 1.0 if down else 0.0
			_send(e, dev)

func _axis(dev: int, axis: JoyAxis, value: float) -> void:
	value = clampf(value, -1.0, 1.0)
	if value == _axes.get(axis, 0.0):
		_axes[axis] = value
		return
	_axes[axis] = value
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	_send(e, dev)

func _send(e: InputEvent, dev: int) -> void:
	e.device = dev
	e.set_meta(TAG, true)
	Input.parse_input_event(e)
