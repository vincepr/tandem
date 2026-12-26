class_name SpaceView extends Node2D
## Everything outside the ship, in world pixels. Used twice: `over` false lies under the ship (rocks, pods, clouds, foes), `over` true above it
## (shots, shield, guns, sparks and all warnings).

const ALIEN := Color("b49cf0")       ## Whatever the old ones have built.
const LIT := Vector2(0, -1)

var flight: Flight
var over := false
var seen := Rect2()                 ## The part of the world on screen; nothing outside is drawn.
static var _cut: Dictionary = {}
var _now := 0.0
var _sparks: Array = []             ## {p, v, t, life, c, r}
var _rings: Array = []              ## {p, r, t, c}


func _process(dt: float) -> void:
	_now += dt
	for s: Dictionary in _sparks:
		s.t += dt
		s.p += s.v * dt
		s.v *= exp(-3.0 * dt)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	for r: Dictionary in _rings:
		r.t += dt
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r.t < 0.35)
	queue_redraw()


func burst(at: Vector2, color: Color, count: int, force: float, size := 5.0) -> void:
	if _sparks.size() > 400:
		return
	for i in count:
		_sparks.append({"p": at, "v": Vector2.from_angle(randf() * TAU) * force * randf_range(0.2, 1.0), "t": 0.0, "life": randf_range(0.2, 0.7), "c": color, "r": size * randf_range(0.5, 1.2)})


func blast(at: Vector2, r: float, color: Color) -> void:
	_rings.append({"p": at, "r": r, "t": 0.0, "c": color})


func _near(at: Vector2, r: float) -> bool:
	return seen.grow(r).has_point(at)


func _draw() -> void:
	if flight == null:
		return
	if over:
		_draw_over()
	else:
		_draw_under()


# --- Under the ship --------------------------------------------------------------------------------------------------------------------

func _draw_under() -> void:
	_edge()
	for cloud: Dictionary in flight.clouds:
		if _near(cloud.pos, cloud.r * 1.3):
			_cloud(cloud)
	if flight.gate != Vector2.INF:
		_gate(flight.gate)
	for pod: Dictionary in flight.pods:
		if not pod.home and _near(pod.pos, 240.0):
			_pod(pod)
	for rock: Dictionary in flight.rocks:
		if _near(rock.pos, rock.r * 1.3):
			_rock(rock)
	for it: Dictionary in flight.loot:
		if _near(it.pos, 20.0):
			_loot(it)
	for foe: Dictionary in flight.foes:
		if _near(foe.pos, foe.r * 2.0) and not Foes.ALL[foe.kind].has("boss"):
			_foe(foe)


func _edge() -> void:
	var size: float = flight.sector.size
	var gap := size - flight.pos.length()
	if gap > 1100.0:
		return
	var middle := flight.pos.angle()
	for i in 60:
		var a := middle + (i - 30) * 0.022 + fmod(_now * 0.004, 0.022)
		draw_arc(Vector2.ZERO, size + 60.0, a, a + 0.012, 3, Color(Look.AMBER, 0.6 * clampf(1.0 - gap / 1100.0, 0.0, 1.0)), 5.0)


func _cloud(cloud: Dictionary) -> void:
	var fade := clampf(cloud.left, 0.0, 1.0)
	for i in 9:
		var a: float = i * TAU / 9.0 + _now * 0.12 + cloud.pos.x
		var r: float = cloud.r * (0.5 + 0.06 * sin(_now * 1.7 + i * 2.0))
		Look.dot(self, cloud.pos + Vector2.from_angle(a) * cloud.r * 0.52, r, Color(0.55, 0.13, 0.12, 0.16 * fade))
	Look.dot(self, cloud.pos, cloud.r * 0.75, Color(0.85, 0.3, 0.12, 0.16 * fade))
	for i in 7:
		var x := fmod(_now * 0.35 + i * 0.37, 1.0)
		var a: float = i * 2.4 + cloud.pos.y
		Look.dot(self, cloud.pos + Vector2.from_angle(a) * cloud.r * (0.2 + 0.7 * x), 4.5 * (1.0 - x) + 1.0, Color(Look.AMBER, 0.9 * fade * (1.0 - x)))


