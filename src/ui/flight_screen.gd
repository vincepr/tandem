class_name FlightScreen extends Control
## The flight as both see it: camera, ship, space around it, the words and bars on top, sound and knocks in the hands.
## Reads `Game.run.flight`; input does not pass through here.

const ZOOM := 0.86
const ZOOM_BOSS := 0.72

var _flight: Flight
var _world := Node2D.new()
var _under := SpaceView.new()
var _over := SpaceView.new()
var _ship: ShipArt
var _stage := Stage.new()
var _big := {}                      ## Hulls of the big foes: kind -> ShipArt
var _hud := Control.new()
var _cam := Vector2.ZERO
var _zoom := ZOOM
var _shake := 0.0
var _red := 0.0
var _white := 0.0
var _now := 0.0
var _hum := {}                      ## Sounds that may not repeat at once: name -> time


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	_world.add_child(_under)
	_world.add_child(_over)
	_over.over = true
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)


func show_view(_view: Dictionary) -> void:
	if Game.run.flight != _flight and Game.run.flight != null:
		_begin(Game.run.flight)


func _begin(flight: Flight) -> void:
	_flight = flight
	_cam = flight.pos
	for view: Node in [_under, _over, _stage]:
		view.flight = flight
	for art: ShipArt in _big.values():
		art.queue_free()
	_big = {}
	if _ship:
		_ship.remove_child(_stage)
		_ship.queue_free()
	_ship = ShipArt.new().setup(flight.ship.id, Flight.TILE)
	_stage.art = _ship
	_ship.add_child(_stage)
	_world.add_child(_ship)
	_world.move_child(_over, -1)


func _process(dt: float) -> void:
	if _flight == null:
		return
	_now += dt
	_shake = maxf(0.0, _shake - dt * 2.4)
	_red = maxf(0.0, _red - dt * 1.6)
	_white = maxf(0.0, _white - dt * 1.4)
	_react()
	_zoom = lerpf(_zoom, ZOOM_BOSS if _flight.stage == "boss" else ZOOM, 1.0 - exp(-1.2 * dt))
	_cam = _cam.lerp(_flight.pos + _flight.vel * 0.3 + _outside_pull(), 1.0 - exp(-5.0 * dt))
	var jolt := Vector2(sin(_now * 71.0), cos(_now * 83.0)) * _shake * _shake * 16.0
	_world.scale = Vector2.ONE * _zoom
	_world.position = size * 0.5 - _cam * _zoom + jolt
	_under.seen = Rect2(_cam - size * 0.5 / _zoom, size / _zoom)
	_over.seen = _under.seen
	_ship.position = _flight.pos - _ship.middle()
	_flames(dt)
	_bosses()
	var sky := get_parent().get_node_or_null("Sky") as ColorRect
	if sky:
		(sky.material as ShaderMaterial).set_shader_parameter("way", _cam)
	_hud.queue_redraw()


## The picture leans towards whoever is outside.
func _outside_pull() -> Vector2:
	var sum := Vector2.ZERO
	for c: Dictionary in _flight.crew.values():
		if c.out:
			sum += c.at - _flight.pos
	return (sum * 0.4).limit_length(190.0)


func _flames(dt: float) -> void:
	var push := _flight.thrust
	if _flight.dash.left > 0.0:
		push = _flight.dash.way * 2.0
	if push.length() < 0.15 or randf() > dt * 90.0:
		return
	# Out of the hull, opposite to where it goes.
	var out := -push.normalized()
	for side: float in [-0.5, 0.5]:
		var tile := _flight.lay.size * 0.5 + out.orthogonal() * side * 2.0
		while _flight.lay.room_at(tile + out * 0.4) != "" or (tile - _flight.lay.size * 0.5).dot(out) < 1.2:
			tile += out * 0.3
		var at := _flight.tile_to_world(tile + out * 0.6)
		_under._sparks.append({"p": at, "v": out * 260.0 * push.length() + _flight.vel, "t": 0.0, "life": 0.35, "c": Look.AMBER if randf() < 0.6 else Color("fff1b8"), "r": 10.0 * minf(1.5, push.length())})


