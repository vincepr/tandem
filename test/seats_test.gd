extends GdUnitTestSuite
## Who holds what: devices take seats, leave them, get lost and come back. Uses its own `Game`, not the autoload.

var game: Node


func before_test() -> void:
	game = auto_free(load("res://src/net/game.gd").new())
	add_child(game)


func after_test() -> void:
	for device: String in ["left", "right", "pad0", "phone7"]:
		Hands.drop(device)


func _tap(device: String, what: String) -> void:
	Hands.hold(device, "test", what, true)
	Hands.hold(device, "test", what, false)


func test_pressing_main_takes_a_seat() -> void:
	_tap("pad0", "up")
	assert_array(game.aboard()).is_empty()
	_tap("pad0", "main")
	_tap("left", "main")
	assert_dict(game.seats).is_equal({1: "pad0", 2: "left"})
	assert_array(game.run.crew).contains_exactly([1, 2])
	assert_int(game.sit("right")).is_equal(0)


func test_one_alone_votes_alone() -> void:
	_tap("left", "main")
	assert_bool(game.run.solo()).is_true()
	game.send({"c": "mode", "id": "run"})
	game.send({"c": "vote", "i": 0})
	assert_int(game.run.vote.done).is_equal(0)


func test_a_lost_device_stops_the_ship_and_any_other_can_take_over() -> void:
	_tap("left", "main")
	game.sit("phone7")
	game.run._launch("wren")
	game.run._fly("yard")
	Hands.drop("phone7")
	assert_array(game.lost).contains_exactly([2])
	var before: float = game.run.flight.time
	game._physics_process(0.1)
	assert_float(game.run.flight.time).is_equal(before)
	_tap("pad0", "main")
	assert_str(game.seats[2]).is_equal("pad0")
	assert_array(game.lost).is_empty()
	game._physics_process(0.1)
	assert_float(game.run.flight.time).is_greater(before)


func test_going_on_alone_and_joining_later() -> void:
	_tap("left", "main")
	_tap("right", "main")
	game.run._launch("wren")
	game.run._fly("yard")
	Hands.drop("right")
	game.go_on_alone()
	assert_array(game.run.flight.crew.keys()).contains_exactly([1])
	_tap("right", "main")
	assert_array(game.run.flight.crew.keys()).contains_exactly([1, 2])


func test_sticks_and_buttons_reach_the_crew() -> void:
	_tap("left", "main")
	game.sit("phone7")
	game.run._launch("wren")
	game.run._fly("yard")
	Hands.lean("phone7", Vector2(0, 1))
	Hands.hold("phone7", "main", "main", true)
	Hands.hold("phone7", "back", "back", true)
	Hands.hold("left", "a", "up", true)
	Hands.hold("left", "b", "right", true)
	game._physics_process(0.016)
	assert_vector(game.run.flight.hands[2].stick).is_equal(Vector2(0, 1))
	assert_bool(game.run.flight.hands[2].main).is_true()
	assert_str(game.run.flight.crew[2].seat).is_equal("control")
	assert_vector(game.run.flight.hands[1].stick).is_equal_approx(Vector2(0.7071, -0.7071), Vector2(0.001, 0.001))


func test_two_keys_with_one_meaning_do_not_cut_each_other_off() -> void:
	Hands.hold("right", "key1", "up", true)
	Hands.hold("right", "key2", "up", true)
	Hands.hold("right", "key1", "up", false)
	assert_vector(Hands.stick("right")).is_equal(Vector2.UP)


func test_a_phone_gets_its_own_hint_and_no_other() -> void:
	game.sit("phone7")
	_tap("left", "main")
	game.run._launch("wren")
	game.run._open_event("pod")
	var words: Dictionary = game._words(1)
	assert_str(words.note).is_equal(game.run.vote.notes[0])
	assert_int(words.options.size()).is_equal(game.run.vote.options.size())
