class_name Maze
## Old walls around a pod (`pod.guard` "maze"): rings that turn, each with one gap, and knobs that throw people back. Static functions on `pod.maze`.
## Only a person fits through. Ship and rocks stay outside, shots of foes end at the walls, foes do not care. It falls apart when somebody touches the pod.
##
## `rings` from the outside in: {r, a (where the gap is), w (how fast it turns), knobs (angles, measured from the gap)}.

const INNER := 75.0              ## Radius of the innermost ring.
const STEP := 62.0               ## From ring to ring.
const WALL := 5.0                ## Half as thick as a wall.
const GAP := 70.0                ## Width of a gap in pixels.
const KNOB := 9.0
const KICK := 230.0


static func make(rng: RandomNumberGenerator, count := 0) -> Dictionary:
	if count == 0:
		count = rng.randi_range(2, 3)
	var rings := []
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for i in range(count - 1, -1, -1):
		side = -side
		var ring := {"r": INNER + i * STEP, "a": rng.randf() * TAU, "w": side * rng.randf_range(0.25, 0.45), "knobs": []}
		if i > 0:
			for k in i + 1:
				ring.knobs.append(lerpf(0.8, TAU - 0.8, (k + rng.randf_range(0.3, 0.7)) / (i + 1.0)))
		rings.append(ring)
	return {"rings": rings}


static func size(maze: Dictionary) -> float:
	return maze.rings[0].r + WALL


static func half_gap(ring: Dictionary) -> float:
	return GAP * 0.5 / ring.r


static func knob(pod: Dictionary, ring: Dictionary, k: int) -> Vector2:
	return pod.pos + Vector2.from_angle(ring.a + ring.knobs[k]) * (ring.r - WALL - KNOB)


static func tick(f: Flight, pod: Dictionary, dt: float) -> void:
	for ring: Dictionary in pod.maze.rings:
		ring.a = wrapf(ring.a + ring.w * dt, -PI, PI)
	var wide := size(pod.maze)
	var gap: Vector2 = pod.pos - f.pos
	if gap.length() < wide + f.ring * 1.5:
		var deep: float = wide - float(f.hull_gap(pod.pos)[0])
		if deep > 0.0:
			var out := gap.normalized() if gap.length() > 1.0 else Vector2.RIGHT
			var into := f.vel.dot(out)
			f.pos -= out * minf(deep, 400.0 * dt + maxf(0.0, into) * dt)
			if into > 0.0:
				f.vel -= out * into * 1.4
				if into > 60.0:
					f.note("bump", f.pos + out * f.ring)
	for rock: Dictionary in f.rocks:
		var off: Vector2 = rock.pos - pod.pos
		if off.length() < wide + rock.r:
			rock.pos = pod.pos + off.normalized() * (wide + rock.r)
			rock.vel -= off.normalized() * minf(0.0, rock.vel.dot(off.normalized())) * 1.5


## Is there a wall at that place?
static func wall_at(pod: Dictionary, at: Vector2, r: float) -> bool:
	var off: Vector2 = at - pod.pos
	var far := off.length()
	return pod.maze.rings.any(func(ring: Dictionary) -> bool:
		return absf(far - ring.r) < r + WALL and absf(angle_difference(ring.a, off.angle())) > half_gap(ring))


## Keeps somebody (`c.at`, `c.drift`) out of the walls.
static func bump(f: Flight, n: int, c: Dictionary, pod: Dictionary) -> void:
	for ring: Dictionary in pod.maze.rings:
		var off: Vector2 = c.at - pod.pos
		var far := off.length()
		if absf(far - ring.r) < Eva.R + WALL:
			var aside := angle_difference(ring.a, off.angle())
			var half := half_gap(ring)
			if absf(aside) < half:
				# In the gap: its edges take one along.
				var room: float = half - Eva.R * 0.9 / ring.r
				if absf(aside) > room:
					c.at = pod.pos + Vector2.from_angle(ring.a + clampf(aside, -room, room)) * far
			else:
				var out := off.normalized() * (1.0 if far > ring.r else -1.0)
				c.at = pod.pos + off.normalized() * (ring.r + (Eva.R + WALL) * (1.0 if far > ring.r else -1.0))
				c.drift -= out * minf(0.0, c.drift.dot(out)) * 1.4
		for k: int in ring.knobs.size():
			var at := knob(pod, ring, k)
			var gap: Vector2 = c.at - at
			if gap.length() < KNOB + Eva.R:
				var out := gap.normalized()
				c.at = at + out * (KNOB + Eva.R)
				if c.drift.dot(out) < KICK * 0.5:
					c.drift += out * (KICK - c.drift.dot(out))
					f.note("bounce", at, {"n": n})


## The way in for somebody at `at`, for `FlightBot`.
static func way(pod: Dictionary, at: Vector2) -> Vector2:
	var off: Vector2 = at - pod.pos
	var far := off.length()
	for ring: Dictionary in pod.maze.rings:
		if ring.r - Eva.R - WALL - 2.0 > far:
			continue
		var aside := angle_difference(off.angle(), ring.a)
		if absf(aside) < half_gap(ring) * 0.55:
			return -off.normalized()
		# Along the wall to the gap.
		var along := off.normalized().orthogonal() * -signf(aside)
		return (along + off.normalized() * clampf((ring.r + 24.0 - far) / 15.0, -1.0, 1.0)).limit_length(1.0)
	return -off.normalized()