func _gate(at: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(_now * 3.0)
	Look.dot(self, at, 118.0, Color(Look.TWO, 0.07 + 0.05 * beat))
	draw_arc(at, 118.0, 0, TAU, 64, Look.INK, 24.0, true)
	draw_arc(at, 118.0, 0, TAU, 64, Color("33506b"), 16.0, true)
	for i in 8:
		var a := i * TAU / 8.0 + _now * 0.3
		draw_arc(at, 118.0, a, a + 0.36, 8, Look.TWO, 8.0, true)
	for i in 4:
		var x := fmod(_now * 0.45 + i * 0.25, 1.0)
		draw_arc(at, 106.0 * (1.0 - x), 0, TAU, 40, Color(Look.TWO, 0.45 * x), 3.0, true)


func _pod(pod: Dictionary) -> void:
	if pod.guard == "maze":
		_maze(pod)
	elif pod.guard == "seal" and pod.by == 0:
		_seal(pod, 0)
		return
	var at: Vector2 = pod.pos + Vector2(0, sin(_now * 1.4 + pod.pos.x) * 4.0)
	var blink := fmod(_now + pod.pos.y * 0.01, 1.4) < 0.35
	Look.dot(self, at, 46.0, Color(Look.TWO, 0.05 + (0.09 if blink else 0.0)))
	Look.dot(self, at, 25.0, Look.INK)
	Look.dot(self, at, 21.5, Color("cdd8ee"))
	Look.dot(self, at + Vector2(0, 4), 18.0, Color("9fb0d0"))
	Look.dot(self, at, 12.5, Look.INK)
	Look.dot(self, at, 10.0, Color("2c5f73"))
	Look.dot(self, at + Vector2(-3, -3), 4.0, Color("8fe3f0"))
	Look.dot(self, at + Vector2(0, -25), 5.0, Look.INK)
	Look.dot(self, at + Vector2(0, -25), 3.5, Look.TWO if blink else Color("2c5f73"))
	if pod.shut > 0.0:
		for i in 7:
			var a := i * TAU / 7.0 + 0.3
			var tip: float = 36.0 + 14.0 * fmod(i * 0.61, 1.0)
			var out := Vector2.from_angle(a)
			var base := out.orthogonal() * 15.0
			draw_colored_polygon(PackedVector2Array([at + out * 6.0 + base * 1.15, at + out * (tip + 3.0), at + out * 6.0 - base * 1.15]), Look.INK)
			draw_colored_polygon(PackedVector2Array([at + out * 8.0 + base, at + out * tip, at + out * 8.0 - base]), Color("8a6fd6", 0.92) if i % 2 else Color("b49cf0", 0.92))
	elif pod.by == 0 and pod.pos.distance_to(flight.hatch()) < Eva.LINE:
		# Near enough for the line.
		draw_arc(at, 40.0 + 4.0 * sin(_now * 5.0), 0, TAU, 40, Look.TWO, 3.0, true)


## Walls that turn, and the knobs on them, which flicker.
func _maze(pod: Dictionary) -> void:
	Look.dot(self, pod.pos, Maze.size(pod.maze), Color(ALIEN, 0.07))
	for ring: Dictionary in pod.maze.rings:
		var half := Maze.half_gap(ring)
		var n := int(ring.r * 0.5)
		draw_arc(pod.pos, ring.r, ring.a + half, ring.a + TAU - half, n, Look.INK, Maze.WALL * 2.0 + 6.0, true)
		draw_arc(pod.pos, ring.r, ring.a + half, ring.a + TAU - half, n, ALIEN.darkened(0.35), Maze.WALL * 2.0, true)
		draw_arc(pod.pos, ring.r + 2.0, ring.a + half, ring.a + TAU - half, n, ALIEN, 3.0, true)
		for side: float in [-1.0, 1.0]:
			var post: Vector2 = pod.pos + Vector2.from_angle(ring.a + side * half) * ring.r
			Look.dot(self, post, 9.0, Look.INK)
			Look.dot(self, post, 6.0, Color.WHITE)
		for k: int in ring.knobs.size():
			var at := Maze.knob(pod, ring, k)
			Look.dot(self, at, Maze.KNOB + 3.0, Look.INK)
			Look.dot(self, at, Maze.KNOB, Color("f0a3e6"))
			Look.dot(self, at, Maze.KNOB * (0.45 + 0.2 * sin(_now * 8.0 + k)), Color.WHITE)


## The lock on a pod, large enough to be read from the sofa. `n` works on it, 0 = nobody.
func _seal(pod: Dictionary, n: int) -> void:
	var seal: Dictionary = pod.seal
	var tone := Look.of_player(n) if n else ALIEN
	var at: Vector2 = pod.pos
	Look.dot(self, at, 111.0, Look.INK)
	Look.dot(self, at, 106.0, Color("241a40") if seal.wrong <= 0.0 else Color("4a1626"))
	draw_arc(at, 106.0, 0, TAU, 64, Color(tone, 0.9 if n else 0.5), 4.0, true)
	if seal.kind == "rings":
		# Where the marks have to go.
		draw_line(at + Vector2(0, -18), at + Vector2(0, -102), Color(1, 1, 1, 0.22), 26.0)
		for i in Seal.RINGS:
			var r := 88.0 - i * 27.0
			var mine: bool = n > 0 and seal.pick == i
			var home := Seal.is_home(seal, i)
			draw_arc(at, r, 0, TAU, 56, Color(tone, 0.55) if mine else Color(ALIEN, 0.25), 18.0 if mine else 12.0, true)
			var turn: float = seal.seen[i] * TAU / Seal.PLACES - PI / 2
			for k in range(1, Seal.PLACES):
				Look.dot(self, at + Vector2.from_angle(turn + k * TAU / Seal.PLACES) * r, 2.5, Color(1, 1, 1, 0.35))
			var mark := at + Vector2.from_angle(turn) * r
			Look.dot(self, mark, 12.0, Look.INK)
			Look.dot(self, mark, 9.0, Color.WHITE if home else ALIEN)
			if mine:
				for side: float in [-1.0, 1.0]:
					var tip := at + Vector2(side * (r + 17.0), 0)
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 11.0, -9), tip + Vector2(-side * 11.0, 9)]), Color.WHITE)
		return
	var lit := Seal.shown(seal)
	if n and Seal.listens(seal):
		lit = seal.way
	for i in 4:
		_sign(i, at + Seal.WAYS[i] * 66.0, i == lit, tone if n and Seal.listens(seal) else Color.WHITE)
	for i in Seal.SIGNS:
		var a := (i - (Seal.SIGNS - 1) * 0.5) * 13.0
		Look.dot(self, at + Vector2(a, 0), 4.5, Color.WHITE if i < seal.done else Color(1, 1, 1, 0.22))


