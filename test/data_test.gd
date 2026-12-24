extends GdUnitTestSuite
## Every ship, item and event must be playable as it is written down.


func test_every_station_exists_and_can_be_reached() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		var data := lay.data
		var needed := Ships.STATIONS_NEEDED + range(data.mounts.size()).map(func(i: int) -> String: return "w%d" % i) + range(data.aux).map(func(i: int) -> String: return "a%d" % i)
		for station: String in needed:
			assert_bool(lay.stations.has(station)).override_failure_message("%s has no %s" % [id, station]).is_true()
			var way := lay.path(ShipLayout.centre(lay.stations.helm), ShipLayout.centre(lay.stations[station]))
			assert_int(way.size()).override_failure_message("%s: no way to %s" % [id, station]).is_greater(0)
		assert_int(lay.stations.size()).is_equal(needed.size())


func test_stations_do_not_crowd_each_other() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		for a: String in lay.stations:
			for b: String in lay.stations:
				if a < b and lay.room(lay.stations[a]) == lay.room(lay.stations[b]):
					assert_float(Vector2(lay.stations[a]).distance_to(Vector2(lay.stations[b]))).override_failure_message("%s: %s and %s are too close" % [id, a, b]).is_greater(1.2)


func test_doors_lie_between_rooms() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		for d: Array in lay.doors:
			assert_bool(lay.room(d[0]) != "" and lay.room(d[1]) != "" and lay.room(d[0]) != lay.room(d[1])).override_failure_message("%s: door %s" % [id, d]).is_true()


func test_all_rooms_have_names_and_ships_start_within_their_power() -> void:
	for id: String in Ships.OURS.keys() + Ships.THEIRS.keys():
		var lay := ShipLayout.of(id)
		assert_array(lay.rooms.keys()).contains_exactly_in_any_order(lay.data.rooms.keys())
	for id: String in Ships.OURS:
		var data: Dictionary = Ships.OURS[id]
		assert_int(Items.power_used(data.fit)).is_less_equal(data.power)
		for slot: String in data.fit:
			assert_bool(Items.fits(data, slot, data.fit[slot])).is_true()


func test_enemy_guns_and_systems_sit_in_real_rooms() -> void:
	for id: String in Ships.THEIRS:
		var data: Dictionary = Ships.THEIRS[id]
		for gun: Dictionary in data.guns:
			assert_str(data.systems[gun.room]).is_equal("weapons")
		for room: String in data.systems:
			assert_bool(data.rooms.has(room)).is_true()


func test_events_always_leave_a_way_and_name_real_things() -> void:
	for id: String in Events.ALL:
		var event: Dictionary = Events.ALL[id]
		assert_int(event.notes.size()).is_equal(2)
		assert_bool(event.options.any(func(o: Dictionary) -> bool: return not o.has("cost") and not o.has("need"))).is_true()
		for option: Dictionary in event.options:
			assert_bool(not option.has("need") or Items.MODULES.has(option.need)).is_true()
			for end: Dictionary in option.ends:
				if end.do.has("fight"):
					assert_bool(Ships.THEIRS.has(end.do.fight)).is_true()


func test_every_icon_exists() -> void:
	for id: String in Items.WEAPONS.keys() + Items.MODULES.keys() + Items.CARRY.keys() + ["helm", "engine", "shields", "gunnery", "reactor", "valve", "fight", "event", "shop", "weapons", "bridge", "engines", "repair"]:
		assert_bool(Look.ICONS.has(id)).override_failure_message("no icon for " + id).is_true()
