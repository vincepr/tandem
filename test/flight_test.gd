extends GdUnitTestSuite
## The rules of a flight: stations, guns, shield, automatic, repairs, and the way from the first pod to the gate.

const DT := 1.0 / 60.0


func _flight(sector := "yard", players := [1, 2], ship := "wren") -> Flight:
	var data: Dictionary = Ships.OURS[ship]
	var f := Flight.new({"id": ship, "hull": data.hull, "hull_max": data.hull, "fit": data.fit.duplicate(), "plates": 1}, sector, players, 3)
	f.foes.clear()
	f.rocks.clear()
	f.clouds.clear()
	f._flow_in = 9999.0
	for pod: Dictionary in f.pods:
		pod.guard = ""
	return f


func _wait(f: Flight, seconds: float) -> void:
	for i in roundi(seconds / DT):
		f.tick(DT)


func _at(f: Flight, n: int, station: String) -> void:
	f.crew[n].seat = ""
	f.crew[n].pos = ShipLayout.centre(f.lay.stations[station])


func _sit(f: Flight, n: int, station: String) -> void:
	_at(f, n, station)
	f.crew[n].seat_wait = 0.0
	f.press(n, "back")
	assert_str(f.crew[n].seat).is_equal(station)
	f.tick(DT)


func test_the_helm_steers_only_while_somebody_sits_there() -> void:
	var f := _flight()
	f.hands[1].stick = Vector2.RIGHT
	_at(f, 1, "w0")
	_wait(f, 0.5)
	assert_vector(f.pos).is_equal(Vector2.ZERO)
	_sit(f, 1, "helm")
	_wait(f, 1.0)
	assert_float(f.pos.x).is_greater(100.0)
	var there := f.crew[1].pos as Vector2
	f.press(1, "back")
	f.hands[1].stick = Vector2.LEFT
	_wait(f, 0.4)
	assert_float(f.crew[1].pos.x).is_less(there.x - 1.0)
	_wait(f, 3.0)
	assert_float(f.vel.length()).is_less(5.0)


func test_a_station_has_room_for_one() -> void:
	var f := _flight()
	_sit(f, 1, "shield")
	_at(f, 2, "shield")
	f.press(2, "back")
	assert_str(f.crew[2].seat).is_equal("")


func test_the_shield_stops_shots_on_its_side_only() -> void:
	for turned: Array in [[0.0, 30], [PI, 29]]:
		var f := _flight()
		f.shield.angle = turned[0]
		f.shoot({"kind": "gunner"}, f.pos + Vector2(400, 0), PI, 300.0)
		_wait(f, 2.0)
		assert_int(f.ship.hull).is_equal(turned[1])
		assert_array(f.shots).is_empty()


func test_alone_the_shield_turns_by_itself() -> void:
	for players: Array in [[1], [1, 2]]:
		var f := _flight("yard", players)
		f.shield.angle = 0.0
		for i in 60:
			if i % 10 == 0:
				f.shots.clear()
				f.shoot({"kind": "gunner"}, f.pos + Vector2(0, 400), -PI / 2, 300.0)
			f.tick(DT)
		assert_bool(f.shield.angle > 0.4).is_equal(players.size() == 1)


func test_a_boost_closes_the_ring_costs_nothing_and_has_to_come_back() -> void:
	var f := _flight()
	_sit(f, 2, "shield")
	f.hands[2].stick = Vector2.UP
	_wait(f, 1.0)
	assert_float(angle_difference(f.shield.angle, -PI / 2)).is_equal_approx(0.0, 0.01)
	assert_bool(f.covered(PI / 2)).is_false()
	f.press(2, "main")
	assert_bool(f.covered(PI / 2)).is_true()
	f.wear(5.0)
	assert_float(f.shield.power).is_equal(1.0)
	_wait(f, Flight.BOOST.time + 0.1)
	assert_bool(f.covered(PI / 2)).is_false()
	f.press(2, "main")
	assert_bool(f.covered(PI / 2)).override_failure_message("too early").is_false()
	_wait(f, Flight.BOOST.wait - Flight.BOOST.time)
	f.press(2, "main")
	assert_bool(f.covered(PI / 2)).is_true()
	f.shield.boost = 0.0
	f.shield.wait = 0.0
	f.shield.power = 0.0
	f.press(2, "main")
	assert_bool(f.covered(PI / 2)).override_failure_message("a boost out of nothing").is_false()