## The four signs of the echo lock, each with its own shape, so that they can be named aloud.
func _sign(i: int, at: Vector2, lit: bool, tone: Color) -> void:
	var c := tone if lit else ALIEN.darkened(0.3)
	Look.dot(self, at, 27.0, Color(tone, 0.35) if lit else Color(ALIEN, 0.14))
	match i:
		0:
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -16), at + Vector2(15, 11), at + Vector2(-15, 11)]), c)
		1:
			draw_arc(at, 12.0, 0, TAU, 32, c, 7.0, true)
		2:
			draw_rect(Rect2(at - Vector2(12, 12), Vector2(24, 24)), c)
		3:
			draw_line(at - Vector2(11, 11), at + Vector2(11, 11), c, 8.0, true)
			draw_line(at - Vector2(11, -11), at + Vector2(11, -11), c, 8.0, true)


func _rock(rock: Dictionary) -> void:
	if not rock.has("shape"):
		var rng := RandomNumberGenerator.new()
		rng.seed = rock.seed
		var shape := PackedVector2Array()
		var n := 9 + int(rock.r / 14.0)
		for i in n:
			shape.append(Vector2.from_angle(i * TAU / n + rock.turn) * rock.r * rng.randf_range(0.86, 1.1))
		rock["shape"] = shape
		rock["ink"] = Transform2D(0.0, Vector2.ONE * (1.0 + 4.5 / rock.r), 0.0, Vector2.ZERO) * shape
		rock["lit"] = Transform2D(0.0, Vector2.ONE * 0.82, 0.0, LIT * rock.r * 0.1) * shape
		rock["pits"] = range(3).map(func(_i: int) -> Vector3: return Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.4, 0.35), rng.randf_range(0.1, 0.2)) * rock.r)
	draw_set_transform(rock.pos)
	draw_colored_polygon(rock.ink, Look.INK)
	draw_colored_polygon(rock.shape, Color("39415f"))
	draw_colored_polygon(rock.lit, Color("515c82"))
	for pit: Vector3 in rock.pits:
		Look.dot(self, Vector2(pit.x, pit.y), pit.z, Color("434d70"))
	if rock.hp < rock.r * rock.r / 260.0 * 0.6:
		draw_polyline(PackedVector2Array([Vector2(-0.5, -0.4) * rock.r, Vector2(-0.1, 0.0) * rock.r, Vector2(0.05, -0.2) * rock.r, Vector2(0.5, 0.45) * rock.r]), Look.INK, 3.0, true)
	draw_set_transform(Vector2.ZERO)