func _bosses() -> void:
	var here := {}
	for foe: Dictionary in _flight.foes:
		if not Foes.ALL[foe.kind].has("boss"):
			continue
		here[foe.kind] = true
		if not _big.has(foe.kind):
			var tile := floorf(foe.r * 2.0 / ShipLayout.of(foe.kind).size.x)
			var made := ShipArt.new().setup(foe.kind, tile)
			_big[foe.kind] = made
			_world.add_child(made)
			_world.move_child(made, 1)
		var art: ShipArt = _big[foe.kind]
		art.rotation = foe.face + PI
		art.position = foe.pos - art.middle().rotated(art.rotation)
		art.modulate = Color(1.8, 1.8, 1.8) if foe.hurt > 0.06 else (Color(0.7, 0.9, 1.3) if foe.ion > 0.0 else Color.WHITE)
	for kind: String in _big.keys():
		if not here.has(kind):
			_big[kind].queue_free()
			_big.erase(kind)


# --- What happened -----------------------------------------------------------------------------------------------------------------------

func _play(sound: String, gap := 0.05, db := 0.0, pitch := 1.0) -> void:
	if _now - _hum.get(sound, -9.0) >= gap:
		_hum[sound] = _now
		Sfx.play(sound, db, pitch)


func _knock_all(strength: float) -> void:
	for n: int in _flight.crew:
		Game.knock(n, strength)