func test_small_foes_break_on_the_shield_and_on_the_hull() -> void:
	for shielded: bool in [true, false]:
		for kind: String in ["mite", "gunner", "lancer"]:
			var f := _flight()
			f.shield.angle = 0.0 if shielded else PI
			var foe := f.spawn(kind, Vector2(f.ring + 60.0, 0))
			foe.vel = Vector2(-400, 0)
			foe.ion = 5.0
			_wait(f, 1.5)
			assert_bool(f.foes.has(foe)).override_failure_message("%s, shield %s" % [kind, shielded]).is_false()
			assert_bool(f.ship.hull < 30).override_failure_message("%s, shield %s" % [kind, shielded]).is_equal(not shielded)
			assert_bool(f.shield.power < 1.0).is_equal(shielded)


func test_a_dash_goes_through_small_foes_unharmed() -> void:
	var f := _flight()
	f.shield.angle = PI
	var foe := f.spawn("nest", Vector2(260, 0))
	_sit(f, 1, "helm")
	f.hands[1].stick = Vector2.RIGHT
	f.press(1, "main")
	_wait(f, 0.3)
	assert_float(foe.hp).is_less(1.0)
	assert_int(f.ship.hull).is_equal(30)


func test_every_gun_has_a_special_that_hurts_and_each_gun_waits_for_itself() -> void:
	for id: String in Items.WEAPONS:
		var special: Dictionary = Items.WEAPONS[id].special
		assert_float(special.wait).is_between(30.0, 120.0)
		var f := _flight()
		f.guns.w0.id = id
		_sit(f, 1, "w0")
		var foe := f.spawn("nest", f.gun_at("w0") + Vector2(0, -260))
		foe.ion = 999.0
		foe.hp = 999.0
		f.press(1, "special")
		_wait(f, 4.5)
		assert_float(foe.hp).override_failure_message(id + " does nothing").is_less(997.0)
		assert_float(f.guns.w0.rest).is_greater(special.wait - 5.0)
		assert_float(f.guns.w1.rest).is_equal(0.0)
		_wait(f, 3.0)
		var left: float = foe.hp
		f.press(1, "special")
		_wait(f, 2.0)
		assert_float(foe.hp).override_failure_message(id + " again, too early").is_equal(left)
		assert_float(f.prompts(1).special_p).is_less(1.0)


func test_a_rapid_special_goes_on_without_its_gunner() -> void:
	var f := _flight()
	var foe := f.spawn("nest", f.gun_at("w0") + Vector2(0, -260))
	foe.ion = 999.0
	foe.hp = 999.0
	_sit(f, 1, "w0")
	f.press(1, "special")
	f.crew[1].seat_wait = 0.0
	f.press(1, "back")
	_wait(f, 3.9)
	assert_float(foe.hp).is_less(999.0 - 40.0)
	_wait(f, 1.0)
	assert_float(f.guns.w0.boost).is_less_equal(0.0)


func test_guns_fire_when_held_and_stay_in_their_arc() -> void:
	var f := _flight("yard", [1, 2], "anvil")
	f.guns.w0.id = "pulse"
	_sit(f, 1, "w0")
	f.hands[1].stick = Vector2.DOWN
	f.hands[1].main = true
	_wait(f, 1.5)
	assert_int(f.shots.filter(func(s: Dictionary) -> bool: return s.ours).size()).is_greater(2)
	assert_float(absf(angle_difference(f.guns.w0.face, f.guns.w0.angle))).is_less_equal(f.guns.w0.arc + 0.001)