func _loot(it: Dictionary) -> void:
	var tone := Look.AMBER if it.kind == "scrap" else Look.SHIELD
	var r := 7.0 + minf(5.0, it.n) if it.kind == "scrap" else 12.0
	Look.dot(self, it.pos, r * 1.7, Color(tone, 0.14 + 0.08 * sin(_now * 5.0 + it.t)))
	draw_set_transform(it.pos, sin(_now * 1.5 + it.t) * 0.5)
	Look.icon(self, it.kind, Vector2.ZERO, r * 1.35, Look.INK)
	Look.icon(self, it.kind, Vector2.ZERO, r, tone)
	draw_set_transform(Vector2.ZERO)


## Shape with ink around it and light from above, at the foe's place and angle. The cut shapes are kept for 64 angles per kind.
func _body(kind: String, at: Vector2, angle: float, points: Array, tone: Color) -> void:
	var step := posmod(roundi(angle * 64.0 / TAU), 64)
	var key := "%s%d" % [kind, step]
	if not _cut.has(key):
		var shape := Transform2D(step * TAU / 64.0, Vector2.ZERO) * PackedVector2Array(points)
		_cut[key] = [_grown(shape), shape, Geometry2D.intersect_polygons(shape, Transform2D(0.0, LIT * 5.0) * shape)]
	draw_set_transform(at)
	draw_colored_polygon(_cut[key][0], Look.INK)
	draw_colored_polygon(_cut[key][1], tone.darkened(0.3))
	for lit: PackedVector2Array in _cut[key][2]:
		draw_colored_polygon(lit, tone)
	draw_set_transform(Vector2.ZERO)


static func _grown(shape: PackedVector2Array) -> PackedVector2Array:
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	return Geometry2D.offset_polygon(shape, 3.5, Geometry2D.JOIN_ROUND)[0]


