class_name Stage extends Node2D
## Everything that moves in a fight: crew, consoles, fires, shots, sparks. Redrawn every frame from `Game.fight`.
## The screen around it (`BattleScreen`) sets `ours`, `foe`, the crew positions and what is being aimed at.

var ours: ShipArt
var foe: ShipArt
var spots: Dictionary = {}          ## player -> position in tiles, as shown (smoothed)
var faces: Dictionary = {}          ## player -> angle
var steps: Dictionary = {}          ## player -> way walked, for the feet
var aiming := false
var marked := ""                    ## Room that keys or gamepad aim at.
var goal := Vector2.INF             ## Where a tap sends me.

var _sparks: Array = []             ## {p, v, t, life, c, r}
var _words: Array = []              ## {p, t, say, c}
var _now := 0.0


func _process(dt: float) -> void:
	_now += dt
	for s: Dictionary in _sparks:
		s.t += dt
		s.p += s.v * dt
		s.v *= exp(-3.0 * dt)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.t < s.life)
	for w: Dictionary in _words:
		w.t += dt
	_words = _words.filter(func(w: Dictionary) -> bool: return w.t < 1.3)
	queue_redraw()


func burst(at: Vector2, color: Color, count: int, force: float, size := 5.0) -> void:
	for i in count:
		_sparks.append({"p": at, "v": Vector2.from_angle(randf() * TAU) * force * randf_range(0.2, 1.0), "t": 0.0, "life": randf_range(0.25, 0.8), "c": color, "r": size * randf_range(0.5, 1.2)})


func say(at: Vector2, text: String, color: Color) -> void:
	_words.append({"p": at, "t": 0.0, "say": text, "c": color})


func room_point(art: ShipArt, room: String) -> Vector2:
	return art.at(art.lay.room_centre(room)) if art.lay.rooms.has(room) else art.position + art.middle()


func _draw() -> void:
	var f: Dictionary = Game.fight
	if f.is_empty() or ours == null or foe == null:
		return
	_engine_flames(f)
	_rooms(f)
	_consoles(f)
	_foe_rooms(f)
	_crew(f)
	_shields(ours, f.layers, f.layer_p if f.layers < f.layers_max else 0.0, f.dodge > 0.0)
	_shields(foe, f.them.layers, 0.0, f.dodging)
	_shots(f)
	for s: Dictionary in _sparks:
		var fade: float = 1.0 - s.t / s.life
		draw_circle(s.p, s.r * fade, s.c)
	for w: Dictionary in _words:
		var c: Color = w.c
		c.a = clampf(2.6 - w.t * 2.0, 0.0, 1.0)
		var p: Vector2 = w.p - Vector2(0, w.t * 34.0)
		Look.write(self, w.say, p + Vector2(2, 2), 24, Color(Look.INK, c.a))
		Look.write(self, w.say, p, 24, c)


func _engine_flames(f: Dictionary) -> void:
	for side: Array in [[ours, -1.0, f.dodge > 0.0], [foe, 1.0, f.dodging]]:
		var art: ShipArt = side[0]
		var letter := "E"
		var push := 1.9 if side[2] else 1.0
		var edge := Vector2.INF
		for t: Vector2i in art.lay.rooms[letter]:
			var p := ShipLayout.centre(t)
			if edge == Vector2.INF or p.x * side[1] > edge.x * side[1]:
				edge = p
		for t: Vector2i in art.lay.rooms[letter]:
			if not is_equal_approx(ShipLayout.centre(t).x, edge.x):
				continue
			var from: Vector2 = art.at(ShipLayout.centre(t) + Vector2(0.85 * side[1], 0))
			var length: float = art.px * (0.55 + 0.12 * sin(_now * 23.0 + t.y * 2.0)) * push
			for layer: Array in [[1.0, Look.AMBER], [0.55, Color.WHITE]]:
				var w: float = art.px * 0.2 * layer[0]
				draw_colored_polygon(PackedVector2Array([from + Vector2(0, -w), from + Vector2(length * layer[0] * side[1], 0), from + Vector2(0, w)]), layer[1])


