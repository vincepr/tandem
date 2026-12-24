extends GdUnitTestSuite
## The rules of a fight, driven through the same commands the phones send.

const DT := 1.0 / 30.0


func _battle(fit := {"w0": "pulse", "w1": "lance", "a0": "medbay"}, solo := false, foe := "jackal") -> Battle:
	var b := Battle.new({"id": "wren", "hull": 20, "hull_max": 20, "fit": fit}, foe, {}, solo, 5)
	for gun: Dictionary in b.foe.guns:
		gun.t = -999.0              # Nobody shoots while something else is being tested.
	return b


func _put(b: Battle, n: int, station: String) -> void:
	b.walk(n, ShipLayout.centre(b.lay.stations[station]))
	b._offer()


func _pass(b: Battle, seconds: float) -> void:
	for i in ceili(seconds / DT):
		b.tick(DT)


func _hold(b: Battle, n: int, id: String, seconds: float) -> void:
	b.command(n, {"c": "press", "id": id})
	assert_str(b.crew[n].armed).is_equal(id)
	_pass(b, seconds)
	b.command(n, {"c": "release"})


func test_pulse_is_charged_by_holding_and_fired_from_gunnery() -> void:
	var b := _battle()
	_put(b, 2, "w0")
	_hold(b, 2, "w0:0", 1.0)
	assert_bool(b.is_ready("w0")).is_false()
	_hold(b, 2, "w0:0", 1.6)
	assert_bool(b.is_ready("w0")).is_true()
	b.command(2, {"c": "fire", "slot": "w0", "room": "S"})
	assert_array(b.shots).is_empty()
	_put(b, 1, "gunnery")
	b.command(1, {"c": "fire", "slot": "w0", "room": "S"})
	assert_int(b.shots.size()).is_equal(2)
	_pass(b, 1.5)
	# The first shot takes the shield, the second one hits.
	assert_int(b.foe.hull).is_equal(b.foe.hull_max - 1)
	assert_bool(b.is_ready("w0")).is_false()


func test_a_shell_has_to_be_carried() -> void:
	var b := _battle({"w0": "breaker"})
	_put(b, 2, "w0")
	b.command(2, {"c": "press", "id": "w0:0"})
	assert_int(b.mounts.w0.step).is_equal(0)
	_put(b, 2, "shell")
	b.command(2, {"c": "press", "id": "take:shell"})
	assert_str(b.crew[2].item).is_equal("shell")
	_put(b, 2, "w0")
	b.command(2, {"c": "press", "id": "w0:0"})
	assert_str(b.crew[2].item).is_equal("")
	assert_int(b.mounts.w0.step).is_equal(1)


func test_the_lance_needs_the_key_and_both_players() -> void:
	var b := _battle()
	_put(b, 2, "w1")
	_pass(b, DT)
	var seen: Dictionary = b.view().mounts.w1
	assert_int(seen.who).is_equal(2)
	var code: Array = seen.code.duplicate()
	b.command(2, {"c": "code", "id": "w1:0", "i": code[0]})
	b.command(2, {"c": "code", "id": "w1:0", "i": (code[1] + 1) % 4})
	assert_int(b.mounts.w1.typed).is_equal(0)
	for symbol: int in code:
		b.command(2, {"c": "code", "id": "w1:0", "i": symbol})
	assert_int(b.mounts.w1.step).is_equal(1)
	_hold(b, 2, "w1:1", 3.0)
	assert_bool(b.is_ready("w1")).is_false()
	_put(b, 1, "gunnery")
	b.command(1, {"c": "press", "id": "safety"})
	_hold(b, 2, "w1:1", 2.0)
	assert_bool(b.is_ready("w1")).is_true()


func test_the_key_changes_when_somebody_else_steps_up() -> void:
	var b := _battle()
	_put(b, 1, "w1")
	_pass(b, DT)
	var first: Array = b.mounts.w1.code.duplicate()
	_put(b, 1, "helm")
	_pass(b, DT)
	assert_bool(b.view().mounts.w1.has("code")).is_false()
	_put(b, 2, "w1")
	_pass(b, DT)
	assert_array(b.mounts.w1.code).is_not_equal(first)


func test_a_missed_dial_jams_for_a_moment() -> void:
	var b := _battle({"w0": "needle"})
	_put(b, 1, "w0")
	b.command(1, {"c": "timing", "id": "w0:0", "ok": false})
	b.command(1, {"c": "timing", "id": "w0:0", "ok": true})
	assert_int(b.mounts.w0.step).is_equal(0)
	_pass(b, 1.4)
	b.command(1, {"c": "timing", "id": "w0:0", "ok": true})
	assert_int(b.mounts.w0.step).is_equal(1)