func _foe(foe: Dictionary) -> void:
	var tone := Color(str(Foes.ALL[foe.kind].tone))
	if foe.hurt > 0.0:
		tone = Color.WHITE
	elif foe.ion > 0.0:
		tone = tone.lerp(Look.SHIELD, 0.6)
	var at: Vector2 = foe.pos
	var r: float = foe.r
	var ahead := Vector2.from_angle(foe.face)
	match foe.kind:
		"mite":
			var flap := sin(_now * 22.0 + at.x) * 0.3
			for s: float in [-1.0, 1.0]:
				draw_line(at, at + ahead.rotated(s * (2.2 + flap)) * r * 1.7, Look.INK, 7.0, true)
				draw_line(at, at + ahead.rotated(s * (2.2 + flap)) * r * 1.6, tone.darkened(0.25), 3.5, true)
			_body(foe.kind, at, foe.face, [Vector2(r * 1.25, 0), Vector2(0, r * 0.8), Vector2(-r * 0.8, r * 0.45), Vector2(-r * 0.8, -r * 0.45), Vector2(0, -r * 0.8)], tone)
			_eye(at + ahead * r * 0.4, r * 0.3)
		"gunner":
			_body(foe.kind, at, foe.face, [Vector2(r * 0.5, r * 0.4), Vector2(r * 0.1, r * 1.15), Vector2(-r * 0.9, r * 0.9), Vector2(-r * 0.5, 0), Vector2(-r * 0.9, -r * 0.9), Vector2(r * 0.1, -r * 1.15), Vector2(r * 0.5, -r * 0.4)], tone)
			draw_line(at, at + ahead * r * 1.35, Look.INK, 13.0)
			draw_line(at, at + ahead * r * 1.25, tone.darkened(0.45), 7.0)
			_eye(at, r * 0.36)
		"lancer":
			_body(foe.kind, at, foe.face, [Vector2(r * 1.9, 0), Vector2(0, r * 0.45), Vector2(-r * 0.4, r * 1.1), Vector2(-r, r * 0.9), Vector2(-r * 0.6, 0), Vector2(-r, -r * 0.9), Vector2(-r * 0.4, -r * 1.1), Vector2(0, -r * 0.45)], tone)
			_eye(at, r * 0.3)
		"mine":
			var fuse: bool = foe.do == "fuse"
			for i in 8:
				var spike := Vector2.from_angle(foe.face + i * TAU / 8.0)
				draw_line(at, at + spike * r * 1.55, Look.INK, 8.0, true)
				draw_line(at, at + spike * r * 1.45, tone.darkened(0.3), 4.0, true)
			Look.dot(self, at, r + 3.5, Look.INK)
			Look.dot(self, at, r, tone.darkened(0.35))
			Look.dot(self, at + LIT * 3.0, r * 0.75, tone.darkened(0.1))
			Look.dot(self, at, r * 0.4, Look.RED if fmod(_now, 0.16 if fuse else 1.0) < 0.08 or (not fuse and fmod(_now, 1.0) < 0.2) else Look.INK)
		"rammer":
			if foe.do in ["ready", "charge"]:
				flame(self, at - ahead * r * 1.1, r * (1.3 if foe.do == "charge" else 0.7), at.x, _now)
			_body(foe.kind, at, foe.face, [Vector2(r * 1.5, r * 0.55), Vector2(r * 0.7, r * 0.95), Vector2(-r * 1.1, r * 0.6), Vector2(-r * 0.7, 0), Vector2(-r * 1.1, -r * 0.6), Vector2(r * 0.7, -r * 0.95), Vector2(r * 1.5, -r * 0.55)], tone)
			draw_line(at + ahead * r * 1.45 - ahead.orthogonal() * r * 0.8, at + ahead * r * 1.45 + ahead.orthogonal() * r * 0.8, Look.INK, 13.0)
			draw_line(at + ahead * r * 1.45 - ahead.orthogonal() * r * 0.7, at + ahead * r * 1.45 + ahead.orthogonal() * r * 0.7, Look.RED, 7.0)
			_eye(at + ahead * r * 0.3, r * 0.3)
		"nest":
			_body(foe.kind, at, foe.face, range(11).map(func(i: int) -> Vector2: return Vector2.from_angle(i * TAU / 11.0) * r * (1.08 if i % 2 else 0.86)), tone)
			for i in 4:
				var hole := at + Vector2.from_angle(foe.face * 3.0 + i * TAU / 4.0) * r * 0.5
				Look.dot(self, hole, r * 0.21, Look.INK)
				Look.dot(self, hole, r * 0.09, Color("ff8a5c"))
	if foe.burn > 0.0:
		flame(self, at + Vector2(0, r * 0.4), r * 0.8, at.x, _now)
	if foe.asleep:
		Look.write(self, "z", at + Vector2(r, -r - 6.0 - 4.0 * sin(_now * 2.0)), 18, Color(Look.DIM, 0.8))
	elif foe.hp < foe.hp_max and foe.hp_max > 5.0:
		var bar := Rect2(at + Vector2(-r, -r - 14.0), Vector2(r * 2.0, 5.0))
		draw_rect(bar.grow(2.0), Look.INK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * maxf(0.0, foe.hp / foe.hp_max), 5.0)), Look.RED)


func _eye(at: Vector2, r: float) -> void:
	Look.dot(self, at, r + 1.5, Look.INK)
	Look.dot(self, at, r, Color("fff1b8"))


static func flame(on: CanvasItem, at: Vector2, h: float, seed_: float, now: float) -> void:
	for layer: Array in [[1.0, Look.RED], [0.66, Look.AMBER], [0.33, Color("fff1b8")]]:
		var s: float = h * layer[0]
		var lean := sin(now * 9.0 + seed_) * 0.18 * s
		var tall := s * (1.5 + 0.25 * sin(now * 13.0 + seed_ * 2.0))
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.42, -s * 0.2), at + Vector2(-s * 0.3, -s * 0.7), at + Vector2(lean, -tall), at + Vector2(s * 0.32, -s * 0.65),
			at + Vector2(s * 0.42, -s * 0.2), at + Vector2(s * 0.2, s * 0.05), at + Vector2(-s * 0.2, s * 0.05)]), layer[1])