func _rooms(f: Dictionary) -> void:
	var taken: Array = ours.lay.stations.values()
	for letter: String in ours.lay.rooms:
		var first: Vector2i = ours.lay.rooms[letter][0]
		for t: Vector2i in ours.lay.rooms[letter]:
			# Lowest row first, then left, but rather not under a console.
			var better := Vector3(float(t not in taken), t.y, -t.x) > Vector3(float(first not in taken), first.y, -first.x)
			if better:
				first = t
		Look.write(self, ours.lay.room_name(letter), ours.at(Vector2(first) + Vector2(0.12, 0.8)), int(ours.px * 0.2), Color(Look.TEXT, 0.55), 1, Look.body)
	for room: String in f.breaches:
		var at := room_point(ours, room)
		var r := ours.px * 0.55
		var hole := PackedVector2Array()
		for i in 14:
			hole.append(at + Vector2.from_angle(i * TAU / 14.0) * r * (1.0 if i % 2 == 0 else 0.55 + 0.1 * sin(i * 5.0)))
		draw_colored_polygon(hole, Look.SPACE)
		hole.append(hole[0])
		draw_polyline(hole, Look.SHIELD, 3.0, true)
		for i in 3:
			var turn := fmod(_now * 0.8 + i / 3.0, 1.0)
			draw_arc(at, r * (2.2 - 1.6 * turn), turn * 5.0 + i, turn * 5.0 + i + 1.1, 8, Color(Look.TEXT, 0.35 * turn), 2.0)
	for room: String in f.fires:
		var tiles: Array = ours.lay.rooms[room]
		var heat: float = f.fires[room] / 100.0
		for rect: Rect2 in ours.room_rects(room):
			draw_rect(rect, Color(Look.RED, 0.1 + 0.16 * heat))
		for i in tiles.size():
			var here := clampf(heat * tiles.size() * 1.15 + 0.6 - (i * 7 % tiles.size()), 0.0, 1.0)
			if here > 0.05:
				_flame(ours.at(ShipLayout.centre(tiles[i]) + Vector2(0.12 * sin(i * 3.0), 0.3)), ours.px * (0.25 + 0.4 * here), i * 1.7)
	for gun: Dictionary in f.them.guns:
		if gun.target == "":
			continue
		var beat := 0.5 + 0.5 * sin(_now * (6.0 + 8.0 * clampf(1.0 - gun.left / 4.0, 0.0, 1.0)))
		if gun.target == "all":
			for shape: PackedVector2Array in ours.hulls:
				var ring := Transform2D(0.0, ours.position) * shape
				ring.append(ring[0])
				draw_polyline(ring, Color(Look.AMBER, 0.35 + 0.6 * beat), 5.0, true)
			continue
		for rect: Rect2 in ours.room_rects(gun.target):
			draw_rect(rect, Color(Look.AMBER, 0.08 + 0.14 * beat))
		var at := room_point(ours, gun.target)
		var r := ours.px * 0.42
		draw_arc(at, r, 0, TAU, 32, Color(Look.INK, 0.7), 7.0, true)
		draw_arc(at, r, -PI / 2, -PI / 2 + TAU * clampf(gun.left / 6.0, 0.0, 1.0), 32, Look.AMBER, 4.0, true)
		Look.write(self, str(maxi(1, ceili(gun.left))), at, int(ours.px * 0.42), Look.AMBER)


func _flame(at: Vector2, h: float, seed_: float) -> void:
	for layer: Array in [[1.0, Look.RED], [0.66, Look.AMBER], [0.33, Color("fff1b8")]]:
		var s: float = h * layer[0]
		var lean := sin(_now * 9.0 + seed_) * 0.18 * s
		var tall := s * (1.5 + 0.25 * sin(_now * 13.0 + seed_ * 2.0))
		draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.42, -s * 0.2), at + Vector2(-s * 0.3, -s * 0.7), at + Vector2(lean, -tall), at + Vector2(s * 0.32, -s * 0.65),
			at + Vector2(s * 0.42, -s * 0.2), at + Vector2(s * 0.2, s * 0.05), at + Vector2(-s * 0.2, s * 0.05)]), layer[1])


