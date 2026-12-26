class_name Seal
## An alien lock on a pod (`pod.guard` "seal"), worked from outside with the stick alone. Static functions on the dictionary `pod.seal`, called by `Eva`.
##
## "rings": three rings with a mark each, all marks have to point up. Up and down picks a ring, left and right turns it, and the next ring inside turns the other way:
##   so it opens from the outside in. "echo": it shows some signs, one after the other, and wants to see them again.
## A new kind needs `make`, `push`, a line in `advice` and in `say`, and a picture in `SpaceView._seal`.

const REACH := 122.0             ## Size of the lock, and so how near one has to come.
const PLACES := 6                ## Positions of a ring.
const RINGS := 3
const SIGNS := 4                 ## How many signs there are in a row.
const SHOW := 0.6                ## Seconds for each of them.
const WAYS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]


static func make(rng: RandomNumberGenerator, kind := "") -> Dictionary:
	if kind == "":
		kind = "rings" if rng.randf() < 0.5 else "echo"
	var seal := {"kind": kind, "way": -1, "again": 0.0, "wrong": 0.0}
	if kind == "rings":
		var at := range(RINGS).map(func(_i: int) -> int: return rng.randi_range(1, PLACES - 1))
		seal.merge({"at": at, "seen": at.map(func(p: int) -> float: return float(p)), "pick": 0})
	else:
		var code := [rng.randi() % 4]
		while code.size() < SIGNS:
			code.append((code[-1] + rng.randi_range(1, 3)) % 4)
		seal.merge({"code": code, "done": 0, "show": -0.5})
	return seal


## A sign that is shown just now, -1 if none is.
static func shown(seal: Dictionary) -> int:
	if seal.show < 0.0 or seal.show >= SIGNS * SHOW or fmod(seal.show, SHOW) > SHOW * 0.72:
		return -1
	return seal.code[int(seal.show / SHOW)]


static func listens(seal: Dictionary) -> bool:
	return seal.kind != "echo" or seal.show >= SIGNS * SHOW


## True as soon as it is open.
static func tick(f: Flight, n: int, pod: Dictionary, stick: Vector2, dt: float) -> bool:
	var seal: Dictionary = pod.seal
	seal.wrong = maxf(0.0, seal.wrong - dt)
	if seal.kind == "rings":
		for i in RINGS:
			seal.seen[i] = lerpf(seal.seen[i], seal.at[i], 1.0 - exp(-18.0 * dt))
	elif not listens(seal):
		var before := shown(seal)
		seal.show += dt
		if shown(seal) >= 0 and before < 0:
			f.note("sign", pod.pos, {"way": shown(seal)})
	# A stick has to come back before it counts again, but held it goes on after a moment.
	var way: int = seal.way if stick.length() > 0.4 else -1
	if stick.length() > 0.65:
		way = (1 if stick.x > 0.0 else 3) if absf(stick.x) > absf(stick.y) else (2 if stick.y > 0.0 else 0)
	seal.again -= dt
	if way < 0 or (way == seal.way and (seal.kind == "echo" or seal.again > 0.0)) or not listens(seal):
		seal.way = way
		return false
	seal.again = 0.4 if way != seal.way else 0.2
	seal.way = way
	return push(f, n, pod, way)


static func push(f: Flight, n: int, pod: Dictionary, way: int) -> bool:
	var seal: Dictionary = pod.seal
	if seal.kind == "echo":
		if way != seal.code[seal.done]:
			seal.done = 0
			seal.show = -0.7
			seal.wrong = 0.5
			f.note("wrong_sign", pod.pos, {"n": n})
			return false
		seal.done += 1
		f.note("sign", pod.pos, {"way": way})
		return seal.done >= SIGNS
	if way in [0, 2]:
		seal.pick = clampi(seal.pick + (1 if way == 2 else -1), 0, RINGS - 1)
		f.note("click", pod.pos, {"n": n})
		return false
	var turn := 1 if way == 1 else -1
	seal.at[seal.pick] += turn
	if seal.pick + 1 < RINGS:
		seal.at[seal.pick + 1] -= turn
	f.note("click", pod.pos, {"n": n, "home": is_home(seal, seal.pick)})
	return range(RINGS).all(func(i: int) -> bool: return is_home(seal, i))


static func is_home(seal: Dictionary, ring: int) -> bool:
	return posmod(seal.at[ring], PLACES) == 0


## What somebody does who knows how it works, for `FlightBot`: a direction, -1 = nothing yet.
static func advice(seal: Dictionary) -> int:
	if not listens(seal):
		return -1
	if seal.kind == "echo":
		return seal.code[seal.done]
	for i in RINGS:
		if not is_home(seal, i):
			if seal.pick != i:
				return 2 if seal.pick < i else 0
			return 3 if posmod(seal.at[i], PLACES) <= PLACES / 2 else 1
	return -1


## [title, line] for the screen.
static func say(seal: Dictionary) -> Array:
	if seal.kind == "rings":
		return ["A pod with an alien lock", "Go out and turn all marks to the top. Up and down picks a ring, left and right turns it."]
	return ["A pod with an alien lock", "Go out, watch the signs, then repeat them with the stick."]