func test_one_button_takes_and_leaves_but_not_twice_within_a_second() -> void:
	var f := _flight()
	_at(f, 1, "w0")
	f.press(1, "main")
	assert_str(f.crew[1].seat).override_failure_message("the work button must not take a station").is_equal("")
	f.press(1, "back")
	assert_str(f.crew[1].seat).is_equal("w0")
	for seat: String in ["w0", ""]:
		_wait(f, Flight.SEAT_WAIT - 0.1)
		assert_float(f.prompts(1).back_p).is_between(0.8, 0.99)
		f.press(1, "back")
		assert_str(f.crew[1].seat).override_failure_message("too early").is_equal(seat)
		_wait(f, 0.2)
		f.press(1, "back")
		assert_str(f.crew[1].seat).is_equal("" if seat else "w0")


func test_a_station_that_was_left_goes_on_slowly_for_as_long_as_somebody_sat_there() -> void:
	for sat: Array in [[3.0, 3.0], [25.0, Flight.AUTO_MAX]]:
		var f := _flight()
		_sit(f, 1, "w0")
		_wait(f, sat[0])
		f.press(1, "back")
		assert_float(f.stations.w0.auto).is_equal_approx(sat[1], 0.1)
		_wait(f, sat[1] + 0.2)
		assert_float(f.stations.w0.auto).is_less_equal(0.0)
	var shots := []
	for alone: bool in [false, true]:
		var f := _flight()
		_sit(f, 1, "w0")
		var foe := f.spawn("nest", f.gun_at("w0") + Vector2(0, -260))
		foe.ion = 999.0
		foe.hp = 9999.0
		if alone:
			_wait(f, 10.0)
			f.press(1, "back")
		f.hands[1].main = not alone
		_wait(f, 6.0)
		shots.append(9999.0 - foe.hp)
	assert_float(shots[1] / shots[0]).is_between(0.2, 0.45)


func test_battery_and_workshop_do_not_go_on_by_themselves() -> void:
	var f := _flight()
	f.shield.power = 0.5
	_sit(f, 1, "battery")
	_wait(f, 2.0)
	f.press(1, "back")
	assert_float(f.stations.battery.auto).is_equal(0.0)


func test_every_weapon_brings_a_foe_down() -> void:
	for id: String in Items.WEAPONS:
		var f := _flight()
		f.guns.w0.id = id
		_sit(f, 1, "w0")
		var foe := f.spawn("gunner", f.gun_at("w0") + Vector2(0, -260))
		foe.ion = 99.0
		f.hands[1].main = true
		_wait(f, 9.0)
		assert_bool(f.foes.has(foe)).override_failure_message(id + " does not hurt").is_false()


func test_the_automatic_shield_turns_to_the_danger() -> void:
	var f := _flight()
	f.stations.shield.auto = 10.0
	f.shield.angle = PI
	f.shoot({"kind": "gunner"}, f.pos + Vector2(600, 0), PI, 200.0)
	_wait(f, 3.0)
	assert_int(f.ship.hull).is_equal(30)


func test_a_broken_station_throws_you_off_until_it_is_mended() -> void:
	var f := _flight()
	_sit(f, 1, "helm")
	f._break("helm")
	assert_str(f.crew[1].seat).is_equal("")
	f.crew[1].seat_wait = 0.0
	f.press(1, "back")
	assert_str(f.crew[1].seat).is_equal("")
	f.hands[1].main = true
	_wait(f, Flight.REPAIR + 0.1)
	assert_float(f.stations.helm.broken).is_equal(0.0)
	assert_str(f.crew[1].seat).is_equal("")


func test_a_mended_gun_is_safe_for_a_moment_and_fires_alone() -> void:
	var f := _flight()
	_at(f, 1, "w0")
	f._break("w0")
	f.hands[1].main = true
	_wait(f, Flight.REPAIR + 0.1)
	f.hands[1].main = false
	assert_float(f.stations.w0.fresh).is_greater(4.5)
	f.spawn("nest", f.gun_at("w0") + Vector2.from_angle(f.guns.w0.face) * 250.0).merge({"asleep": false}, true)
	var fired := [0, 0]
	f.ship.hull = 1000
	for i in 600:
		var early := f.time < Flight.REPAIR + 0.1 + Flight.FRESH
		f._grace = 0.0
		f._calm = 0.0 if early else 99.0
		if early:
			f.hurt(2, f.gun_at("w0"), "test")
			assert_float(f.stations.w0.broken).is_equal(0.0)
		f.foes = f.foes.filter(func(o: Dictionary) -> bool: return o.kind == "nest")
		f.foes[0].hp = 50.0
		var before: float = f.guns.w0.wait
		f.tick(DT)
		if f.guns.w0.wait > before:
			fired[0 if early else 1] += 1
	assert_int(fired[0]).is_greater(8)
	assert_int(fired[1]).is_less(2)


