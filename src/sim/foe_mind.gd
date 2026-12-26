class_name FoeMind
## How each kind of foe behaves. One function per kind, called every tick unless it sleeps or is stunned.
## A foe's own memory: `t` seconds until the next thing, `do` what it is doing, `n` counter, `side` which way round, `aim` an angle.
## Everything that hurts is announced: a pause, a line, a glow (the screen draws them from `do` and `t`).

const ARMOUR := 2.5              ## Radians of the Warden that nothing goes through.
const BEAM_LONG := 1500.0


static func think(f: Flight, foe: Dictionary, dt: float) -> void:
	foe.t -= dt
	match foe.kind:
		"mite": _mite(f, foe, dt)
		"gunner": _gunner(f, foe, dt)
		"lancer": _lancer(f, foe, dt)
		"mine": _mine(f, foe, dt)
		"nest": _nest(f, foe, dt)
		"rammer": _rammer(f, foe, dt)
		"jackal": _jackal(f, foe, dt)
		"moth": _moth(f, foe, dt)
		"warden": _warden(f, foe, dt)


static func _count(f: Flight, kind: String) -> int:
	return f.foes.filter(func(o: Dictionary) -> bool: return o.kind == kind and not o.asleep).size()


static func _speed(foe: Dictionary) -> float:
	return Foes.ALL[foe.kind].speed


## Flies towards a velocity; `grip` says how quickly.
static func _steer(foe: Dictionary, want: Vector2, grip: float, dt: float) -> void:
	foe.vel = foe.vel.lerp(want, 1.0 - exp(-grip * dt))


## Circles the ship at a distance.
static func _circle(f: Flight, foe: Dictionary, far: float, dt: float, grip := 2.0) -> void:
	var gap: Vector2 = f.pos - foe.pos
	var way := gap.normalized()
	var in_out := clampf((gap.length() - far) / 90.0, -1.0, 1.0)
	_steer(foe, (way * in_out + way.orthogonal() * foe.side * (1.0 - absf(in_out) * 0.7)).normalized() * _speed(foe), grip, dt)
	foe.face = rotate_toward(foe.face, way.angle(), 4.0 * dt)


static func _mite(f: Flight, foe: Dictionary, dt: float) -> void:
	var gap: Vector2 = f.pos + f.vel * 0.3 - foe.pos
	var way := gap.normalized() + gap.normalized().orthogonal() * sin(f.time * 2.3 + foe.side * 2.0 + foe.hp_max) * 0.45
	for other: Dictionary in f.foes:
		if other.kind == "mite" and other != foe and other.pos.distance_squared_to(foe.pos) < 900.0:
			way += (foe.pos - other.pos).normalized() * 0.5
	_steer(foe, way.normalized() * _speed(foe), 2.6, dt)
	foe.face = foe.vel.angle()


static func _gunner(f: Flight, foe: Dictionary, dt: float) -> void:
	_circle(f, foe, 330.0, dt)
	if foe.t <= 0.0 and foe.pos.distance_to(f.pos) < 560.0:
		var angle: float = (f.pos - foe.pos).angle()
		f.shoot(foe, foe.pos + Vector2.from_angle(angle) * foe.r, angle, 200.0)
		f.note("foe_shoot", foe.pos)
		foe.n += 1
		foe.t = 0.22 if foe.n % 2 else 3.1


## Stops, shows a line, and shoots along it.
static func _lancer(f: Flight, foe: Dictionary, dt: float) -> void:
	if foe.do == "aim":
		_steer(foe, Vector2.ZERO, 4.0, dt)
		if foe.t > 0.4:
			foe.aim = (f.pos + f.vel * 0.25 - foe.pos).angle()
		foe.face = foe.aim
		if foe.t <= 0.0:
			f.shoot(foe, foe.pos + Vector2.from_angle(foe.aim) * foe.r, foe.aim, 880.0, 9.0, 2, 1.6)
			f.note("lance", foe.pos)
			foe.do = ""
			foe.t = 2.8
		return
	_circle(f, foe, 430.0, dt)
	if foe.t <= 0.0 and foe.pos.distance_to(f.pos) < 580.0:
		foe.do = "aim"
		foe.t = 1.4
		foe.aim = foe.face
		f.note("aimed", foe.pos)


static func _mine(f: Flight, foe: Dictionary, dt: float) -> void:
	_steer(foe, (f.pos - foe.pos).normalized() * _speed(foe), 1.0, dt)
	foe.face += dt * 0.6
	if foe.do == "" and foe.pos.distance_to(f.pos) < f.ring + 95.0:
		foe.do = "fuse"
		foe.t = 0.9
		f.note("aimed", foe.pos)
	elif foe.do == "fuse" and foe.t <= 0.0:
		foe.hp = 0.0