# --- Above the ship --------------------------------------------------------------------------------------------------------------------

func _draw_over() -> void:
	_warnings()
	for slot: String in flight.guns:
		_gun(slot)
	_shield()
	_hatch()
	for n: int in flight.crew:
		if not flight.crew[n].seal.is_empty():
			_seal(flight.crew[n].seal, n)
	for n: int in flight.crew:
		if flight.crew[n].out:
			_outside(n, flight.crew[n])
	for beam: Dictionary in flight.beams:
		var x: float = beam.t / 0.22
		draw_line(beam.from, beam.to, Color(Look.AMBER, 0.6 * x), beam.wide * 2.2 * x, true)
		draw_line(beam.from, beam.to, Color(1, 1, 1, x), beam.wide * 0.9 * x, true)
	for s: Dictionary in flight.shots:
		if _near(s.pos, 30.0):
			_shot(s)
	for s: Dictionary in _sparks:
		Look.dot(self, s.p, s.r * (1.0 - s.t / s.life), s.c)
	for r: Dictionary in _rings:
		var x: float = r.t / 0.35
		Look.dot(self, r.p, r.r * (0.4 + 0.6 * x), Color(r.c, 0.35 * (1.0 - x)))
		draw_arc(r.p, r.r * (0.4 + 0.6 * sqrt(x)), 0, TAU, 36, Color(1, 1, 1, 0.9 * (1.0 - x)), 7.0 * (1.0 - x) + 1.0, true)


func _shot(s: Dictionary) -> void:
	var way: Vector2 = s.vel.normalized()
	if s.ours:
		var tone: Color = {"pulse": Color("ffe08a"), "needle": Look.SHIELD, "mortar": Color("ff9b4d")}.get(s.gun, Look.AMBER)
		draw_line(s.pos - way * s.r * 3.4, s.pos, Color(tone, 0.55), s.r * 1.5, true)
		Look.dot(self, s.pos, s.r + 2.0, Look.INK)
		Look.dot(self, s.pos, s.r, tone)
		Look.dot(self, s.pos, s.r * 0.5, Color.WHITE)
		return
	if s.dmg > 1:
		draw_line(s.pos - way * 60.0, s.pos, Color(Look.RED, 0.6), 9.0, true)
	Look.dot(self, s.pos, s.r + 5.0, Color(Look.RED, 0.28))
	Look.dot(self, s.pos, s.r + 2.0, Look.INK)
	Look.dot(self, s.pos, s.r, Look.RED)
	Look.dot(self, s.pos, s.r * 0.55, Color("ffd9d0"))


## What is about to happen, always in amber, red when it can no longer be changed.
func _warnings() -> void:
	for foe: Dictionary in flight.foes:
		match str(foe.do):
			"aim":
				var set_ := bool(foe.t < 0.4)
				draw_line(foe.pos, foe.pos + Vector2.from_angle(foe.aim) * 1100.0, Color(Look.RED if set_ else Look.AMBER, 0.85 if set_ else 0.4), 4.0 if set_ else 2.0, true)
			"ready":
				draw_line(foe.pos, foe.pos + Vector2.from_angle(foe.aim) * 640.0, Color(Look.AMBER, 0.3 + 0.3 * sin(_now * 30.0)), foe.r + 2.0)
			"fuse":
				draw_arc(foe.pos, foe.r + 90.0 * clampf(foe.t / 0.9, 0.0, 1.0), 0, TAU, 32, Look.AMBER, 3.0, true)
			"beam_ready":
				var way := Vector2.from_angle(foe.ray)
				var turn: Vector2 = Vector2.from_angle(foe.ray + foe.side * 0.25)
				draw_line(foe.pos + way * foe.r, foe.pos + way * 1300.0, Color(Look.AMBER, 0.35 + 0.35 * sin(_now * 24.0)), 5.0, true)
				draw_line(foe.pos + way * 260.0, foe.pos + turn * 250.0, Color(Look.AMBER, 0.8), 4.0, true)
			"beam":
				var way := Vector2.from_angle(foe.ray)
				var end: Vector2 = foe.pos + way * foe.get("reach", 1000.0)
				var beat := 1.0 + 0.15 * sin(_now * 50.0)
				draw_line(foe.pos + way * foe.r, end, Color(Look.RED, 0.45), 34.0 * beat, true)
				draw_line(foe.pos + way * foe.r, end, Look.RED, 20.0 * beat, true)
				draw_line(foe.pos + way * foe.r, end, Color("ffe6dc"), 8.0 * beat, true)
				burst(end, Look.AMBER, 1, 220.0, 5.0)
		if foe.kind == "warden":
			var half := FoeMind.ARMOUR * 0.5
			draw_arc(foe.pos, foe.r + 20.0, foe.aim - half, foe.aim + half, 40, Look.INK, 21.0, true)
			draw_arc(foe.pos, foe.r + 20.0, foe.aim - half, foe.aim + half, 40, Color("8fa3cf"), 14.0, true)
			draw_arc(foe.pos, foe.r + 23.0, foe.aim - half, foe.aim + half, 40, Color("d5e0f7"), 3.0, true)
		if Foes.ALL[foe.kind].has("boss") and foe.burn > 0.0:
			flame(self, foe.pos, 26.0, 1.0, _now)


