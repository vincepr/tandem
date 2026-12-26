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
var _slow := 0.0                 ## Seconds until it knows the next move at a lock.
var _move := -1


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
	if c.out:
		_outside(f, c, hand)
	elif c.seat != "" and c.seat != _job:
		if c.seat_wait <= 0.0:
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
	var awake := f.foes.filter(func(o: Dictionary) -> bool: return not o.asleep and o.pos.distance_to(f.pos) < 700.0).size()
	# Charge in time, sooner if it is quiet.
	if (n == 2 or f.solo) and f.cell.coming <= 0.0 and (f.shield.power < 0.35 or (mine == "battery" and f.shield.power < 1.0) or (awake == 0 and f.shield.power < 0.7)):
		return "battery"
	if (n == 2 or f.solo) and awake < 3 and _pod(f):
		return "lock"
	if n == 1 and not f.solo:
		return "helm"
	# Alone, or the second one: whatever is needed most.
	var threat := not is_nan(f.guard_advice())
	var guarded: bool = taken == "shield" or f.stations.shield.auto > 0.0 or f.solo
	var best := ""
	var least := INF
	for slot: String in f.guns:
		var advice := f.gun_advice(slot)
		if not advice.has("far") or taken == slot or f.stations[slot].auto > 0.0:
			continue
		# A gun whose special is ready is worth the walk, and slow shells rarely meet what is far away.
		var speed: float = Items.WEAPONS[f.guns[slot].id].speed
		var worth: float = advice.far * (clampf(900.0 / speed, 1.0, 2.2) if speed > 0.0 else 1.0) - (120.0 if mine == slot else 0.0) - (200.0 if f.guns[slot].rest <= 0.0 else 0.0)
		if worth < least:
			least = worth
			best = slot
	if f.solo and f.stations.helm.auto <= 0.0 and (best == "" or f.stage == "gate"):
		return "helm"
	if threat and not guarded and f.shots.size() > (3 if best else 0) and f.stations.shield.broken <= 0.0:
		return "shield"
	if best:
		return best
	return mine if mine else "shield"


## A pod that can be fetched from here, {} if there is none.
func _pod(f: Flight) -> Dictionary:
	for pod: Dictionary in f.pods:
		if not pod.home and pod.shut <= 0.0 and pod.by == 0 and pod.pos.distance_to(f.hatch()) < Eva.LINE * 0.7:
			return pod
	return {}


func _outside(f: Flight, c: Dictionary, hand: Dictionary) -> void:
	if not c.seal.is_empty():
		_unlock(f, c, hand)
		return
	var pod := _pod(f)
	var back: bool = not c.load.is_empty() or pod.is_empty() or c.air < Eva.LOW + 2.0
	if back and Eva.can_enter(f, c) and c.seat_wait <= 0.0:
		f.press(n, "back")
		return
	var goal: Vector2 = f.hatch() + f.hatch_way * 30.0 if back else pod.pos
	var way: Vector2 = (goal - c.at).normalized()
	var near := f.hull_gap(c.at)
	if near[0] < 30.0 and way.dot(c.at - f.pos) < 0.0:
		# Around the ship, not through it.
		var side: Vector2 = (c.at - f.pos).normalized().orthogonal()
		way = side * (1.0 if side.dot(way) >= 0.0 else -1.0)
	elif not back and pod.guard == "maze":
		way = Maze.way(pod, c.at)
	hand.stick = way


## One move at a time, with the stick coming back in between, as people do it.
func _unlock(f: Flight, c: Dictionary, hand: Dictionary) -> void:
	if c.air < Eva.LOW:
		f.press(n, "back")
		return
	_slow -= 1.0 / 60.0
	if _slow > 0.0:
		if _move >= 0 and _slow > lerpf(0.5, 0.18, skill):
			hand.stick = Seal.WAYS[_move]
		return
	_move = Seal.advice(c.seal.seal)
	if _move >= 0 and _rng.randf() < 0.12 * (1.0 - skill):
		_move = _rng.randi() % 4
	_slow = lerpf(0.65, 0.3, skill)


func _go(f: Flight, c: Dictionary, hand: Dictionary) -> void:
	var goal := ShipLayout.centre(f.lay.stations[_job])
	if c.pos.distance_to(goal) < 0.5:
		hand.main = f.stations[_job].broken > 0.0 or _job == "patch"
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
		"battery":
			hand.main = f.cell.needle < f.cell.band
		"shield":
			var want := f.guard_advice()
			if not is_nan(want):
				hand.stick = Vector2.from_angle(want + _wobble)
			var near := f.shots.filter(func(s: Dictionary) -> bool: return not s.ours and s.pos.distance_to(f.pos) < f.ring + 90.0).size()
			for foe: Dictionary in f.foes:
				if foe.do == "charge" and foe.pos.distance_to(f.pos) < f.ring + 200.0:
					near += 9
			hand.main = near > 6 and not _pressed
		_:
			var advice := f.gun_advice(seat)
			if advice.has("angle"):
				hand.stick = Vector2.from_angle(advice.angle + _wobble * 0.4)
				hand.main = absf(angle_difference(f.guns[seat].angle, advice.angle)) < 0.3
				if hand.main and f.guns[seat].rest <= 0.0 and advice.far < 420.0 and _rng.randf() < 0.05 * skill:
					f.press(n, "special")