func test_dodging_lets_everything_miss_and_costs_thrust() -> void:
	var b := _battle()
	b._shoot({"from": "foe", "gun": 1, "to": "S", "t": 0.0, "dur": 1.0})
	_put(b, 1, "helm")
	b.command(1, {"c": "press", "id": "dodge"})
	assert_int(b.spool).is_equal(0)
	_pass(b, 1.2)
	assert_int(b.ship.hull).is_equal(20)


func test_shields_take_shots_but_not_harpoons() -> void:
	var b := _battle()
	b._land_on_us({"gun": 0, "to": "S"})
	assert_int(b.layers).is_equal(0)
	assert_int(b.ship.hull).is_equal(20)
	b.layers = 1
	b._land_on_us({"gun": 1, "to": "S"})
	assert_int(b.ship.hull).is_equal(18)
	assert_int(b.systems.shields.hp).is_equal(1)


func test_surge_needs_both_valves_at_the_same_time() -> void:
	var b := _battle()
	b._start_surge()
	_put(b, 1, "v0")
	_hold(b, 1, "valve:v0", 3.0)
	assert_bool(b.surge.is_empty()).is_false()
	_put(b, 2, "v1")
	b.command(1, {"c": "press", "id": "valve:v0"})
	_hold(b, 2, "valve:v1", 2.0)
	assert_bool(b.surge.is_empty()).is_true()
	assert_int(b.ship.hull).is_equal(20)


func test_alone_every_fight_can_be_worked() -> void:
	var b := _battle({"w0": "pulse", "w1": "lance"}, true)
	b._start_surge()
	_put(b, 1, "v0")
	_hold(b, 1, "valve:v0", 0.3)
	_pass(b, 3.0)
	_put(b, 1, "v1")
	_hold(b, 1, "valve:v1", 2.0)
	assert_bool(b.surge.is_empty()).is_true()
	b.mounts.w1.step = 1
	_put(b, 1, "w1")
	_hold(b, 1, "w1:1", 3.5)
	assert_bool(b.is_ready("w1")).is_true()


func test_fire_is_put_out_and_a_breach_welded() -> void:
	var b := _battle()
	b._ignite("K", 40.0)
	b.breaches["W"] = 0.0
	b.crew[1].item = "foam"
	_put(b, 1, "shell")
	_hold(b, 1, "spray", 1.5)
	assert_dict(b.fires).is_empty()
	b.crew[2].item = "patch"
	_put(b, 2, "w0")
	_hold(b, 2, "weld:W", 2.4)
	assert_dict(b.breaches).is_empty()
	assert_str(b.crew[2].item).is_equal("")


func test_who_is_down_can_be_lifted_and_both_down_is_the_end() -> void:
	var b := _battle()
	_put(b, 1, "helm")
	_put(b, 2, "helm")
	b._hurt_crew(1, 200.0)
	b._offer()
	b.walk(1, Vector2(3, 3))
	assert_vector(b.crew[1].pos).is_equal(ShipLayout.centre(b.lay.stations.helm))
	_hold(b, 2, "lift", 2.7)
	assert_bool(b.crew[1].down).is_false()
	b._hurt_crew(1, 200.0)
	b._hurt_crew(2, 200.0)
	b.tick(DT)
	assert_str(b.result).is_equal("lost")


func test_a_broken_station_only_offers_repair() -> void:
	var b := _battle()
	b.systems.gunnery.hp = 0
	_put(b, 1, "gunnery")
	assert_str(b.crew[1].prompts[0].id).is_equal("fix:gunnery")
	assert_bool(b.can_aim(1)).is_false()
	_hold(b, 1, "fix:gunnery", 2.4)
	assert_int(b.systems.gunnery.hp).is_equal(1)
	assert_bool(b.can_aim(1)).is_true()


func test_ion_strips_shields_and_stops_guns() -> void:
	var b := _battle({"w0": "needle"})
	b._land_on_foe({"gun": "needle", "to": "W"})
	assert_int(b.foe.layers).is_equal(0)
	var before: float = b.foe.guns[0].t
	_pass(b, 2.0)
	assert_float(b.foe.guns[0].t).is_equal(before)
	assert_int(b.foe.hull).is_equal(b.foe.hull_max)


func test_nothing_goes_through_walls() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var pos := ShipLayout.centre(lay.stations.helm)
		var push := Vector2.RIGHT
		var seen := {}
		for i in 40000:
			if i % 25 == 0:
				push = Vector2.from_angle(rng.randf() * TAU)
			var before := Vector2i(pos.floor())
			pos = lay.slide(pos, push * 0.12)
			var now := Vector2i(pos.floor())
			assert_bool(lay.room(now) != "").is_true()
			if now != before and absi(now.x - before.x) + absi(now.y - before.y) == 1:
				assert_bool(lay.passable(before, now)).is_true()
			seen[lay.room(now)] = true
		assert_int(seen.size()).override_failure_message("%s: a stroller only saw %s" % [id, seen.keys()]).is_equal(lay.rooms.size())