func test_enough_damage_breaks_something_but_never_everything() -> void:
	var f := _flight()
	f.ship.hull = 1000
	for i in 200:
		f._grace = 0.0
		f._calm = 0.0
		f.hurt(2, f.pos + Vector2(100, 0), "test")
	var broken := f.stations.values().filter(func(s: Dictionary) -> bool: return s.broken > 0.0)
	assert_int(broken.size()).is_between(1, 2)


func test_a_plate_becomes_hull_in_the_workshop() -> void:
	var f := _flight()
	f.ship.hull = 10
	_at(f, 2, "patch")
	f.hands[2].main = true
	_wait(f, Flight.PATCH * 2.5)
	assert_int(f.ship.hull).is_equal(10 + Flight.PATCH_HULL)
	assert_int(f.ship.plates).is_equal(0)


func test_nothing_hits_during_a_dash() -> void:
	var f := _flight()
	_sit(f, 1, "helm")
	f.press(1, "main")
	f.hurt(3, f.pos, "test")
	assert_int(f.ship.hull).is_equal(30)
	_wait(f, 0.5)
	f.hurt(3, f.pos, "test")
	assert_int(f.ship.hull).is_equal(27)


func _go_out(f: Flight, n: int) -> void:
	_at(f, n, "lock")
	f.crew[n].seat_wait = 0.0
	f.press(n, "back")
	assert_str(f.crew[n].out).is_equal("free")


func _fetch(f: Flight, n: int, pod: Dictionary) -> void:
	f.pos = pod.pos - f._hatch - f.hatch_way * 150.0
	f.vel = Vector2.ZERO
	_go_out(f, n)
	f.hands[n].stick = f.hatch_way
	for i in 300:
		if f.crew[n].load.is_empty():
			f.tick(DT)
	f.hands[n].stick = -f.hatch_way
	for i in 600:
		if f.crew[n].out and Eva.can_enter(f, f.crew[n]) and f.crew[n].seat_wait <= 0.0:
			f.press(n, "back")
		f.tick(DT)
	f.hands[n].stick = Vector2.ZERO
	assert_bool(pod.home).is_true()


func test_pods_then_the_big_one_then_the_gate() -> void:
	var f := _flight()
	for pod: Dictionary in f.pods:
		pod.shut = 0.0
		_fetch(f, 1, pod)
	assert_int(f.pods_home).is_equal(3)
	_wait(f, 2.5)
	assert_str(f.stage).is_equal("boss")
	assert_str(f.boss().kind).is_equal("jackal")
	f.foes[0].hp = 0.0
	f.foes = f.foes.slice(0, 1)
	_wait(f, 0.1)
	assert_str(f.stage).is_equal("gate")
	f.pos = f.gate
	f.tick(DT)
	assert_str(f.result).is_equal("won")


func test_a_pod_in_crystal_has_to_be_shot_open() -> void:
	var f := _flight()
	var pod: Dictionary = f.pods[0]
	pod.shut = 12.0
	_go_out(f, 2)
	f.crew[2].at = pod.pos
	_wait(f, 1.0)
	assert_dict(f.crew[2].load).is_empty()
	f.pos = pod.pos + Vector2(0, 350)
	_sit(f, 1, "w0")
	f.hands[1].main = true
	f.hands[1].stick = Vector2.UP
	_wait(f, 4.0)
	assert_float(pod.shut).is_less_equal(0.0)


