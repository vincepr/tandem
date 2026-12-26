class_name Eva
## A crew member outside the ship, on a line. Static functions that work on a `Flight`, like `FoeMind`.
##
## The big things (`Flight.pods`) only come aboard this way: out through the airlock, take hold by touching, back to the hatch, climb in.
## Some pods are guarded (`pod.guard`): by a lock (`Seal`) or by walls (`Maze`).
## Slow, with little air, and helpless: a small shot stuns, a big one ends it. Whoever is finished is reeled in by the line and stays `down` for a while.
##
## Fields of a crew member: `out` ("" inside, "free" flying, "reel" being pulled in), `at` and `drift` in world pixels, `air` in seconds,
## `stun`, `numb` (cannot be stunned again yet), `load` (the pod in their hands or {}), `seal` (the pod whose lock they work on or {}), `shy` (seconds until they take hold of a lock again), `reel` (seconds on the way back), `down` (seconds until they are up again).

const AIR := 20.0
const LOW := 6.0                 ## Air at which it is time to go back.
const PUSH := 215.0
const DRAG := 1.5
const HEAVY := 0.62              ## Speed with a pod in the arms.
const LINE := 440.0              ## Length of the line, from the hatch.
const R := 13.0
const GRAB := 44.0
const HATCH := 80.0              ## So near to the hatch one can climb in.
const STUN := 1.4
const CALM := 0.4                ## How much air it takes to work on a lock, compared to flying.
const DOWN := 6.0


static func blank() -> Dictionary:
	return {"out": "", "at": Vector2.ZERO, "drift": Vector2.ZERO, "air": AIR, "stun": 0.0, "numb": 0.0, "load": {}, "seal": {}, "shy": 0.0, "reel": 0.0, "down": 0.0}


static func leave(f: Flight, c: Dictionary) -> void:
	c.merge(blank(), true)
	c.out = "free"
	c.at = f.hatch()
	c.drift = f.vel + f.hatch_way * 70.0
	c.seat_wait = Flight.SEAT_WAIT
	f.note("out", c.at)


## Back in through the hatch, with whatever they are holding.
static func enter(f: Flight, c: Dictionary) -> void:
	var pod: Dictionary = c.load
	_inside(f, c)
	c.seat_wait = Flight.SEAT_WAIT
	f.note("in", f.hatch())
	if not pod.is_empty():
		f.bring_home(pod)


static func _inside(f: Flight, c: Dictionary) -> void:
	let_go(c)
	c.out = ""
	c.pos = ShipLayout.centre(f.lay.stations.lock)


static func let_go(c: Dictionary) -> void:
	if not c.seal.is_empty():
		c.seal.by = 0
		c.shy = 1.0
	c.seal = {}
	if not c.load.is_empty():
		c.load.by = 0
	c.load = {}


static func can_enter(f: Flight, c: Dictionary) -> bool:
	return c.out == "free" and c.stun <= 0.0 and c.seal.is_empty() and c.at.distance_to(f.hatch()) < HATCH


static func tick(f: Flight, n: int, c: Dictionary, stick: Vector2, dt: float) -> void:
	if c.out == "reel":
		_reel(f, c, dt)
		return
	c.stun = maxf(0.0, c.stun - dt)
	c.numb = maxf(0.0, c.numb - dt)
	var before: float = c.air
	var foul := f.clouds.any(func(o: Dictionary) -> bool: return o.pos.distance_to(c.at) < o.r)
	c.air -= dt * (3.0 if foul else 1.0) * (1.0 if c.seal.is_empty() else CALM)
	if before > LOW and c.air <= LOW:
		f.note("air_low", c.at, {"n": n})
	if c.air <= 0.0:
		finish(f, n, c)
		return
	c.shy = maxf(0.0, c.shy - dt)
	if not c.seal.is_empty():
		_work(f, n, c, stick, dt)
		return
	if c.stun <= 0.0 and stick.length() > 0.1:
		c.drift += stick.limit_length(1.0) * PUSH * (1.0 if c.load.is_empty() else HEAVY) * dt
		c.face = lerp_angle(c.face, stick.angle(), minf(1.0, dt * 8.0))
	c.drift *= exp(-DRAG * dt)
	c.at += c.drift * dt
	_line(f, c)
	_bump(f, n, c, dt)
	for pod: Dictionary in f.pods:
		if pod.guard == "maze" and not pod.home:
			Maze.bump(f, n, c, pod)
	if c.out != "free":
		return
	if c.load.is_empty():
		for pod: Dictionary in f.pods:
			if pod.home or pod.shut > 0.0 or pod.by or c.stun > 0.0:
				continue
			if pod.guard == "seal":
				if c.shy <= 0.0 and pod.pos.distance_to(c.at) < Seal.REACH:
					pod.by = n
					c.seal = pod
					f.note("click", pod.pos, {"n": n})
					break
			elif pod.pos.distance_to(c.at) < GRAB:
				if pod.guard == "maze":
					f.note("boom", pod.pos, {"r": Maze.size(pod.maze), "rock": true})
				_take(f, n, c, pod)
				break
	else:
		c.load.pos = c.load.pos.lerp(c.at - Vector2.from_angle(c.face) * 26.0, minf(1.0, dt * 9.0))