func _react() -> void:
	for what: Dictionary in _flight.fx:
		var at: Vector2 = what.at
		match what.k:
			"shoot":
				_play({"pulse": "laser", "needle": "laser", "lance": "heavy", "mortar": "mortar", "breaker": "mortar"}[what.gun], 0.05, -13.0 if what.gun == "pulse" else -5.0, 1.3 if what.gun == "needle" else 1.0)
			"foe_shoot":
				if _under.seen.grow(200).has_point(at):
					_play("fire_foe", 0.08, -9.0)
			"lance":
				_play("heavy", 0.1, -5.0, 1.5)
			"aimed":
				if _under.seen.grow(100).has_point(at):
					_play("aimed", 0.3, -8.0)
			"hit":
				_shake = minf(1.4, _shake + 0.55 + 0.2 * what.dmg)
				_red = 1.0
				_play("hit", 0.05)
				_over.burst(at, Look.RED, 14, 320.0, 7.0)
				_over.burst(at, Look.AMBER, 8, 220.0, 6.0)
				_knock_all(0.6)
			"block":
				_play("shield", 0.06, -8.0)
				_over.burst(at, Look.SHIELD, 7, 240.0, 5.0)
				var n := _flight.at_station("shield")
				if n:
					Game.knock(n, 0.25)
			"foe_hit":
				_play("hit_foe", 0.07, -14.0)
				_over.burst(at, Color("fff1b8"), 3, 200.0, 4.0)
			"spark":
				_over.burst(at, Look.AMBER if what.ours else Look.RED, 3, 140.0, 4.0)
			"ping":
				_play("key", 0.08, -10.0, 1.6)
				_over.burst(at, Color.WHITE, 3, 180.0, 3.5)
			"boom":
				_over.blast(at, what.r, Look.DIM if what.has("rock") else Look.AMBER)
				_over.burst(at, Color("515c82") if what.has("rock") else Look.AMBER, int(clampf(what.r / 5.0, 6, 40)), what.r * 5.0, 7.0)
				_play("broken" if what.r > 90.0 else "hit_foe", 0.06, -4.0 if what.r > 60.0 else -9.0)
				if what.r > 90.0 and what.has("foe"):
					_shake = 1.2
			"broken":
				_play("alarm", 0.5, -4.0)
				_over.burst(at, Look.AMBER, 22, 260.0, 6.0)
			"fixed":
				_play("fixed")
			"sweet":
				_play("step")
				_over.burst(at, Color.WHITE, 16, 200.0, 5.0)
			"nova_ready":
				_play("lift", 0.1, 0.0, 1.3)
			"nova_key":
				_play("key", 0.02, 0.0, 1.0 + 0.12 * _flight.nova.done)
			"nova_wrong":
				_play("wrong")
			"nova_armed":
				_play("ready")
			"nova":
				_play("heavy", 0.1, 4.0, 0.6)
				_play("broken", 0.1, 2.0, 0.6)
				_white = 1.0
				_shake = 1.5
				_knock_all(1.0)
				for i in 4:
					_over.blast(at, Flight.NOVA.reach * (0.35 + i * 0.22), Look.AMBER)
				_over.burst(at, Color("fff1b8"), 90, 1500.0, 10.0)
			"patch":
				_play("fixed", 0.05, 0.0, 1.25)
			"loot":
				_play("step" if what.kind == "plate" else "take", 0.05, -4.0)
			"pod":
				_play("lift")
				_over.blast(at, 90.0, Look.TWO)
			"dash":
				_play("dodge")
				_over.blast(at, _flight.ring, Color.WHITE)
			"burst":
				_play("shield", 0.05, 2.0, 0.7)
				_over.blast(at, _flight.ring * 1.8, Look.SHIELD)
			"sit":
				_play("tap", 0.02, -4.0)
				Game.knock(what.n, 0.1)
			"up":
				_play("tap", 0.02, -6.0, 0.8)
			"denied":
				_play("wrong", 0.05, -10.0, 1.3)
			"shield_out":
				_play("broken", 0.1, -2.0, 1.4)
				_over.blast(at, 90.0, Look.SHIELD)
				_over.burst(at, Look.SHIELD, 30, 420.0, 7.0)
			"cell_done":
				_play("ready", 0.05, 0.0, 1.2)
			"shield_back":
				_play("shield", 0.05, 0.0, 1.3)
				_over.blast(at, _flight.ring * 1.15, Look.SHIELD)
			"out":
				_play("dodge", 0.05, -4.0, 1.4)
				_over.burst(at, Color.WHITE, 14, 160.0, 5.0)
			"in":
				_play("lift", 0.05, -4.0)
			"grab":
				_play("take", 0.05)
				Game.knock(what.n, 0.3)
			"air_low":
				_play("alarm", 0.3, -6.0, 1.5)
				Game.knock(what.n, 0.6)
			"stun":
				_play("hit", 0.05, -4.0, 1.4)
				_over.burst(at, Look.AMBER, 10, 200.0, 5.0)
				Game.knock(what.n, 0.7)
			"reel":
				_play("down", 0.05)
				_over.burst(at, Look.RED, 16, 260.0, 6.0)
				Game.knock(what.n, 1.0)
			"thud":
				_play("hit", 0.05, -2.0, 0.7)
				_shake = minf(1.4, _shake + 0.35)
			"auto_off":
				_play("wrong", 0.05, -8.0)
			"boss", "alarm":
				_play("alarm", 0.5)
			"beam":
				_play("heavy", 0.1, 2.0, 0.7)
				_shake = 0.8
			"howl":
				_play("fire_foe", 0.1, 0.0, 0.6)
			"charge":
				_play("dodge", 0.1, 2.0, 0.7)
			"gate":
				_play("won", 0.1, -6.0)
			"won":
				_play("won")
			"lost":
				_play("lost")
				_shake = 1.5
				for i in 5:
					_over.blast(at + Vector2.from_angle(i * 1.3) * 90.0, 120.0, Look.RED)
				_over.burst(at, Look.RED, 60, 700.0, 10.0)
			"bump":
				_play("hit", 0.2, -12.0)
	_flight.fx.clear()


# --- Words and bars ----------------------------------------------------------------------------------------------------------------------

func _to_screen(at: Vector2) -> Vector2:
	return _world.position + at * _zoom


func _draw_hud() -> void:
	if _flight == null:
		return
	if _red > 0.0:
		for i in 5:
			_hud.draw_rect(Rect2(Vector2.ONE * i * 9.0, size - Vector2.ONE * i * 18.0), Color(Look.RED, 0.28 * _red * (1.0 - i / 5.0)), false, 9.0)
	if _white > 0.0:
		_hud.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.97, 0.88, 0.75 * _white * _white))
	_arrows()
	_ship_state()
	_goal()
	for n: int in _flight.crew:
		_player(n)
	_crew_prompts()
	_headline()


