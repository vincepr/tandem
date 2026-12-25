class_name FlightBot extends RefCounted
## Plays one crew member through the same hands a person has. For tests, for `tools/duel.gd`, and to watch.
##
## `skill` 0..1: how soon it reacts and how well it aims. The first bot likes the helm, the second one guns and shield.

var n := 1
var skill := 0.7

var _rng := RandomNumberGenerator.new()
var _job := ""
var _think_in := 0.0
var _main := false
var _pressed := false            ## Is main down since the last tick?
var _wobble := 0.0
var _way := PackedVector2Array()


func _init(player: int, how_good: float, rng_seed: int) -> void:
	n = player
	skill = how_good
	_rng.seed = rng_seed


func step(f: Flight, dt: float) -> void:
	if f.result != "" or not f.crew.has(n):
		return
	_think_in -= dt
	if _think_in <= 0.0:
		_think_in = lerpf(0.9, 0.25, skill)
		_wobble = _rng.randf_range(-1.0, 1.0) * (1.0 - skill) * 0.5
		_job = _pick(f)
	var hand := {"stick": Vector2.ZERO, "main": false}
	var c: Dictionary = f.crew[n]
	if c.seat != "" and c.seat != _job:
		# Leave it running if that is possible and worth it.
		if c.auto_wait <= 0.0 and c.seat in ["helm", "shield"]:
			f.press(n, "auto")
		elif c.seat_wait <= 0.0:
			f.press(n, "back")
	elif c.seat != "":
		_work(f, c.seat, hand)
	elif _job != "":
		_go(f, c, hand)
	if hand.main and not _pressed:
		f.press(n, "main")
	_pressed = hand.main
	f.hands[n] = hand


func _pick(f: Flight) -> String:
	var other := {}
	for m: int in f.crew:
		if m != n:
			other = f.crew[m]
	var taken: String = other.get("seat", "")
	var mine: String = f.crew[n].seat
	for station: String in f.stations:
		if f.stations[station].broken > 0.0 and (n == f.crew.keys().max() or f.stations.helm.broken > 0.0):
			return station
	if f.ship.plates > 0 and f.ship.hull <= f.ship.hull_max - Flight.PATCH_HULL and (f.stage == "gate" or f.ship.hull < f.ship.hull_max * 0.65):
		if n == f.crew.keys().max():
			return "patch"
	# The nova, when it is worth it: the first bot goes to the lever, the second one to the core.
	if f.nova.charge >= 1.0 and (not f.boss().is_empty() or f.foes.filter(func(o: Dictionary) -> bool: return not o.asleep).size() > 5):
		return "lever" if n == 1 and not f.solo else "core"
	if n == 1 and not f.solo:
		return "helm"
	# Alone, or the second one: whatever is needed most.
	var threat := not is_nan(f.guard_advice())
	var guarded: bool = taken == "shield" or f.stations.shield.auto > 0.0
	var best := ""
	var least := INF
	for slot: String in f.guns:
		var advice := f.gun_advice(slot)
		if advice.has("far") and taken != slot and f.stations[slot].auto <= 0.0 and advice.far - (120.0 if mine == slot else 0.0) < least:
			least = advice.far - (120.0 if mine == slot else 0.0)
			best = slot
	if f.solo and f.stations.helm.auto <= 0.0 and (best == "" or f.stage == "gate"):
		return "helm"
	if threat and not guarded and f.shots.size() > (3 if best else 0) and f.stations.shield.broken <= 0.0:
		return "shield"
	if best:
		return best
	return mine if mine else "shield"


func _go(f: Flight, c: Dictionary, hand: Dictionary) -> void:
	var goal := ShipLayout.centre(f.lay.stations[_job])
	if c.pos.distance_to(goal) < 0.5:
		hand.main = f.stations[_job].broken > 0.0 or _job in ["patch", "lever"]
		if not hand.main and c.seat_wait <= 0.0:
			f.press(n, "back")
		return
	_way = f.lay.path(c.pos, goal)
	var next := goal
	for i in range(1, _way.size()):
		if c.pos.distance_to(_way[i]) > 0.25:
			next = _way[i]
			break
	hand.stick = (next - c.pos).normalized()


func _work(f: Flight, seat: String, hand: Dictionary) -> void:
	match seat:
		"helm":
			hand.stick = f.helm_advice().rotated(_wobble)
			for s: Dictionary in f.shots:
				if not s.ours and s.dmg > 1 and s.pos.distance_to(f.pos) < f.ring + 160.0 and _rng.randf() < 0.1 * skill:
					hand.main = not _pressed
		"core":
			if f.nova.done == 4:
				hand.main = true
			elif f.nova_reader() and f.crew[n].flick and _rng.randf() < 0.05 + 0.1 * skill:
				hand.stick = Flight.WAYS[f.nova.code[f.nova.done]]
		"shield":
			var want := f.guard_advice()
			if not is_nan(want):
				hand.stick = Vector2.from_angle(want + _wobble)
			var near := f.shots.filter(func(s: Dictionary) -> bool: return not s.ours and s.pos.distance_to(f.pos) < f.ring + 90.0)
			hand.main = near.size() > 6 and not _pressed
		_:
			var advice := f.gun_advice(seat)
			if advice.has("angle"):
				hand.stick = Vector2.from_angle(advice.angle + _wobble * 0.4)
				hand.main = absf(angle_difference(f.guns[seat].angle, advice.angle)) < 0.3