func _consoles(f: Dictionary) -> void:
	var fit: Dictionary = Game.view.ship.fit
	var mine := ours.lay.station_at(spots.get(Game.me, Vector2(-9, -9)))
	for station: String in ours.lay.stations:
		var at := ours.at(ShipLayout.centre(ours.lay.stations[station]))
		var r := ours.px * 0.3
		var pic: String = station
		var tone := Look.DIM
		var ring := 0.0
		if station.begins_with("w") or station.begins_with("a"):
			pic = fit.get(station, "empty")
			tone = Look.DIM if pic != "empty" else Color(Look.DIM, 0.35)
		elif station in ["v0", "v1"]:
			pic = "valve"
			tone = Color(Look.DIM, 0.55)
			if f.surge:
				tone = Look.AMBER if fmod(_now, 0.5) < 0.3 else Color.WHITE
				ring = f.surge.p
		if f.mounts.has(station):
			var m: Dictionary = f.mounts[station]
			var steps_n: int = Items.WEAPONS[m.id].steps.size()
			tone = Look.AMBER if m.ready else Look.TEXT
			ring = 1.0 if m.ready else (m.step + clampf(m.p, 0.0, 1.0)) / steps_n
		elif station == "engine":
			ring = (f.spool + f.spool_p) / f.spool_max
			tone = Look.TEXT
		elif station == "helm":
			tone = Look.AMBER if f.spool > 0 else Look.DIM
		elif station == "shields":
			tone = Look.SHIELD
			ring = f.layer_p
		elif station in ["shell", "foam", "patch", "gunnery", "reactor"]:
			tone = Look.TEXT
		var system: Dictionary = f.systems.get(station, {})
		var plate := Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)
		var line := Look.of_player(Game.me) if station == mine else Color(0, 0, 0, 0.55)
		if system and system.hp <= 0:
			tone = Look.RED
			Look.box(self, plate, Color("3a1420"), line, 2, 7)
			if fmod(_now * 1.7 + at.x, 1.0) < 0.12:
				burst(at, Look.AMBER, 1, 90.0, 3.0)
		else:
			Look.box(self, plate, Color("171c30"), line, 2, 7)
		Look.icon(self, pic, at, r * 0.62, tone)
		if ring > 0.01:
			draw_arc(at, r * 1.22, -PI / 2, -PI / 2 + TAU * minf(ring, 1.0), 28, Look.AMBER if ring >= 1.0 else Look.TEXT, 3.0, true)
		if system and system.hp == 1:
			draw_polyline(PackedVector2Array([at + Vector2(r, -r), at + Vector2(r * 0.45, -r * 0.3), at + Vector2(r * 0.75, 0), at + Vector2(r * 0.3, r * 0.6)]), Look.RED, 2.5, true)


func _foe_rooms(f: Dictionary) -> void:
	var beat := 0.5 + 0.5 * sin(_now * 6.0)
	for letter: String in foe.lay.rooms:
		var state: Dictionary = f.them.rooms[letter]
		var at := room_point(foe, letter)
		var system: String = foe.lay.data.systems.get(letter, "")
		for rect: Rect2 in foe.room_rects(letter):
			if state.hp <= 0:
				draw_rect(rect, Color(Look.RED, 0.28))
			if state.ion > 0.0:
				draw_rect(rect, Color(Look.SHIELD, 0.2 + 0.15 * beat))
			if aiming:
				draw_rect(rect.grow(-1.0), Color(Look.AMBER, 0.5 if letter == marked else (0.1 + 0.16 * beat if marked == "" else 0.08)))
		if state.burn > 0.0:
			_flame(at + Vector2(foe.px * 0.4, foe.px * 0.3), foe.px * 0.5, at.x)
		if system:
			Look.icon(self, system, at, foe.px * 0.3, Look.RED if state.hp <= 0 else (Look.AMBER if state.hp == 1 else Look.TEXT))
		if aiming:
			draw_arc(at, foe.px * 0.5, _now, _now + TAU * 0.8, 24, Look.AMBER, 2.5, true)


func _crew(f: Dictionary) -> void:
	if goal != Vector2.INF:
		draw_arc(ours.at(goal), 9.0 + 2.0 * sin(_now * 8.0), 0, TAU, 20, Color(Look.of_player(Game.me), 0.8), 2.5, true)
	for n: int in f.crew:
		var c: Dictionary = f.crew[n]
		if not spots.has(n):
			continue
		var at := ours.at(spots[n])
		var k := ours.px / 60.0
		var tone := Look.of_player(n)
		if c.down:
			draw_arc(at, 24.0 * k, 0, TAU, 24, Color(Look.RED, 0.4 + 0.5 * absf(sin(_now * 4.0))), 3.0, true)
			person(self, at, 0.4, tone.darkened(0.35), 0.0, k, "", true)
			if c.lift > 0.0:
				draw_arc(at, 24.0 * k, -PI / 2, -PI / 2 + TAU * c.lift, 24, Color.WHITE, 5.0, true)
			continue
		person(self, at, faces.get(n, 0.0), tone, steps.get(n, 0.0), k, c.item)
		if c.hp < 99.5:
			var bar := Rect2(at + Vector2(-17, -31) * k, Vector2(34, 6) * k)
			draw_rect(bar.grow(2.0), Look.INK)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * c.hp / 100.0, bar.size.y)), Look.RED if c.hp < 35.0 else tone)


