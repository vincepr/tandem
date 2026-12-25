extends GdUnitTestSuite
## Every ship, item and event must be playable as it is written down.


func test_every_station_exists_and_can_be_reached() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		var data := lay.data
		var needed := ["helm", "shield", "patch", "core", "lever", "battery", "lock"] + range(data.mounts.size()).map(func(i: int) -> String: return "w%d" % i)
		for station: String in needed:
			assert_bool(lay.stations.has(station)).override_failure_message("%s has no %s" % [id, station]).is_true()
			var way := lay.path(ShipLayout.centre(lay.stations.helm), ShipLayout.centre(lay.stations[station]))
			assert_int(way.size()).override_failure_message("%s: no way to %s" % [id, station]).is_greater(0)
		assert_int(lay.stations.size()).is_equal(needed.size())


func test_core_and_lever_are_far_apart() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		assert_int(lay.path(ShipLayout.centre(lay.stations.core), ShipLayout.centre(lay.stations.lever)).size()).override_failure_message(id).is_greater(5)


func test_the_battery_is_away_from_the_shield_and_the_lock_opens_into_space() -> void:
	for id: String in Ships.OURS:
		var lay := ShipLayout.of(id)
		assert_int(lay.path(ShipLayout.centre(lay.stations.battery), ShipLayout.centre(lay.stations.shield)).size()).override_failure_message(id).is_greater(4)
		assert_vector(lay.way_out(lay.stations.lock)).override_failure_message(id).is_not_equal(Vector2.ZERO)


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


func test_sectors_name_real_things() -> void:
	for id: String in Sectors.ALL:
		var sector: Dictionary = Sectors.ALL[id]
		assert_bool(sector.boss == "" or (Foes.ALL.has(sector.boss) and Ships.THEIRS.has(sector.boss))).is_true()
		assert_bool(sector.pods > 0 or sector.boss != "").is_true()
		assert_bool(sector.pods == 0 or not sector.guards.is_empty()).is_true()
		for group: Array in sector.guards + sector.flow[1]:
			for kind: String in group:
				assert_bool(Foes.ALL.has(kind)).override_failure_message("%s: %s" % [id, kind]).is_true()


## Together the guns have to reach every direction, or something could sit where nobody can shoot it.
func test_guns_cover_all_directions() -> void:
	for id: String in Ships.OURS:
		for degree in range(0, 360, 5):
			assert_bool(Ships.OURS[id].mounts.any(func(m: Dictionary) -> bool: return absf(angle_difference(deg_to_rad(m.face), deg_to_rad(degree))) <= deg_to_rad(m.arc) + 0.001)).override_failure_message("%s is blind at %d" % [id, degree]).is_true()


func test_events_always_leave_a_way_and_name_real_things() -> void:
	for id: String in Events.ALL:
		var event: Dictionary = Events.ALL[id]
		assert_int(event.notes.size()).is_equal(2)
		assert_bool(event.options.any(func(o: Dictionary) -> bool: return not o.has("cost") and not o.has("need"))).is_true()
		for option: Dictionary in event.options:
			assert_bool(not option.has("need") or Items.MODULES.has(option.need)).is_true()
			for end: Dictionary in option.ends:
				if end.do.has("fight"):
					assert_bool(Sectors.ALL.has(end.do.fight)).is_true()


func test_every_icon_exists() -> void:
	for id: String in Items.WEAPONS.keys() + Items.MODULES.keys() + ["helm", "shield", "patch", "core", "lever", "battery", "lock", "repair", "fight", "event", "shop", "scrap", "plate", "pod", "gate", "empty"]:
		assert_bool(Look.ICONS.has(id)).override_failure_message("no icon for " + id).is_true()
