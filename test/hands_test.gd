extends GdUnitTestSuite
## Two people at one PC: keys reach the right window, whichever is in front.


func _pair() -> Array:
	var out := []
	for which: String in ["left", "right"]:
		var h: Node = auto_free(load("res://src/ui/hands.gd").new())
		add_child(h)
		h.set_process_input(false)
		h.use(which)
		h.set_meta("got", [])
		h.pressed.connect(func(means: Array) -> void: h.get_meta("got").append("+" + str(means[0])))
		h.released.connect(func(means: Array) -> void: h.get_meta("got").append("-" + str(means[0])))
		out.append(h)
	return out


func _key(code: int, on: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = on
	return e


func _button(code: int, on: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = on
	return e


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


func test_the_numpad_steers_the_right_one_even_if_the_left_is_in_front() -> void:
	var h := _pair()
	h[0]._input(_key(KEY_KP_8, true))
	h[0]._input(_key(KEY_W, true))
	await _settle()
	assert_vector(h[1].stick()).is_equal(Vector2(0, -1))
	assert_array(h[1].get_meta("got")).contains_exactly(["+up"])
	assert_array(h[0].get_meta("got")).contains_exactly(["+up"])
	h[0]._input(_key(KEY_KP_8, false))
	await _settle()
	assert_vector(h[1].stick()).is_equal(Vector2.ZERO)
	assert_vector(h[0].stick()).is_equal(Vector2(0, -1))


func test_wasd_steers_the_left_one_even_if_the_right_is_in_front() -> void:
	var h := _pair()
	h[1]._input(_key(KEY_SPACE, true))
	await _settle()
	assert_array(h[0].get_meta("got")).contains_exactly(["+main"])
	assert_array(h[1].get_meta("got")).is_empty()


func test_the_gamepad_belongs_to_the_right_and_counts_once() -> void:
	var h := _pair()
	# Both windows see the gamepad.
	for one: Node in [h[1], h[0]]:
		one._input(_button(JOY_BUTTON_A, true))
		one._input(_button(JOY_BUTTON_A, false))
	await _settle()
	assert_array(h[0].get_meta("got")).is_empty()
	assert_array(h[1].get_meta("got")).contains_exactly(["+main", "-main"])


func test_losing_the_front_lets_go_of_all_keys() -> void:
	var h := _pair()
	h[0]._input(_key(KEY_W, true))
	h[0]._input(_key(KEY_KP_4, true))
	await _settle()
	h[0].notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _settle()
	assert_vector(h[0].stick()).is_equal(Vector2.ZERO)
	assert_vector(h[1].stick()).is_equal(Vector2.ZERO)