func test_the_wardens_armour_only_covers_one_side() -> void:
	var f := _flight("gate")
	var foe := f.spawn("warden", Vector2(0, -500))
	foe.aim = PI / 2
	f.strike(foe, 10.0, foe.pos + Vector2(0, 88), {}, Vector2.UP)
	assert_float(foe.hp).is_equal(foe.hp_max)
	f.strike(foe, 10.0, foe.pos + Vector2(0, -88), {}, Vector2.DOWN)
	assert_float(foe.hp).is_equal(foe.hp_max - 10.0)


func test_somebody_can_leave_and_come_back() -> void:
	var f := _flight()
	_sit(f, 2, "w0")
	f.drop(2)
	assert_bool(f.solo).is_true()
	assert_int(f.at_station("w0")).is_equal(0)
	_wait(f, 0.2)
	f.join(2)
	assert_bool(f.solo).is_false()


## Every foe has to do its thing for a while without an error, and to be dangerous if nobody does anything.
func test_every_foe_hurts_a_ship_that_does_nothing() -> void:
	for kind: String in Foes.ALL:
		var f := _flight("gate")
		f.stations.shield.broken = 9999.0
		f.ship.hull = 1000
		f.spawn(kind, f.pos + Vector2(420, 0))
		_wait(f, 45.0)
		assert_int(f.ship.hull).override_failure_message(kind + " is harmless").is_less(1000)


func test_letting_go_at_the_right_moment_mends_faster() -> void:
	for hit: bool in [true, false]:
		var f := _flight()
		f._break("w0")
		_at(f, 1, "w0")
		f.hands[1].main = true
		f.tick(DT)
		var goal: float = f.crew[1].sweet + (Flight.SWEET * 0.5 if hit else -0.15)
		while f.crew[1].needle < goal:
			f.tick(DT)
		var left: float = f.stations.w0.broken
		f.hands[1].main = false
		f.tick(DT)
		assert_float(f.stations.w0.broken).is_equal_approx(left - (Flight.SWEET_GAIN if hit else 0.0), 0.001)


func test_battery_lock_and_workshop_never_break() -> void:
	var f := _flight()
	assert_array(f._breakable()).contains_exactly_in_any_order(["helm", "shield", "w0", "w1"])


func test_every_hit_makes_the_shield_smaller_until_it_is_gone() -> void:
	var f := _flight()
	f.shield.angle = 0.0
	var wide := f.shield_wide()
	f.shoot({"kind": "gunner"}, f.pos + Vector2(400, 0), PI, 300.0)
	_wait(f, 2.0)
	assert_float(f.shield_wide()).is_less(wide)
	assert_int(f.ship.hull).is_equal(30)
	for i in int(Flight.SHIELD_HOLDS):
		f.wear(1.0)
	assert_float(f.shield_wide()).is_equal(0.0)
	assert_bool(f.covered(0.0)).is_false()
	_wait(f, 20.0)
	assert_float(f.shield.power).override_failure_message("it must not come back by itself").is_equal(0.0)


func _charge(f: Flight, n: int) -> void:
	for i in 1200:
		if f.crew[n].seat == "battery":
			f.hands[n].main = f.cell.needle < f.cell.band
			f.tick(DT)


func test_the_battery_brings_the_shield_back_a_few_seconds_later() -> void:
	var f := _flight()
	_at(f, 1, "battery")
	f.press(1, "back")
	assert_str(f.crew[1].seat).override_failure_message("a full shield needs no charging").is_equal("")
	f.shield.power = 0.0
	_sit(f, 1, "battery")
	_charge(f, 1)
	assert_str(f.crew[1].seat).override_failure_message("free to go at once").is_equal("")
	_wait(f, Flight.CELL.wait - 0.3)
	assert_float(f.shield.power).is_equal(0.0)
	_wait(f, 0.5)
	assert_float(f.shield.power).is_equal(1.0)


func test_holding_the_button_all_the_time_does_not_charge() -> void:
	for held: bool in [true, false]:
		var f := _flight()
		f.shield.power = 0.0
		_sit(f, 1, "battery")
		f.hands[1].main = held
		_wait(f, 30.0)
		assert_float(f.cell.coming).is_equal(0.0)