func _ship_state() -> void:
	var ship: Dictionary = _flight.ship
	var low: bool = ship.hull <= ship.hull_max * 0.3
	Look.box(_hud, Rect2(20, 16, 330, 126), Color(Look.PANEL, 0.82), Color.TRANSPARENT, 0, 12)
	Look.write(_hud, "Hull", Vector2(36, 38), 18, Look.DIM, 1)
	var bar := Rect2(86, 28, 200, 20)
	_hud.draw_rect(bar.grow(3), Look.INK)
	var tone := Look.RED if low and fmod(_now, 0.6) < 0.35 else (Look.AMBER if low else Look.TWO.lerp(Color.WHITE, 0.25))
	_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ship.hull / ship.hull_max, bar.size.y)), tone)
	Look.write(_hud, str(ship.hull), Vector2(318, 38), 22, Look.TEXT)
	_shield_bar(70.0)
	Look.icon(_hud, "plate", Vector2(46, 122), 9, Look.SHIELD)
	Look.write(_hud, "%d plate%s" % [ship.plates, "" if ship.plates == 1 else "s"], Vector2(62, 122), 17, Look.TEXT, 1)
	Look.icon(_hud, "scrap", Vector2(170, 122), 9, Look.AMBER)
	Look.write(_hud, "%d scrap" % (Game.run.scrap + _flight.scrap), Vector2(186, 122), 17, Look.TEXT, 1)
	var full: bool = _flight.nova.charge >= 1.0
	Look.icon(_hud, "core", Vector2(46, 97), 9, Look.AMBER)
	var line := Rect2(66, 93, 160, 8)
	_hud.draw_rect(line.grow(2), Look.INK)
	_hud.draw_rect(Rect2(line.position, Vector2(line.size.x * _flight.nova.charge, line.size.y)), Look.AMBER if not full or fmod(_now, 0.7) < 0.45 else Color.WHITE)
	Look.write(_hud, "Nova ready" if full else "Nova", Vector2(240, 97), 15, Look.TEXT if full else Look.DIM, 1)


## What is left of the shield; while it comes back, how far it is.
func _shield_bar(y: float) -> void:
	var power: float = _flight.shield.power
	var coming: float = _flight.cell.coming
	var empty: bool = power <= 0.0 and coming <= 0.0
	Look.icon(_hud, "shield", Vector2(46, y), 9, Look.RED if empty and fmod(_now, 0.6) < 0.35 else Look.SHIELD)
	var bar := Rect2(66, y - 6, 160, 12)
	_hud.draw_rect(bar.grow(2), Look.INK)
	if coming > 0.0:
		_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 - coming / _flight.cell_wait()), 12)), Color(Look.SHIELD, 0.4))
	_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * power, 12)), Look.SHIELD)
	Look.write(_hud, "Back in %d" % ceili(coming) if coming > 0.0 else ("Shield empty" if empty else "Shield"), Vector2(240, y), 15, Look.RED if empty else Look.DIM, 1)


func _goal() -> void:
	var mid := size.x * 0.5
	var boss := _flight.boss()
	if not boss.is_empty():
		Look.write(_hud, Foes.ALL[boss.kind].name, Vector2(mid, 30), 22, Look.TEXT)
		var bar := Rect2(mid - 210, 48, 420, 14)
		_hud.draw_rect(bar.grow(3), Look.INK)
		_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * maxf(0.0, boss.hp / boss.hp_max), 14)), Look.RED)
	elif _flight.stage == "gate":
		Look.write(_hud, "Fly into the gate", Vector2(mid, 34), 24, Look.TWO)
	elif _flight.pods.size() > 0:
		var wide := _flight.pods.size() * 40.0
		Look.box(_hud, Rect2(mid - wide * 0.5 - 60, 16, wide + 120, 44), Color(Look.PANEL, 0.82), Color.TRANSPARENT, 0, 12)
		Look.write(_hud, "Pods", Vector2(mid - wide * 0.5 - 44, 38), 18, Look.DIM, 1)
		for i in _flight.pods.size():
			Look.icon(_hud, "pod", Vector2(mid - wide * 0.5 + 38 + i * 40, 38), 13, Look.TWO if i < _flight.pods_home else Color(Look.DIM, 0.5))


