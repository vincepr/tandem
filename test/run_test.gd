extends GdUnitTestSuite
## Votes, coin, trader and slots: the journey around the fights.


func _run() -> Run:
	var r := Run.new(7)
	r.set_crew([1, 2])
	r.command(1, {"c": "mode", "id": "run"})
	return r


func _agree(r: Run, i: int) -> void:
	r.command(1, {"c": "vote", "i": i})
	r.command(2, {"c": "vote", "i": i})
	_wait(r, 2.0)


func _wait(r: Run, seconds: float) -> void:
	for i in int(seconds * 10):
		r.tick(0.1)


func test_a_vote_needs_both() -> void:
	var r := _run()
	r.command(1, {"c": "vote", "i": 1})
	_wait(r, 40.0)
	assert_str(r.vote.what).is_equal("hangar")
	r.command(2, {"c": "vote", "i": 1})
	_wait(r, 2.0)
	assert_str(r.ship.id).is_equal("anvil")
	assert_str(r.vote.what).is_equal("map")


func test_a_split_vote_goes_to_the_coin_and_the_coin_changes_hands() -> void:
	var r := _run()
	assert_int(r.coin).is_equal(1)
	r.command(1, {"c": "vote", "i": 0})
	r.command(2, {"c": "vote", "i": 2})
	_wait(r, 2.5)
	assert_int(r.vote.done).is_equal(-1)
	_wait(r, 2.5)
	assert_str(r.ship.id).is_equal("wren")
	assert_int(r.coin).is_equal(2)


func test_giving_in_keeps_the_coin() -> void:
	var r := _run()
	r.command(1, {"c": "vote", "i": 0})
	r.command(2, {"c": "vote", "i": 2})
	r.command(1, {"c": "vote", "i": 2})
	_wait(r, 2.0)
	assert_str(r.ship.id).is_equal("lantern")
	assert_int(r.coin).is_equal(1)


func test_every_end_of_every_event_leads_on() -> void:
	for id: String in Events.ALL:
		for i in Events.ALL[id].options.size():
			for rng_seed in 6:
				var r := _run()
				_agree(r, 0)
				r.rng.seed = rng_seed + 1
				r.scrap = 50
				r._open_event(id)
				if r.vote.options[i].has("shut"):
					continue
				_agree(r, i)
				assert_str(r.phase).is_equal("told")
				r.command(1, {"c": "ready"})
				assert_str(r.phase).is_equal("told")
				r.command(2, {"c": "ready"})
				assert_bool(r.phase in ["vote", "flight"]).is_true()


func test_what_you_cannot_pay_is_shut() -> void:
	var r := _run()
	_agree(r, 0)
	r.scrap = 5
	r._open_event("toll")
	_agree(r, 0)
	assert_str(r.phase).is_equal("vote")
	assert_int(r.scrap).is_equal(5)


func test_the_trader_sells_only_what_both_want() -> void:
	var r := _run()
	_agree(r, 0)
	r.scrap = 100
	r._open_shop()
	r.command(1, {"c": "mark", "i": 2})
	assert_array(r.cargo).is_empty()
	r.command(2, {"c": "mark", "i": 2})
	assert_array(r.cargo).contains_exactly([r.shop.offers[2].id])
	assert_int(r.scrap).is_equal(100 - r.shop.offers[2].price)
	r.command(1, {"c": "mark", "i": 2})
	r.command(2, {"c": "mark", "i": 2})
	assert_int(r.cargo.size()).is_equal(1)


func test_a_plate_from_the_trader_goes_to_the_workshop() -> void:
	var r := _run()
	_agree(r, 0)
	r.scrap = 10
	r._open_shop()
	r.command(1, {"c": "mark", "i": 1})
	r.command(2, {"c": "mark", "i": 1})
	assert_int(r.ship.plates).is_equal(2)
	assert_int(r.scrap).is_equal(5)