func _gun(slot: String) -> void:
	var gun: Dictionary = flight.guns[slot]
	var at := flight.gun_at(slot)
	Look.dot(self, at, 15.0, Look.INK)
	Look.dot(self, at, 12.0, Color("5b678f"))
	if gun.id == "":
		return
	var way := Vector2.from_angle(gun.angle)
	var who := flight.at_station(slot)
	var tone := Color("aab6d8")
	if who:
		tone = Look.of_player(who)
		var reach: float = Items.WEAPONS[gun.id].reach
		for i in 9:
			var x := 50.0 + i * (reach - 60.0) / 9.0
			Look.dot(self, at + way * x, 2.6, Color(tone, 0.7 * (1.0 - i / 11.0)))
		# The ends of its arc.
		if gun.arc < PI - 0.01:
			for s: float in [-1.0, 1.0]:
				var end := Vector2.from_angle(gun.face + s * gun.arc)
				draw_line(at + end * 24.0, at + end * 46.0, Color(tone, 0.45), 2.0, true)
	elif flight.stations[slot].broken > 0.0:
		tone = Look.RED
	var kick: float = clampf(gun.wait / Items.WEAPONS[gun.id].every, 0.0, 1.0) * 6.0
	var thick := 12.0 if Items.WEAPONS[gun.id].size == "heavy" else 8.0
	draw_line(at, at + way * (34.0 - kick), Look.INK, thick + 5.0)
	draw_line(at, at + way * (32.0 - kick), tone, thick)
	Look.dot(self, at, 9.0, tone.darkened(0.25))
	var fresh: float = flight.stations[slot].fresh
	if fresh > 0.0:
		# Just mended: nothing can break it. The ring runs out, and blinks in the last second.
		Look.dot(self, at, 27.0, Color(Look.SHIELD, 0.2))
		if fresh > 1.0 or fmod(_now, 0.3) < 0.18:
			draw_arc(at, 27.0, -PI / 2, -PI / 2 + TAU * fresh / Flight.FRESH, 32, Look.SHIELD, 4.0, true)
	if gun.boost > 0.0:
		var full: float = 1.0 - gun.boost / Items.WEAPONS[gun.id].special.time
		Look.dot(self, at + way * 36.0, 10.0 + 22.0 * full, Color(Look.AMBER, 0.35))
		draw_arc(at, 20.0, 0, TAU, 24, Look.AMBER, 3.0, true)
	if gun.charge > 0.0:
		Look.dot(self, at + way * 38.0, 4.0 + 12.0 * gun.charge, Color(Look.AMBER, 0.5))
		Look.dot(self, at + way * 38.0, 2.0 + 7.0 * gun.charge, Color.WHITE)


## The airlock from outside. It blinks while somebody is out there.
func _hatch() -> void:
	var at := flight.hatch()
	var side := flight.hatch_way.orthogonal()
	var busy := flight.anybody_outside()
	draw_line(at - side * 17.0, at + side * 17.0, Look.INK, 15.0)
	draw_line(at - side * 13.0, at + side * 13.0, Look.TWO if busy and fmod(_now, 0.8) < 0.45 else Color("aab6d8"), 8.0)
	if busy:
		draw_arc(at, Eva.HATCH, 0, TAU, 40, Color(Look.TWO, 0.25), 2.0, true)