func _arrows() -> void:
	var goals := []
	if _flight.stage == "gate":
		goals.append([_flight.gate, "gate", Look.TWO])
	for pod: Dictionary in _flight.pods:
		if not pod.home:
			goals.append([pod.pos, "pod", Look.TWO])
	var boss := _flight.boss()
	if not boss.is_empty():
		goals.append([boss.pos, "fight", Look.RED])
	var room := Rect2(Vector2(64, 190), size - Vector2(128, 330))
	for goal: Array in goals:
		var there := _to_screen(goal[0])
		if Rect2(Vector2.ZERO, size).grow(-10).has_point(there):
			continue
		var mid := size * 0.5
		var way := (there - mid).normalized()
		var at := mid + way * minf((room.size.x * 0.5) / maxf(0.001, absf(way.x)), (room.size.y * 0.5) / maxf(0.001, absf(way.y)))
		Look.dot(_hud, at, 22.0, Look.INK)
		Look.dot(_hud, at, 19.0, Look.PANEL_UP)
		Look.icon(_hud, goal[1], at, 11, goal[2])
		var tip := at + way * 36.0
		_hud.draw_colored_polygon(PackedVector2Array([tip, at + way * 24.0 + way.orthogonal() * 9.0, at + way * 24.0 - way.orthogonal() * 9.0]), goal[2])
		Look.write(_hud, str(int(goal[0].distance_to(_flight.pos) / 100.0)), at + Vector2(0, 32 if way.y < 0.5 else -32), 14, Look.TEXT)


func _headline() -> void:
	var h: Dictionary = _flight.headline
	if h.t > 3.6 or h.say == "":
		return
	var a := clampf(minf(h.t * 5.0, (3.6 - h.t) * 2.5), 0.0, 1.0)
	var at := Vector2(size.x * 0.5, 112)
	Look.write(_hud, h.say, at + Vector2(3, 3), 44, Color(Look.INK, a))
	Look.write(_hud, h.say, at, 44, Color(Look.TEXT, a))
	Look.write(_hud, h.line, at + Vector2(2, 42), 20, Color(Look.INK, a), 0, Look.body)
	Look.write(_hud, h.line, at + Vector2(0, 40), 20, Color(Look.AMBER, a), 0, Look.body)


## The corner of a player: where they are, and what their two buttons do.
func _player(n: int) -> void:
	var p := _flight.prompts(n)
	var tone := Look.of_player(n)
	var wide := 330.0
	var box := Rect2(20 if n == 1 else size.x - wide - 20, size.y - 100, wide, 84)
	Look.box(_hud, box, Color(Look.PANEL, 0.86), Color(tone, 0.8), 2, 12)
	var x := box.position.x + 14
	var y := box.position.y + 24
	x += 10 + Look.write(_hud, Game.names[n], Vector2(x, y), 18, tone, 1)
	Look.write(_hud, p.title, Vector2(x, y), 18, Look.RED if p.bad else Look.TEXT, 1)
	x = box.position.x + 14
	y += 30
	if p.main:
		x += _key(n, "main", p.main, Vector2(x, y), p.p, tone) + 14
	if p.back:
		_key(n, "back", p.back, Vector2(x, y), p.back_p, tone)
	if _flight.crew[n].out == "free":
		# Air is all that counts out there.
		var bar := Rect2(x, box.end.y - 13, wide - 28, 6)
		var low: bool = _flight.crew[n].air < Eva.LOW
		_hud.draw_rect(bar.grow(2), Look.INK)
		_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.air, bar.size.y)), Color.WHITE if not low or fmod(_now, 0.4) < 0.2 else Look.RED)