func test_the_trader_builds_on_a_gun_then_a_bay_until_the_ship_is_full() -> void:
	for id: String in Ships.OURS:
		var r := _run()
		_agree(r, Ships.OURS.keys().find(id))
		r.scrap = 400
		r._open_shop()
		var last: int = r.shop.offers.size() - 1
		var had: Dictionary = Ships.OURS[id]
		for i in 5:
			r.command(1, {"c": "mark", "i": last})
			r.command(2, {"c": "mark", "i": last})
			var now := Ships.get_ship(id, r.ship.grown)
			assert_int(r.ship.grown).is_equal(mini(i + 1, 4))
			assert_int(now.mounts.size()).is_equal(had.mounts.size() + [1, 1, 2, 2, 2][i])
			assert_int(now.aux).is_equal(had.aux + [0, 1, 1, 2, 2][i])
		assert_int(r.scrap).is_equal(400 - 4 * Ships.GROW.price)
		r.cargo = ["pulse", "press"]
		assert_bool(r.fit("w%d" % had.mounts.size(), "pulse")).is_true()
		assert_bool(r.fit("a%d" % had.aux, "press")).is_true()
		r._fly("yard")
		assert_str(r.flight.guns["w%d" % had.mounts.size()].id).is_equal("pulse")
		assert_int(r.flight.guns.size()).is_equal(had.mounts.size() + 2)


func test_selling_needs_both_and_brings_two_thirds() -> void:
	var r := _run()
	_agree(r, 0)
	r.scrap = 0
	r.cargo = ["drone", "drone"]
	r._open_shop()
	r.command(1, {"c": "sell", "item": "drone"})
	assert_int(r.scrap).is_equal(0)
	r.command(1, {"c": "sell", "item": "drone"})
	r.command(2, {"c": "sell", "item": "drone"})
	assert_int(r.scrap).override_failure_message("the first one took it back").is_equal(0)
	r.command(1, {"c": "sell", "item": "drone"})
	assert_int(r.scrap).is_equal(20)
	assert_array(r.cargo).contains_exactly(["drone"])
	r.command(1, {"c": "sell", "item": "pulse"})
	r.command(2, {"c": "sell", "item": "pulse"})
	assert_int(r.scrap).override_failure_message("it still sits in its slot").is_equal(20)
	for id: String in Items.WEAPONS.keys() + Items.MODULES.keys():
		assert_int(Items.resale(id)).is_less(int(Items.get_item(id).price))


func test_slots_respect_size_and_power_and_lose_nothing() -> void:
	var r := _run()
	_agree(r, 0)
	r.cargo = ["mortar", "needle", "chip", "capacitor", "lance"]
	assert_bool(r.fit("w0", "mortar")).is_false()
	assert_bool(r.fit("a1", "needle")).is_false()
	assert_bool(r.fit("a9", "chip")).is_false()
	assert_bool(r.fit("w0", "needle")).is_true()
	assert_array(r.cargo).contains(["pulse"])
	assert_bool(r.fit("a1", "chip")).is_true()
	assert_bool(r.fit("a0", "capacitor")).is_false()
	assert_int(r.cargo.size() + r.ship.fit.size()).is_equal(7)


## The journey as bots would have it: flights are won at once, everything between them is clicked through.
func test_the_whole_way() -> void:
	var r := _run()
	var steps := 0
	while r.phase != "end" and steps < 4000:
		steps += 1
		r.tick(0.1)
		match r.phase:
			"vote":
				r.command(1, {"c": "vote", "i": 0})
				r.command(2, {"c": "vote", "i": 0})
			"told", "shop":
				r.command(1, {"c": "ready"})
				r.command(2, {"c": "ready"})
			"flight":
				r.flight.scrap = 5
				r.flight.gate = r.flight.pos
				r.flight.result = "won"
	assert_str(r.phase).is_equal("end")
	assert_bool(r.told.won).is_true()
	assert_int(r.flights).is_greater_equal(4)
	r.command(1, {"c": "ready"})
	r.command(2, {"c": "ready"})
	assert_str(r.phase).is_equal("lobby")


func test_a_lost_flight_ends_the_journey() -> void:
	var r := _run()
	_agree(r, 0)
	r._fly("yard")
	r.flight.result = "lost"
	_wait(r, 3.0)
	assert_str(r.phase).is_equal("end")
	assert_bool(r.told.won).is_false()


func test_whoever_stays_behind_decides_alone() -> void:
	var r := _run()
	r.command(1, {"c": "vote", "i": 1})
	assert_int(r.vote.done).is_equal(-1)
	r.set_crew([1])
	assert_int(r.vote.done).is_equal(1)


func test_trouble_from_an_event_waits_in_the_next_flight() -> void:
	var r := _run()
	_agree(r, 0)
	r._apply({"broken": 1, "plates": 2})
	assert_int(r.ship.plates).is_equal(3)
	r._fly("yard")
	assert_int(r.flight.stations.values().filter(func(s: Dictionary) -> bool: return s.broken > 0.0).size()).is_equal(1)
	assert_int(r.broken).is_equal(0)