func test_what_is_made_for_ramming_is_only_stopped_by_a_boost() -> void:
	for what: String in ["rock", "jackal", "rammer", "boosted jackal", "boosted rammer"]:
		var f := _flight()
		var boosted := what.begins_with("boosted")
		f.shield.boost = 9.0 if boosted else 0.0
		f.shield.angle = 0.0
		if what == "rock":
			f.rocks.append({"pos": Vector2(330, 0), "vel": Vector2.ZERO, "r": 60.0, "hp": 99.0, "turn": 0.0, "seed": 1})
			f.vel = Vector2(400, 0)
		else:
			f.spawn(what.trim_prefix("boosted "), Vector2(380, 0)).merge({"do": "charge", "t": 2.0, "vel": Vector2(-640, 0)}, true)
		_wait(f, 1.2)
		assert_bool(f.ship.hull < 30).override_failure_message(what).is_equal(not boosted)
		assert_float(f.shield.power).override_failure_message(what).is_equal(1.0)


func test_a_rammer_warns_hits_once_and_is_gone_and_a_dash_saves_the_hull() -> void:
	for dashes: bool in [false, true]:
		var f := _flight()
		var foe := f.spawn("rammer", Vector2(400, 0))
		foe.t = 0.0
		_wait(f, 1.0)
		assert_str(foe.do).is_equal("ready")
		assert_int(f.ship.hull).is_equal(30)
		for i in 240:
			f.dash.left = 0.3 if dashes else 0.0
			f.dash.way = Vector2.ZERO
			f.tick(DT)
		assert_bool(f.foes.has(foe)).is_false()
		assert_array(f.shots).is_empty()
		assert_int(f.ship.hull).is_equal(30 if dashes else 26)


func test_each_ship_has_something_of_its_own() -> void:
	var far := {}
	for id: String in Ships.OURS:
		var f := _flight("yard", [1, 2], id)
		_sit(f, 1, "helm")
		f.hands[1].stick = Vector2.RIGHT
		f.ship.hull = 10
		f.shield.angle = 0.0
		assert_bool(f.covered(PI)).override_failure_message(id).is_equal(id == "lantern")
		f.wear(10.0)
		assert_float(f.shield.power).override_failure_message(id).is_equal_approx(0.75 if id == "lantern" else 0.5, 0.001)
		_wait(f, 2.0)
		far[id] = f.pos.x
		_wait(f, 18.5)
		assert_int(f.ship.hull).override_failure_message(id).is_equal(12 if id == "anvil" else 10)
	assert_float(far.wren).is_greater(far.lantern * 1.2)
	assert_float(far.lantern).is_greater(far.anvil * 1.2)


func test_a_gentle_push_against_a_rock_does_not_hurt() -> void:
	var f := _flight()
	f.shield.angle = PI
	f.rocks.append({"pos": Vector2(230, 0), "vel": Vector2.ZERO, "r": 60.0, "hp": 99.0, "turn": 0.0, "seed": 1})
	f.vel = Vector2(90, 0)
	_wait(f, 1.0)
	assert_int(f.ship.hull).override_failure_message("a gentle push").is_equal(30)


func test_outside_one_is_slower_than_inside_and_stays_on_the_line() -> void:
	for id: String in Ships.OURS:
		var f := _flight("yard", [1, 2], id)
		_go_out(f, 1)
		f.hands[1].stick = f.hatch_way
		_wait(f, 3.0)
		assert_float((f.crew[1].drift - f.vel).length()).is_between(50.0, Flight.WALK * Flight.TILE * 0.85)
		f.vel = -f.hatch_way * 900.0
		for i in 240:
			f.tick(DT)
			assert_float(f.crew[1].at.distance_to(f.hatch())).is_less(Eva.LINE + 20.0)


