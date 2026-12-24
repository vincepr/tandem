extends GdUnitTestSuite
## Votes, coin, trader and slots: the journey around the fights.


func _run() -> Run:
	var r := Run.new(7)
	r.solo = false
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
	_wait(r, 10.0)
	assert_int(r.vote.done).is_equal(-1)
	_wait(r, 14.0)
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
				assert_bool(r.phase in ["vote", "battle"]).is_true()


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
	r.command(1, {"c": "mark", "i": 1})
	assert_array(r.cargo).is_empty()
	r.command(2, {"c": "mark", "i": 1})
	assert_array(r.cargo).contains_exactly([r.shop.offers[1].id])
	assert_int(r.scrap).is_equal(100 - r.shop.offers[1].price)
	r.command(1, {"c": "mark", "i": 1})
	r.command(2, {"c": "mark", "i": 1})
	assert_int(r.cargo.size()).is_equal(1)


func test_slots_respect_size_and_power_and_lose_nothing() -> void:
	var r := _run()
	_agree(r, 0)
	r.cargo = ["mortar", "breaker", "drone", "capacitor"]
	assert_bool(r.fit("w0", "mortar")).is_false()
	assert_bool(r.fit("a1", "breaker")).is_false()
	assert_bool(r.fit("a9", "drone")).is_false()
	assert_bool(r.fit("w0", "breaker")).is_true()
	assert_array(r.cargo).contains(["pulse"])
	assert_bool(r.fit("a1", "drone")).is_true()
	assert_bool(r.fit("a0", "capacitor")).is_false()
	assert_int(r.cargo.size() + r.ship.fit.size()).is_equal(7)


func test_the_whole_way_with_bots() -> void:
	var r := _run()
	var bots := {}
	var last := 0
	var steps := 0
	while not (r.phase == "end") and steps < 60000:
		steps += 1
		r.tick(1.0 / 30.0)
		match r.phase:
			"vote":
				r.command(1, {"c": "vote", "i": 0})
				r.command(2, {"c": "vote", "i": 0})
			"told", "shop":
				r.command(1, {"c": "ready"})
				r.command(2, {"c": "ready"})
			"battle":
				if r.battles != last:
					last = r.battles
					r.ship.hull = r.ship.hull_max
					for n: int in [1, 2]:
						bots[n] = BattleBot.new(n, 0.9, n)
						bots[n].send = func(cmd: Dictionary) -> void: r.command(n, cmd)
						bots[n].walk = func(pos: Vector2) -> void: r.battle.walk(n, pos)
				var f := r.battle.view()
				for n: int in bots:
					bots[n].step(1.0 / 30.0, f, r.battle.lay)
	assert_str(r.phase).is_equal("end")
	assert_int(last).is_greater(1)
	r.command(1, {"c": "ready"})
	r.command(2, {"c": "ready"})
	assert_str(r.phase).is_equal("lobby")
