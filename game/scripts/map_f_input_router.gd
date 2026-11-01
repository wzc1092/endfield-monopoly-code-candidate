class_name MapFInputRouter
extends RefCounted

## REBUILD01 input translation only.  This object converts raw devices into
## stable commands; MapFPlayable decides whether a command is legal now.

var _left_stick_direction := ""
var _left_stick := Vector2.ZERO

static func install_menu_bindings() -> void:
	# Do not assume the engine's built-in UI actions include joypad bindings.
	# Preserve keyboard defaults and add each missing binding only once.
	var buttons := {"ui_accept":JOY_BUTTON_A, "ui_cancel":JOY_BUTTON_B,
		"ui_up":JOY_BUTTON_DPAD_UP, "ui_down":JOY_BUTTON_DPAD_DOWN,
		"ui_left":JOY_BUTTON_DPAD_LEFT, "ui_right":JOY_BUTTON_DPAD_RIGHT,
		"ui_focus_next":JOY_BUTTON_RIGHT_SHOULDER, "ui_focus_prev":JOY_BUTTON_LEFT_SHOULDER}
	for action in buttons:
		if not InputMap.has_action(action): InputMap.add_action(action)
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = buttons[action]
		if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)
	for action in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = JOY_AXIS_LEFT_X if action in ["ui_left", "ui_right"] else JOY_AXIS_LEFT_Y
		event.axis_value = -1.0 if action in ["ui_left", "ui_up"] else 1.0
		if not InputMap.action_has_event(action, event): InputMap.action_add_event(action, event)

func reset() -> void:
	_left_stick_direction = ""
	_left_stick = Vector2.ZERO

func command_for_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		if not event.pressed or event.echo: return {}
		if event.keycode == KEY_TAB: return {"command":"MENU_PREVIOUS" if event.shift_pressed else "MENU_NEXT", "device":"KEYBOARD"}
		return {"command":command_for_keycode(event.keycode), "device":"KEYBOARD"}
	if event is InputEventJoypadButton:
		if not event.pressed: return {}
		return {"command":command_for_joy_button(event.button_index), "device":"GAMEPAD"}
	if event is InputEventJoypadMotion:
		return {"command":command_for_left_stick(event.axis, event.axis_value), "device":"GAMEPAD"}
	return {}

func command_for_keycode(keycode: Key) -> String:
	match keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: return "CONFIRM"
		KEY_ESCAPE: return "CANCEL"
		KEY_G: return "GO"
		KEY_P: return "PAUSE"
		KEY_F1: return "CAMERA_OVERVIEW"
		KEY_F2: return "CAMERA_FOLLOW"
		KEY_F3: return "PUBLIC_ASSETS"
		KEY_UP, KEY_W: return "ROUTE_NORTH"
		KEY_DOWN, KEY_S: return "ROUTE_SOUTH"
		KEY_LEFT, KEY_A: return "ROUTE_WEST"
		KEY_RIGHT, KEY_D: return "ROUTE_EAST"
		KEY_1: return "ROUTE_INDEX_1"
		KEY_2: return "ROUTE_INDEX_2"
		KEY_3: return "ROUTE_INDEX_3"
		KEY_4: return "ROUTE_INDEX_4"
		KEY_5: return "ROUTE_INDEX_5"
		KEY_6: return "ROUTE_INDEX_6"
		KEY_7: return "ROUTE_INDEX_7"
		KEY_8: return "ROUTE_INDEX_8"
		KEY_9: return "ROUTE_INDEX_9"
	return ""

func command_for_joy_button(button: JoyButton) -> String:
	match button:
		JOY_BUTTON_A: return "CONFIRM"
		JOY_BUTTON_B: return "CANCEL"
		JOY_BUTTON_START: return "PAUSE"
		JOY_BUTTON_LEFT_SHOULDER: return "MENU_PREVIOUS"
		JOY_BUTTON_RIGHT_SHOULDER: return "MENU_NEXT"
		JOY_BUTTON_DPAD_UP: return "ROUTE_NORTH"
		JOY_BUTTON_DPAD_DOWN: return "ROUTE_SOUTH"
		JOY_BUTTON_DPAD_LEFT: return "ROUTE_WEST"
		JOY_BUTTON_DPAD_RIGHT: return "ROUTE_EAST"
	return ""

func command_for_left_stick(axis: JoyAxis, value: float) -> String:
	if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]: return ""
	if axis == JOY_AXIS_LEFT_X: _left_stick.x = value
	else: _left_stick.y = value
	# Axis messages arrive separately: a centred Y message must not release
	# a held X direction. Use hysteresis to suppress dead-zone jitter.
	var strength := maxf(absf(_left_stick.x), absf(_left_stick.y))
	if strength < 0.45:
		_left_stick_direction = ""
		return ""
	if strength < 0.68: return ""
	var next_direction := ""
	if absf(_left_stick.x) >= absf(_left_stick.y):
		next_direction = "ROUTE_EAST" if _left_stick.x > 0.0 else "ROUTE_WEST"
	else: next_direction = "ROUTE_SOUTH" if _left_stick.y > 0.0 else "ROUTE_NORTH"
	if next_direction == _left_stick_direction: return ""
	_left_stick_direction = next_direction
	return next_direction