func test_a_small_shot_stuns_and_a_big_one_sends_home() -> void:
	var f := _flight()
	_go_out(f, 1)
	f.crew[1].at = f.hatch() + f.hatch_way * 200.0
	f.shoot({"kind": "gunner"}, f.crew[1].at + Vector2(0, -60), PI / 2, 200.0)
	_wait(f, 0.5)
	assert_float(f.crew[1].stun).is_greater(0.0)
	assert_str(f.crew[1].out).is_equal("free")
	_wait(f, 3.0)
	assert_float(f.crew[1].stun).is_equal(0.0)
	f.shoot({"kind": "lancer"}, f.crew[1].at + Vector2(0, -60), PI / 2, 200.0, 9.0, 2)
	_wait(f, 0.4)
	assert_str(f.crew[1].out).is_equal("reel")
	_wait(f, 2.5)
	assert_str(f.crew[1].out).is_equal("")
	assert_float(f.crew[1].down).is_greater(0.0)
	_at(f, 1, "w0")
	f.crew[1].seat_wait = 0.0
	f.press(1, "back")
	assert_str(f.crew[1].seat).override_failure_message("out cold").is_equal("")
	_wait(f, Eva.DOWN)
	f.press(1, "back")
	assert_str(f.crew[1].seat).is_equal("w0")


func test_without_air_the_pod_is_lost_again_but_not_gone() -> void:
	var f := _flight()
	var pod: Dictionary = f.pods[0]
	pod.shut = 0.0
	f.pos = pod.pos - f._hatch - f.hatch_way * 150.0
	_go_out(f, 1)
	f.crew[1].at = pod.pos
	_wait(f, 0.1)
	assert_int(pod.by).is_equal(1)
	f.crew[1].air = 0.05
	_wait(f, 0.2)
	assert_int(pod.by).is_equal(0)
	assert_bool(pod.home).is_false()
	_wait(f, 3.0 + Eva.DOWN)
	_fetch(f, 1, pod)


func test_somebody_who_leaves_the_game_outside_lets_go_of_the_pod() -> void:
	var f := _flight()
	var pod: Dictionary = f.pods[0]
	pod.shut = 0.0
	f.pos = pod.pos - f._hatch - f.hatch_way * 150.0
	_go_out(f, 2)
	f.crew[2].at = pod.pos
	_wait(f, 0.1)
	f.drop(2)
	assert_int(pod.by).is_equal(0)
	_wait(f, 0.5)


func test_both_may_be_outside_and_the_ship_waits() -> void:
	var f := _flight()
	_sit(f, 1, "helm")
	_wait(f, 5.0)
	f.press(1, "back")
	_go_out(f, 1)
	_go_out(f, 2)
	f.vel = Vector2.ZERO
	var there := f.pos
	_wait(f, 4.0)
	assert_float(f.pos.distance_to(there)).is_less(5.0)


## Somebody outside, next to the first pod, which has that guard.
func _at_guard(guard: String, kind := "", rings := 0) -> Flight:
	var f := _flight()
	var pod: Dictionary = f.pods[0]
	f.pods = [pod]
	pod.merge({"shut": 0.0, "guard": guard}, true)
	var far := 230.0
	if guard == "seal":
		pod["seal"] = Seal.make(f.rng, kind)
	else:
		pod["maze"] = Maze.make(f.rng, rings)
		far = Maze.size(pod.maze) + 50.0
	f.pos = pod.pos - f._hatch - f.hatch_way * far
	_go_out(f, 1)
	return f


func _lean(f: Flight, way: int) -> void:
	f.hands[1].stick = Seal.WAYS[way] if way >= 0 else Vector2.ZERO
	_wait(f, 0.1)
	f.hands[1].stick = Vector2.ZERO
	_wait(f, 0.05)


func test_every_lock_can_be_opened_and_then_the_pod_comes_along() -> void:
	for kind: String in ["rings", "echo"]:
		for turn in 12:
			var f := _at_guard("seal", kind)
			var pod: Dictionary = f.pods[0]
			pod.seal = Seal.make(f.rng, kind)
			f.crew[1].at = pod.pos - f.hatch_way * 100.0
			_wait(f, 0.1)
			assert_bool(f.crew[1].seal == pod).is_true()
			assert_dict(f.crew[1].load).is_empty()
			for i in 60:
				if pod.guard == "seal":
					_lean(f, Seal.advice(pod.seal))
			assert_str(pod.guard).override_failure_message("%s %s" % [kind, pod.seal]).is_equal("")
			assert_bool(f.crew[1].load == pod).is_true()
			assert_float(f.crew[1].air).is_greater(Eva.LOW)