static func _take(f: Flight, n: int, c: Dictionary, pod: Dictionary) -> void:
	pod.guard = ""
	pod.by = n
	c.load = pod
	f.note("grab", pod.pos, {"n": n})


## Holding on to a lock. What is done stays done when they are torn off.
static func _work(f: Flight, n: int, c: Dictionary, stick: Vector2, dt: float) -> void:
	var pod: Dictionary = c.seal
	var out: Vector2 = (c.at - pod.pos).normalized()
	c.at = c.at.lerp(pod.pos + out * Seal.REACH, minf(1.0, dt * 8.0))
	c.drift = Vector2.ZERO
	c.face = (-out).angle()
	_bump(f, n, c, dt)
	if c.out != "free" or c.stun > 0.0 or c.at.distance_to(f.hatch()) > LINE:
		let_go(c)
	elif Seal.tick(f, n, pod, stick, dt):
		c.seal = {}
		f.note("unlocked", pod.pos)
		_take(f, n, c, pod)


## The line does not stretch: a ship that flies on drags them along.
static func _line(f: Flight, c: Dictionary) -> void:
	var gap: Vector2 = c.at - f.hatch()
	if gap.length() <= LINE:
		return
	var way := gap.normalized()
	c.at = f.hatch() + way * LINE
	var away: float = (c.drift - f.vel).dot(way)
	if away > 0.0:
		c.drift -= way * away


static func _bump(f: Flight, n: int, c: Dictionary, dt: float) -> void:
	var near := f.hull_gap(c.at)
	if near[0] < 8.0:
		var out: Vector2 = (c.at - f.pos - near[1]).normalized()
		c.at += out * (minf(8.0 - near[0], 4.0) + 160.0 * dt)
		c.drift -= out * minf(0.0, (c.drift - f.vel).dot(out))
	for rock: Dictionary in f.rocks:
		var gap: Vector2 = c.at - rock.pos
		if gap.length() < rock.r + R:
			var out := gap.normalized()
			var into: float = (rock.vel - c.drift).dot(out)
			c.at = rock.pos + out * (rock.r + R)
			c.drift += out * maxf(0.0, into) * 1.4
			if into > 170.0:
				hit(f, n, c, 1)
	for foe: Dictionary in f.foes:
		if foe.hp > 0.0 and foe.pos.distance_to(c.at) < foe.r + R:
			hit(f, n, c, 2 if Foes.ALL[foe.kind].has("boss") else 1)
			c.drift += (c.at - foe.pos).normalized() * 60.0


## Something hits them. False if it goes past.
static func hit(f: Flight, n: int, c: Dictionary, dmg: float) -> bool:
	if c.out != "free" or (c.numb > 0.0 and dmg < 2):
		return false
	if dmg >= 2:
		finish(f, n, c)
		return true
	c.stun = STUN
	c.numb = STUN * 2.0
	f.note("stun", c.at, {"n": n})
	return true


static func finish(f: Flight, n: int, c: Dictionary) -> void:
	let_go(c)
	c.out = "reel"
	c.reel = 0.0
	f.note("reel", c.at, {"n": n})


static func _reel(f: Flight, c: Dictionary, dt: float) -> void:
	c.reel += dt
	c.face += dt * 13.0
	var gap: Vector2 = f.hatch() - c.at
	var step: float = (160.0 + 620.0 * c.reel) * dt
	if gap.length() <= step + 6.0:
		_inside(f, c)
		c.down = DOWN * (0.6 if f.solo else 1.0)
		f.note("thud", f.hatch())
		return
	# Swinging from side to side on the way.
	c.at += f.vel * dt + gap.normalized() * step + gap.normalized().orthogonal() * cos(c.reel * 11.0) * minf(gap.length(), 160.0) * 1.6 * dt
