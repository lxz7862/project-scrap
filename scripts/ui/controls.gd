class_name ScrapControls
extends RefCounted

static var current_mode := "kb_mouse"

static func setup(mode := "kb_mouse") -> void:
	apply_preset(mode)

static func apply_preset(mode: String) -> void:
	current_mode = "kb_only" if mode == "kb_only" else "kb_mouse"
	var actions := [
		"walk_left", "walk_right", "aim_up", "aim_down", "jump",
		"attack", "attack_2", "dorsal_1", "dorsal_2",
		"dash", "guard", "fit", "recover", "interact", "pause"
	]
	for act in actions:
		if InputMap.has_action(act):
			InputMap.action_erase_events(act)
		else:
			InputMap.add_action(act, 0.24)

	bind_events("walk_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [], JOY_AXIS_LEFT_X, -1)
	bind_events("walk_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [], JOY_AXIS_LEFT_X, 1)
	bind_events("aim_up", [KEY_W, KEY_UP], [], [], JOY_AXIS_LEFT_Y, -1)
	bind_events("aim_down", [KEY_S, KEY_DOWN], [], [], JOY_AXIS_LEFT_Y, 1)
	bind_events("jump", [KEY_SPACE], [JOY_BUTTON_A])
	bind_events("dash", [KEY_SHIFT], [JOY_BUTTON_B])
	bind_events("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])

	if current_mode == "kb_mouse":
		bind_events("attack", [KEY_J, KEY_Z], [JOY_BUTTON_X], [MOUSE_BUTTON_LEFT])
		bind_events("attack_2", [KEY_K], [JOY_BUTTON_Y], [MOUSE_BUTTON_RIGHT])
		bind_events("dorsal_1", [KEY_Q], [JOY_BUTTON_RIGHT_SHOULDER])
		bind_events("dorsal_2", [KEY_E], [], [], JOY_AXIS_TRIGGER_RIGHT, 1)
		bind_events("guard", [KEY_CTRL, KEY_C, KEY_L], [JOY_BUTTON_LEFT_SHOULDER], [MOUSE_BUTTON_MIDDLE], JOY_AXIS_TRIGGER_LEFT, 1)
		bind_events("interact", [KEY_F], [JOY_BUTTON_DPAD_DOWN])
		bind_events("recover", [], [JOY_BUTTON_DPAD_UP])
		bind_events("fit", [KEY_R], [])
	else:
		bind_events("attack", [KEY_J, KEY_Z], [JOY_BUTTON_X])
		bind_events("attack_2", [KEY_K, KEY_X], [JOY_BUTTON_Y])
		bind_events("dorsal_1", [KEY_U], [JOY_BUTTON_RIGHT_SHOULDER])
		bind_events("dorsal_2", [KEY_I], [], [], JOY_AXIS_TRIGGER_RIGHT, 1)
		bind_events("guard", [KEY_L, KEY_C], [JOY_BUTTON_LEFT_SHOULDER], [], JOY_AXIS_TRIGGER_LEFT, 1)
		bind_events("interact", [KEY_F], [JOY_BUTTON_DPAD_DOWN])
		bind_events("recover", [KEY_Q], [JOY_BUTTON_DPAD_UP])
		bind_events("fit", [KEY_E], [])

	add_axis("ui_left", JOY_AXIS_LEFT_X, -1)
	add_axis("ui_right", JOY_AXIS_LEFT_X, 1)
	add_axis("ui_up", JOY_AXIS_LEFT_Y, -1)
	add_axis("ui_down", JOY_AXIS_LEFT_Y, 1)

static func bind_events(action: StringName, keys: Array, buttons: Array, mouse_btns: Array = [], axis := -1, direction := 0) -> void:
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
	for button in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		InputMap.action_add_event(action, event)
	for mb in mouse_btns:
		var event := InputEventMouseButton.new()
		event.button_index = mb
		InputMap.action_add_event(action, event)
	if axis != -1:
		add_axis(action, axis, direction)

static func add_axis(action: StringName, axis: int, direction: int) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

static func badge(slot_id: String, mode: String, pad: bool) -> String:
	if pad:
		match slot_id:
			"main_1": return "(X)"
			"main_2": return "(Y)"
			"dorsal_1": return "[RB]"
			"dorsal_2": return "[RT]"
			"stow": return "[D-UP]"
			"fit": return "[HOLD D-UP]"
			"interact": return "[D-DN]"
	if mode == "kb_only":
		match slot_id:
			"main_1": return "[J]"
			"main_2": return "[K]"
			"dorsal_1": return "[U]"
			"dorsal_2": return "[I]"
			"stow": return "[F/Q]"
			"fit": return "[HOLD F/E]"
			"interact": return "[F]"
	match slot_id:
		"main_1": return "[LMB]"
		"main_2": return "[RMB]"
		"dorsal_1": return "[Q]"
		"dorsal_2": return "[E]"
		"stow": return "[F]"
		"fit": return "[HOLD F]"
		"interact": return "[F]"
	return ""