func test_a_wrong_sign_starts_the_echo_again() -> void:
	var f := _at_guard("seal", "echo")
	var seal: Dictionary = f.pods[0].seal
	f.crew[1].at = f.pods[0].pos - f.hatch_way * 100.0
	_lean(f, seal.code[0])
	assert_int(seal.done).override_failure_message("it does not listen while it shows").is_equal(0)
	_wait(f, 0.6 + Seal.SIGNS * Seal.SHOW)
	_lean(f, seal.code[0])
	assert_int(seal.done).is_equal(1)
	_lean(f, (seal.code[1] + 1) % 4)
	assert_int(seal.done).is_equal(0)
	assert_bool(Seal.listens(seal)).is_false()


func test_one_can_let_go_of_a_lock_and_a_stun_tears_one_off() -> void:
	for stunned: bool in [false, true]:
		var f := _at_guard("seal", "rings")
		var pod: Dictionary = f.pods[0]
		f.crew[1].at = pod.pos - f.hatch_way * 100.0
		_wait(f, 0.1)
		f.crew[1].seat_wait = 0.0
		if stunned:
			Eva.hit(f, 1, f.crew[1], 1)
			f.tick(DT)
		else:
			f.press(1, "back")
		assert_dict(f.crew[1].seal).is_empty()
		assert_int(pod.by).is_equal(0)
		assert_str(f.crew[1].out).is_equal("free")
		assert_str(pod.guard).is_equal("seal")


func test_walls_keep_out_a_person_who_flies_straight_ahead_but_not_one_who_looks_for_the_gaps() -> void:
	for rings in [2, 3]:
		for clever: bool in [false, true]:
			var f := _at_guard("maze", "", rings)
			var pod: Dictionary = f.pods[0]
			for ring: Dictionary in pod.maze.rings:
				ring.a = f.hatch_way.angle()          # The gap is on the far side.
				if not clever:
					ring.w = 0.0
			f.crew[1].air = 60.0
			for i in 60 * (25 if clever else 5):
				if f.crew[1].load.is_empty():
					f.hands[1].stick = Maze.way(pod, f.crew[1].at) if clever else (pod.pos - f.crew[1].at as Vector2).normalized()
					f.tick(DT)
			assert_bool(f.crew[1].load == pod).override_failure_message("%d rings, clever %s" % [rings, clever]).is_equal(clever)
			assert_str(pod.guard).is_equal("" if clever else "maze")


func test_the_ship_and_shots_stay_outside_the_walls() -> void:
	var f := _at_guard("maze", "", 3)
	var pod: Dictionary = f.pods[0]
	var wide := Maze.size(pod.maze)
	f.crew[1].merge(Eva.blank(), true)
	for i in 240:
		f.vel = (pod.pos - f.pos).normalized() * 300.0
		f.tick(DT)
		assert_float(f.hull_gap(pod.pos)[0]).is_greater(wide - 30.0)
	assert_int(f.ship.hull).is_equal(30)
	for ring: Dictionary in pod.maze.rings:
		ring.a = 0.0
		ring.w = 0.0
	f.pos = pod.pos + Vector2(0, 900)
	f.vel = Vector2.ZERO
	f.shots.clear()
	f.shoot({"kind": "gunner"}, pod.pos + Vector2(-300, 0), 0.0, 300.0)
	_wait(f, 1.0)
	assert_array(f.shots).is_empty()


func test_every_place_with_pods_has_a_lock_and_walls() -> void:
	for sector: String in ["yard", "embers", "picket"]:
		for turn in 5:
			var data: Dictionary = Ships.OURS.wren
			var f := Flight.new({"id": "wren", "hull": 30, "hull_max": 30, "fit": data.fit.duplicate(), "plates": 1}, sector, [1, 2], turn)
			var guards := f.pods.map(func(p: Dictionary) -> String: return p.guard)
			assert_array(guards).contains(["", "seal", "maze"])