## One of the crew from above: boots, shoulders, round helmet with a visor that shows the way they look.
static func person(on: CanvasItem, at: Vector2, face: float, tone: Color, walked: float, k: float, item := "", lying := false) -> void:
	var ahead := Vector2.from_angle(face)
	var side := ahead.orthogonal()
	var swing := sin(walked * 5.5)
	on.draw_circle(at + Vector2(0, 5) * k, 17.0 * k, Color(0, 0, 0, 0.28))
	for s: float in [-1.0, 1.0]:
		var foot := at + side * s * 7.0 * k + ahead * swing * s * 8.0 * k
		if lying:
			foot = at + side * s * 9.0 * k - ahead * 20.0 * k
		on.draw_circle(foot, 6.5 * k, Look.INK)
		on.draw_circle(foot, 4.2 * k, tone.darkened(0.55))
		var hand := at + side * s * 15.0 * k + ahead * (4.0 - swing * s * 6.0) * k
		if item != "":
			hand = at + side * s * 9.0 * k + ahead * 14.0 * k
		on.draw_circle(hand, 6.0 * k, Look.INK)
		on.draw_circle(hand, 3.8 * k, tone.darkened(0.2))
	on.draw_line(at - side * 10.0 * k, at + side * 10.0 * k, Look.INK, 21.0 * k)
	on.draw_circle(at - side * 10.0 * k, 10.5 * k, Look.INK)
	on.draw_circle(at + side * 10.0 * k, 10.5 * k, Look.INK)
	on.draw_line(at - side * 10.0 * k, at + side * 10.0 * k, tone.darkened(0.3), 15.0 * k)
	on.draw_circle(at - side * 10.0 * k, 7.5 * k, tone.darkened(0.3))
	on.draw_circle(at + side * 10.0 * k, 7.5 * k, tone.darkened(0.3))
	on.draw_circle(at, 13.5 * k, Look.INK)
	on.draw_circle(at, 11.0 * k, tone)
	on.draw_circle(at + Vector2(-3, -4) * k, 3.4 * k, tone.lightened(0.45))
	on.draw_arc(at, 8.4 * k, face - 0.75, face + 0.75, 10, Look.INK, 5.0 * k)
	on.draw_arc(at, 8.4 * k, face - 0.6, face + 0.35, 10, Color("cfe8ff"), 2.4 * k)
	if item != "":
		var hold := at + ahead * 21.0 * k
		on.draw_circle(hold, 11.0 * k, Look.INK)
		Look.icon(on, item, hold, 8.0 * k, Look.AMBER if item == "shell" else (Look.RED if item == "foam" else Look.SHIELD))


func _shields(art: ShipArt, layers: int, growing: float, dodging: bool) -> void:
	var mid := art.position + art.middle()
	var r := art.middle() + Vector2(art.px * 1.15, art.px * 1.15)
	for i in layers + (1 if growing > 0.0 else 0):
		var ring := PackedVector2Array()
		var whole := i < layers
		for a in 49:
			var angle := a / 48.0 * TAU * (1.0 if whole else growing) - PI / 2
			ring.append(mid + Vector2(cos(angle), sin(angle)) * (r + Vector2(9, 9) * i))
		draw_polyline(ring, Color(Look.SHIELD, (0.6 + 0.12 * sin(_now * 2.0 + i)) if whole else 0.22), 4.0 if whole else 2.0, true)
	if dodging:
		for i in 3:
			var x := fmod(_now * 1.6 + i / 3.0, 1.0)
			draw_arc(mid + Vector2(0, (x - 0.5) * r.y * 0.6), r.x * 0.9, PI * 0.15, PI * 0.85, 16, Color(Color.WHITE, 0.35 * (1.0 - x)), 3.0, true)


func _shots(f: Dictionary) -> void:
	for shot: Dictionary in f.shots:
		if shot.t < 0.0:
			continue
		var from: Vector2
		var to: Vector2
		var tone := Look.RED
		var size := 6.0
		if shot.from == "us":
			from = ours.at(ShipLayout.centre(ours.lay.stations[shot.slot]))
			to = room_point(foe, shot.to)
			tone = Look.AMBER if shot.gun in ["breaker", "mortar"] else (Look.SHIELD if shot.gun == "needle" else Look.TWO)
			size = 6.0 + Items.WEAPONS[shot.gun].dmg * 2.0
		else:
			var gun: Dictionary = foe.lay.data.guns[shot.gun]
			from = room_point(foe, gun.room)
			to = room_point(ours, shot.to)
			size = 6.0 + gun.dmg * 2.5
			if gun.get("surge", false):
				tone = Look.AMBER
				size = 16.0
		var x := clampf(shot.t / shot.dur, 0.0, 1.0)
		var bend := (to - from).orthogonal() * 0.08 * (1.0 if int(shot.id) % 2 == 0 else -1.0)
		var way := func(u: float) -> Vector2: return from.lerp(to, u) + bend * sin(u * PI)
		var head: Vector2 = way.call(x)
		var tail: Vector2 = way.call(maxf(0.0, x - 0.09))
		draw_line(tail, head, Color(tone, 0.5), size * 1.3, true)
		draw_circle(head, size + 3.0, Look.INK)
		draw_circle(head, size, tone)
		draw_circle(head, size * 0.5, Color.WHITE)
