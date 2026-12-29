extends SceneTree

var _failures: int = 0
var _last_action: StringName = &""
var _last_pressed: bool = false
var _last_direction: Vector2 = Vector2.ZERO
var _action_events: int = 0
var _movement_events: int = 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var controls_script: Script = load("res://scripts/player/mobile_parkour_controls.gd") as Script
	_expect(controls_script != null, "O script dos controles mobile precisa carregar.")
	if controls_script == null:
		quit(1)
		return

	var controls: Control = Control.new()
	controls.set_script(controls_script)
	root.add_child(controls)
	await process_frame
	controls.connect("action_button_changed", Callable(self, "_on_action_changed"))
	controls.connect("movement_vector_changed", Callable(self, "_on_movement_changed"))

	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var jump_center: Vector2 = Vector2(viewport_size.x - 82.0, viewport_size.y - 108.0)
	controls.call("_handle_touch_press", 1, jump_center)
	_expect(_last_action == &"jump" and _last_pressed, "O toque em PULO deve emitir pressionado.")
	controls.call("_handle_touch_release", 1)
	_expect(_last_action == &"jump" and not _last_pressed, "Soltar PULO deve emitir liberado.")

	var joystick_origin: Vector2 = Vector2(112.0, viewport_size.y - 112.0)
	controls.call("_handle_touch_press", 2, joystick_origin)
	controls.call("_update_joystick", joystick_origin + Vector2(58.0, 0.0))
	_expect(_last_direction.x > 0.95, "O analógico deve emitir direção horizontal positiva.")
	controls.call("_handle_touch_release", 2)
	_expect(_last_direction == Vector2.ZERO, "Soltar o analógico deve zerar a direção.")

	controls.queue_free()
	await process_frame
	if _failures == 0:
		print("MOBILE CONTROLS TESTS: PASS | action_events=", _action_events, " | movement_events=", _movement_events)
		quit(0)
	else:
		push_error("MOBILE CONTROLS TESTS: %d falha(s)." % _failures)
		quit(1)


func _on_action_changed(action: StringName, pressed: bool) -> void:
	_last_action = action
	_last_pressed = pressed
	_action_events += 1


func _on_movement_changed(direction: Vector2) -> void:
	_last_direction = direction
	_movement_events += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