static func mine_bursts(f: Flight, foe: Dictionary) -> void:
	for i in 10:
		f.shoot(foe, foe.pos, i * TAU / 10.0 + foe.face, 190.0, 6.0, 1, 2.2)


static func _nest(f: Flight, foe: Dictionary, dt: float) -> void:
	_steer(foe, Vector2.ZERO, 1.0, dt)
	foe.face += dt * 0.25
	if foe.t <= 0.0:
		foe.t = 4.6
		if _count(f, "mite") < 5:
			var child := f.spawn("mite", foe.pos + Vector2.from_angle(foe.face * 3.0) * foe.r)
			child.vel = Vector2.from_angle(foe.face * 3.0) * 200.0


## Never shoots. Lines up, and throws itself at the ship; `Flight._ram` ends it there. If it misses it tries again.
static func _rammer(f: Flight, foe: Dictionary, dt: float) -> void:
	match str(foe.do):
		"":
			_circle(f, foe, 400.0, dt)
			if foe.t <= 0.0 and foe.pos.distance_to(f.pos) < 480.0:
				foe.do = "ready"
				foe.t = 1.4
				f.note("aimed", foe.pos)
		"ready":
			_line_up(f, foe, 640.0, 1.2, dt)
		"charge":
			foe.vel *= exp(-0.5 * dt)
			if foe.t <= 0.0:
				_rest(foe, 1.0)


## Backs off a little with the ship in sight, then charges for so many seconds.
static func _line_up(f: Flight, foe: Dictionary, speed: float, seconds: float, dt: float) -> void:
	_steer(foe, (foe.pos - f.pos).normalized() * 60.0, 4.0, dt)
	foe.aim = (f.pos + f.vel * 0.4 - foe.pos).angle() if foe.t > 0.25 else foe.aim
	foe.face = foe.aim
	if foe.t <= 0.0:
		foe.do = "charge"
		foe.t = seconds
		foe.vel = Vector2.from_angle(foe.aim) * speed
		f.note("charge", foe.pos)


## Circle, bite three times, howl for mites, charge.
static func _jackal(f: Flight, foe: Dictionary, dt: float) -> void:
	var angry: float = 0.75 if foe.hp < foe.hp_max * 0.5 else 1.0
	match str(foe.do):
		"":
			_circle(f, foe, 340.0, dt)
			if foe.t <= 0.0:
				foe.n += 1
				foe.do = ["fan", "howl", "fan", "ready"][foe.n % 4]
				foe.t = 0.9 if foe.do == "ready" else 0.0
				foe["left"] = 2
				if foe.do == "ready":
					f.note("aimed", foe.pos)
		"fan":
			_circle(f, foe, 340.0, dt, 1.0)
			if foe.t <= 0.0:
				var angle: float = (f.pos - foe.pos).angle()
				for i in 5:
					f.shoot(foe, foe.pos + Vector2.from_angle(angle) * foe.r, angle + (i - 2) * 0.19, 215.0)
				f.note("foe_shoot", foe.pos)
				foe.left -= 1
				foe.t = 0.75
				if foe.left <= 0:
					_rest(foe, 2.3 * angry)
		"howl":
			for i in 2:
				f.spawn("mite", foe.pos + Vector2.from_angle(foe.face + PI + (i - 1) * 0.6) * foe.r)
			f.note("howl", foe.pos)
			_rest(foe, 1.6 * angry)
		"ready":
			_line_up(f, foe, 660.0, 1.0, dt)
		"charge":
			foe.vel *= exp(-0.7 * dt)
			if foe.t <= 0.0:
				_rest(foe, 1.4 * angry)


static func _rest(foe: Dictionary, seconds: float) -> void:
	foe.do = ""
	foe.t = seconds


## Never stands still: sweeps past, leaves embers behind, and fans its wings.
static func _moth(f: Flight, foe: Dictionary, dt: float) -> void:
	var angry: bool = foe.hp < foe.hp_max * 0.5
	match str(foe.do):
		"":
			_circle(f, foe, 300.0 + 90.0 * sin(f.time * 0.7), dt, 1.5)
			if foe.t <= 0.0:
				foe.n += 1
				foe.do = "embers" if foe.n % 2 else "wings"
				foe["left"] = 5 if foe.do == "embers" else (3 if angry else 2)
				foe.t = 0.0
		"embers":
			# Flies across the ship's way.
			_steer(foe, (f.pos + f.vel * 0.8 + Vector2.from_angle(f.time) * 260.0 - foe.pos).normalized() * 250.0, 1.6, dt)
			foe.face = rotate_toward(foe.face, foe.vel.angle(), 5.0 * dt)
			if foe.t <= 0.0:
				foe.t = 0.42
				foe.left -= 1
				f.clouds.append({"pos": foe.pos, "r": 62.0, "left": 6.5})
				f.note("ember", foe.pos)
				if foe.left <= 0:
					_rest(foe, 1.4)
		"wings":
			_circle(f, foe, 330.0, dt, 1.0)
			if foe.t <= 0.0:
				foe.t = 0.8
				foe.left -= 1
				var angle: float = (f.pos - foe.pos).angle()
				for i in 9:
					f.shoot(foe, foe.pos, angle + (i - 4) * 0.2, 175.0 + 14.0 * absf(i - 4))
				f.note("foe_shoot", foe.pos)
				if foe.left <= 0:
					foe.side = -foe.side
					_rest(foe, 1.8 if angry else 2.6)