## Somebody on the line: slack while there is some left, tight when it ends or pulls.
func _outside(n: int, c: Dictionary) -> void:
	var tone := Look.of_player(n)
	var from := flight.hatch()
	var gap: Vector2 = c.at - from
	var slack: float = 0.0 if c.out == "reel" else clampf(1.0 - gap.length() / Eva.LINE, 0.0, 1.0)
	var bow := gap.orthogonal().normalized() * slack * 70.0 * sin(_now * 0.9 + n)
	var rope := PackedVector2Array()
	for i in 17:
		var x := i / 16.0
		rope.append(from + gap * x + bow * sin(x * PI) + gap.orthogonal().normalized() * slack * 9.0 * sin(x * 14.0 + _now * 2.0))
	draw_polyline(rope, Look.INK, 7.0, true)
	draw_polyline(rope, tone.lightened(0.25), 3.0, true)
	var air: float = clampf(c.air / Eva.AIR, 0.0, 1.0)
	if c.out == "free":
		var stick: Vector2 = flight.hands[n].stick
		if stick.length() > 0.1 and c.stun <= 0.0 and randf() < 0.5:
			_sparks.append({"p": c.at - stick.normalized() * 16.0, "v": c.drift - stick * 130.0, "t": 0.0, "life": 0.35, "c": Color(1, 1, 1, 0.8), "r": 4.5})
		draw_arc(c.at, 27.0, 0, TAU, 32, Color(Look.INK, 0.8), 7.0, true)
		draw_arc(c.at, 27.0, -PI / 2, -PI / 2 + TAU * air, 32, Color.WHITE if c.air > Eva.LOW else (Look.RED if fmod(_now, 0.4) < 0.25 else Look.INK), 4.0, true)
	Look.dot(self, c.at, 18.0, Color(0.75, 0.9, 1.0, 0.22))
	Stage.person(self, c.at, c.face + (sin(_now * 40.0) * 0.4 if c.stun > 0.0 else 0.0), tone, _now * 2.0 if c.out == "reel" else 0.4, 0.8)
	if c.stun > 0.0 or c.out == "reel":
		Stage.stars(self, c.at, _now, 22.0)


func _shield() -> void:
	var r := flight.ring
	var at := flight.pos
	if flight.stations.shield.broken > 0.0:
		for i in 12:
			if fmod(_now * 3.0 + i * 0.37, 1.0) < 0.12:
				draw_arc(at, r, i * TAU / 12.0, i * TAU / 12.0 + 0.3, 6, Color(Look.RED, 0.6), 3.0, true)
		return
	draw_arc(at, r, 0, TAU, 72, Color(Look.SHIELD, 0.13), 2.0, true)
	var half: float = flight.shield_wide() * 0.5
	if flight.shield.boost > 0.0:
		half = PI
		Look.dot(self, at, r, Color(Look.SHIELD, 0.13 if flight.shield.boost > 0.6 or fmod(_now, 0.2) < 0.1 else 0.04))
	var who := flight.at_station("shield")
	var a: float = flight.shield.angle
	if flight.cell.coming > 0.0:
		# It grows back in the background.
		var soon: float = flight.shield.arc * 0.5 * (1.0 - flight.cell.coming / flight.cell_wait())
		for side: float in flight.shield_sides():
			draw_arc(at, r, side - soon, side + soon, 48, Color(Look.SHIELD, 0.3 + 0.15 * sin(_now * 12.0)), 5.0, true)
	if half <= 0.0:
		if who:
			Look.dot(self, at + Vector2.from_angle(a) * (r + 14.0), 5.0, Look.of_player(who))
		return
	for side: float in flight.shield_sides():
		draw_arc(at, r, side - half, side + half, 48, Color(Look.SHIELD, 0.22), 26.0, true)
		draw_arc(at, r, side - half, side + half, 48, Look.SHIELD, 9.0, true)
		draw_arc(at, r + 2.0, side - half, side + half, 48, Color.WHITE, 2.5, true)
	if who:
		Look.dot(self, at + Vector2.from_angle(a) * (r + 14.0), 5.0, Look.of_player(who))