## A key with what it does; returns how wide it was. `p` below 1 shows as a line filling up.
func _key(n: int, what: String, say: String, at: Vector2, p: float, tone: Color) -> float:
	var key := Hands.key_for(Game.seats[n], what)
	var x := at.x
	if key:
		var w := Look.bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14
		var plate := Rect2(x, at.y - 11, w, 22)
		Look.box(_hud, plate, tone if what != "back" or p >= 1.0 else tone.darkened(0.5), Look.INK, 2, 6)
		Look.write(_hud, key, plate.get_center(), 15, Look.INK)
		x += w + 7
	var wide := Look.write(_hud, say, Vector2(x, at.y), 17, Look.TEXT if p >= 1.0 or say.begins_with("Hold") or say.begins_with("Let go") else Look.DIM, 1)
	if p < 1.0 and p > 0.0:
		_hud.draw_rect(Rect2(x, at.y + 11, wide, 3), Look.INK)
		_hud.draw_rect(Rect2(x, at.y + 11, wide * p, 3), Look.AMBER)
	return x + wide - at.x


## The four directions of the nova. Big over the one who can read them, unless their phone shows them; the other one only sees how far they are.
func _code(n: int, c: Dictionary, p: Dictionary) -> void:
	var enters: bool = c.seat == "core"
	if (p.code.is_empty() and not enters) or _flight.nova.done == 4:
		return
	var at := _to_screen(_flight.tile_to_world(c.pos)) + Vector2(0, -52)
	var on_phone: bool = str(Game.seats[n]).begins_with("phone")
	var open: bool = not p.code.is_empty() and not on_phone
	if on_phone and not enters:
		Look.box(_hud, Rect2(at.x - 92, at.y - 15, 184, 30), Look.INK, Look.of_player(n), 2, 8)
		Look.write(_hud, "Code is on the phone", at, 15, Look.TEXT)
		return
	var gap := 42.0 if open else 24.0
	var box := Rect2(at.x - gap * 2.0 - 6, at.y - gap * 0.55, gap * 4.0 + 12, gap * 1.1)
	Look.box(_hud, box, Look.INK, Look.of_player(n), 2, 10)
	for i in 4:
		var spot := at + Vector2((i - 1.5) * gap, 0)
		var done: bool = i < _flight.nova.done
		if open:
			Look.arrow(_hud, spot, 14.0, Flight.WAYS[p.code[i]], Look.TWO.lerp(Color.WHITE, 0.6) if done else Look.AMBER)
			if done:
				Look.dot(_hud, spot + Vector2(0, 19), 2.5, Color.WHITE)
		else:
			Look.dot(_hud, spot, 6.0 if done else 4.0, Color.WHITE if done else Look.DIM)


## Next to somebody who stands at something they could use: the key, right there.
func _crew_prompts() -> void:
	for n: int in _flight.crew:
		var c: Dictionary = _flight.crew[n]
		var p := _flight.prompts(n)
		_code(n, c, p)
		var what := "main" if p.main else "back"
		if (c.seat != "" and (c.seat not in ["core", "battery"] or what == "back")) or p[what] == "" or _flight.result != "":
			continue
		var key := Hands.key_for(Game.seats[n], what)
		var text: String = p[what]
		var wait: bool = what == "back" and p.back_p < 1.0
		var at := _to_screen(_flight.where(n)) + Vector2(0, -34 if c.sweet < 0.0 and c.seat != "battery" else -66)
		var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var k := Look.bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12 if key else 0.0
		var box := Rect2(at.x - (w + k) * 0.5 - 10, at.y - 13, w + k + 20, 26)
		Look.box(_hud, box, Look.INK, Look.of_player(n), 2, 8)
		if key:
			Look.box(_hud, Rect2(box.position + Vector2(4, 4), Vector2(k, 18)), Look.of_player(n).darkened(0.5 if wait else 0.0), Color.TRANSPARENT, 0, 5)
			Look.write(_hud, key, box.position + Vector2(4 + k * 0.5, 13), 15, Look.INK)
		Look.write(_hud, text, Vector2(box.position.x + k + 10, at.y), 15, Look.DIM if wait else Look.TEXT, 1)