## Slow and huge. `aim` is the middle of its armour, which turns after the ship, but slower than a ship can fly around it.
static func _warden(f: Flight, foe: Dictionary, dt: float) -> void:
	var gap: Vector2 = f.pos - foe.pos
	var angry: bool = foe.hp < foe.hp_max * 0.5
	if foe.do != "beam":
		foe.aim = rotate_toward(foe.aim, gap.angle(), (0.34 if angry else 0.26) * (0.5 if f.solo else 1.0) * dt)
	_steer(foe, gap.normalized() * (_speed(foe) if gap.length() > 420.0 else 0.0), 1.0, dt)
	foe.face = rotate_toward(foe.face, gap.angle(), 0.8 * dt)
	match str(foe.do):
		"":
			if foe.t <= 0.0:
				foe.n += 1
				foe.do = ["ring", "beam_ready", "ring", "call"][foe.n % 4]
				foe["left"] = 3 if angry else 2
				foe.t = 0.3
				if foe.do == "beam_ready":
					foe.t = 1.5
					foe["ray"] = gap.angle() - 0.7 * foe.side
					f.note("alarm", foe.pos)
		"ring":
			if foe.t <= 0.0:
				foe.left -= 1
				foe.t = 1.15
				var hole: float = gap.angle() + f.rng.randf_range(-0.9, 0.9)
				for i in 26:
					var angle := i * TAU / 26.0
					if absf(angle_difference(angle, hole)) > 0.34:
						f.shoot(foe, foe.pos + Vector2.from_angle(angle) * foe.r, angle, 185.0, 8.0)
				f.note("foe_shoot", foe.pos)
				if foe.left <= 0:
					_rest(foe, 1.8 if angry else 2.6)
		"beam_ready":
			if foe.t <= 0.0:
				foe.do = "beam"
				foe.t = 2.8
				foe["bite"] = 0.0
				f.note("beam", foe.pos)
		"beam":
			foe.ray += foe.side * (0.58 if angry else 0.5) * dt
			foe.bite -= dt
			_beam(f, foe)
			if foe.t <= 0.0:
				foe.side = -foe.side
				_rest(foe, 2.0)
		"call":
			for i in 2:
				f.spawn("gunner" if angry and i == 0 and _count(f, "gunner") < 1 else "mite", foe.pos + Vector2.from_angle(foe.aim + PI + i - 0.5) * foe.r)
			f.note("howl", foe.pos)
			_rest(foe, 2.0)


## How far the beam reaches: to a rock, to the shield or to the hull. Bites when it gets through.
static func _beam(f: Flight, foe: Dictionary) -> void:
	var way := Vector2.from_angle(foe.ray)
	var from: Vector2 = foe.pos + way * foe.r
	var reach := BEAM_LONG
	for rock: Dictionary in f.rocks:
		reach = minf(reach, _meets(from, way, rock.pos, rock.r))
	var there := _meets(from, way, f.pos, f.ring)
	if there < reach:
		var at := from + way * there
		if f.covered((at - f.pos).angle()):
			reach = there
			if foe.bite <= 0.0:
				foe.bite = 0.25
				f.note("block", at)
				f.wear(0.6)
		else:
			var hull := _meets(from, way, f.pos, f.ring * 0.62)
			if hull < reach:
				reach = hull
				if foe.bite <= 0.0:
					foe.bite = 0.5
					f.hurt(1, from + way * hull, "beam")
	foe["reach"] = reach + foe.r
	for n: int in f.crew:
		var c: Dictionary = f.crew[n]
		if c.out == "free" and Geometry2D.get_closest_point_to_segment(c.at, from, from + way * reach).distance_to(c.at) < Eva.R + 12.0:
			Eva.finish(f, n, c)


## Distance along a ray to a circle, INF if it misses.
static func _meets(from: Vector2, way: Vector2, middle: Vector2, r: float) -> float:
	var along := (middle - from).dot(way)
	var beside := absf((middle - from).cross(way))
	if along < 0.0 or beside > r:
		return INF
	return maxf(0.0, along - sqrt(r * r - beside * beside))
