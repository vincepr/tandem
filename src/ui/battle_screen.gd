class_name BattleScreen extends Control
## The fight as one player sees and steers it: our ship, theirs, and the controls around them.
##
## Touch: dragging anywhere on the left is a joystick, a short tap on our ship walks there. The round button on the right does whatever
## the place where you stand offers. At Gunnery the rooms of the enemy are the buttons. Keyboard and gamepad come through `Hands`.
## Several fingers at once are normal here, so this screen reads touches itself instead of using Buttons.

var _stage := Stage.new()
var _hud := Control.new()
var _me := Vector2.ZERO            ## My own position; nobody else decides about it.
var _battle := -1
var _way := PackedVector2Array()
var _fingers: Dictionary = {}      ## touch index -> {start, at, what, stick}
var _down: Dictionary = {}         ## button (0 main, 1 side) -> prompt id it was pressed on
var _seen_fx := 0
var _slot := ""                    ## The weapon a tap on the enemy fires.
var _target := ""                 ## The room that keys and gamepad aim at.
var _send_in := 0.0
var _shake := 0.0
var _needle := 0.0
var _last_was_down := false
var _pad := Vector2.ZERO           ## Insets left and right.


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stage)
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	resized.connect(_place)
	Hands.pressed.connect(_key.bind(true))
	Hands.released.connect(_key.bind(false))


func show_view(view: Dictionary) -> void:
	if view.battles != _battle and not Game.fight.is_empty():
		_battle = view.battles
		_begin()


func _begin() -> void:
	var f: Dictionary = Game.fight
	_me = f.crew[Game.me].pos if f.crew.has(Game.me) else Vector2.ZERO
	_stage.spots = {}
	_seen_fx = 0
	for note: Dictionary in f.fx:
		_seen_fx = maxi(_seen_fx, note.i)
	_way.clear()
	for art: ShipArt in [_stage.ours, _stage.foe]:
		if art:
			art.queue_free()
	_stage.ours = ShipArt.new()
	_stage.foe = ShipArt.new()
	_stage.ours.show_behind_parent = true
	_stage.foe.show_behind_parent = true
	_stage.add_child(_stage.ours)
	_stage.add_child(_stage.foe)
	_place()


func _place() -> void:
	if _stage.ours == null or Game.view.get("ship", {}).is_empty() or size.x < 200.0:
		return
	_pad = Look.insets(self)
	var right := clampf(size.x * 0.31, 340.0, 460.0)
	var left_box := Rect2(_pad.x + 6, 74, size.x - right - _pad.x - _pad.y - 6, size.y - 74 - 128)
	var right_box := Rect2(size.x - right - _pad.y, 128, right - 10, size.y - 128 - 312)
	for pair: Array in [[_stage.ours, Game.view.ship.id, left_box], [_stage.foe, Game.fight.foe, right_box]]:
		var box: Rect2 = pair[2]
		pair[0].setup(pair[1], ShipArt.tile_for(pair[1], box.size))
		pair[0].position = box.get_center() - pair[0].middle()


# --- Every frame -----------------------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	var f: Dictionary = Game.fight
	if f.is_empty() or Game.view.get("phase", "") != "battle":
		return
	if _stage.ours == null or _stage.foe.lay.id != f.foe:
		_battle = Game.view.battles
		_begin()
	_needle += dt
	_move(dt, f)
	_show_crew(dt, f)
	_hear(f)
	_pick_slot(f)
	_shake = maxf(0.0, _shake - dt * 26.0)
	_stage.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	_stage.ours.position.y += (_rest_y(_stage.ours) + (sin(_needle * 7.0) * 9.0 if f.dodge > 0.0 else 0.0) - _stage.ours.position.y) * minf(1.0, dt * 9.0)
	_stage.foe.position.y += (_rest_y(_stage.foe) + (sin(_needle * 7.0) * 9.0 if f.dodging else 0.0) - _stage.foe.position.y) * minf(1.0, dt * 9.0)
	_hud.queue_redraw()


func _rest_y(art: ShipArt) -> float:
	var box := Vector2(74, size.y - 128) if art == _stage.ours else Vector2(128, size.y - 312)
	return (box.x + box.y) * 0.5 - art.middle().y


func _stick() -> Vector2:
	if Hands.stick() != Vector2.ZERO:
		return Hands.stick()
	for finger: Dictionary in _fingers.values():
		if finger.what == "stick":
			return ((finger.at - finger.start) / 58.0).limit_length(1.0)
	return Vector2.ZERO


func _move(dt: float, f: Dictionary) -> void:
	var c: Dictionary = f.crew.get(Game.me, {})
	if c.is_empty():
		return
	if c.down or Game.paused() or f.result != "":
		if c.down:
			_me = c.pos
		_last_was_down = c.down
		_way.clear()
		_stage.goal = Vector2.INF
		return
	var speed := Battle.WALK * (0.8 if c.item == "shell" else 1.0)
	var push := _stick()
	var before := _me
	if push.length() > 0.15:
		_way.clear()
		_me = _stage.ours.lay.slide(_me, push * speed * dt)
	elif not _way.is_empty():
		var left := speed * dt
		while left > 0.0 and not _way.is_empty():
			var next := _way[0]
			var far := _me.distance_to(next)
			_me = _me.move_toward(next, left)
			left -= far
			if left >= 0.0:
				_way.remove_at(0)
	_stage.goal = _way[-1] if not _way.is_empty() else Vector2.INF
	if _me != before:
		_let_go()
	_send_in -= dt
	if _send_in <= 0.0:
		_send_in = 0.05
		Game.walk(_me)


func _show_crew(dt: float, f: Dictionary) -> void:
	for n: int in f.crew:
		var there: Vector2 = _me if n == Game.me else f.crew[n].pos
		var shown: Vector2 = _stage.spots.get(n, there)
		var now := there if n == Game.me or shown.distance_to(there) > 3.0 else shown.lerp(there, minf(1.0, dt * 14.0))
		var gone := now - shown
		if gone.length() > dt * 0.5:
			_stage.faces[n] = lerp_angle(_stage.faces.get(n, 0.0), gone.angle(), minf(1.0, dt * 16.0))
			_stage.steps[n] = _stage.steps.get(n, 0.0) + gone.length()
		elif f.crew[n].armed != "":
			_stage.steps[n] = sin(_needle * 9.0) * 0.12
		_stage.spots[n] = now


## Sounds, sparks and shaking for what has happened since the last look.
func _hear(f: Dictionary) -> void:
	for note: Dictionary in f.fx:
		if note.i <= _seen_fx:
			continue
		_seen_fx = note.i
		var mine: bool = note.get("n", Game.me) == Game.me
		match note.k:
			"hit_us":
				var at := _stage.room_point(_stage.ours, note.room)
				_stage.burst(at, Look.AMBER, 22, 320.0)
				_stage.burst(at, Look.RED, 14, 220.0, 8.0)
				_stage.say(at, "-%d" % note.dmg, Look.RED)
				_shake = 5.0 + note.dmg * 4.0
				Sfx.play("hit")
				Input.vibrate_handheld(120)
			"shield_us", "shield_foe":
				var art := _stage.ours if note.k == "shield_us" else _stage.foe
				_stage.burst(_stage.room_point(art, note.room), Look.SHIELD, 16, 260.0)
				Sfx.play("shield")
			"miss_us", "miss_foe":
				var art := _stage.ours if note.k == "miss_us" else _stage.foe
				_stage.say(_stage.room_point(art, note.room), "missed", Look.TEXT)
				Sfx.play("miss")
			"hit_foe":
				var at := _stage.room_point(_stage.foe, note.room)
				_stage.burst(at, Look.AMBER, 20, 280.0)
				_stage.say(at, "-%d" % note.dmg if note.dmg > 0 else "stunned", Look.AMBER)
				Sfx.play("hit_foe")
			"burn_foe":
				_stage.say(_stage.room_point(_stage.foe, note.room), "-1", Look.AMBER)
			"fire_us":
				Sfx.play("heavy" if note.gun in ["breaker", "mortar", "lance"] else "laser")
				_shake = maxf(_shake, 3.0)
			"fire_foe":
				Sfx.play("fire_foe")
			"aimed":
				Sfx.play("aimed", -6.0)
			"surge":
				Sfx.play("alarm")
				Input.vibrate_handheld(300)
			"surge_ok":
				Sfx.play("ready")
			"surge_bad":
				Sfx.play("hit")
				_shake = 16.0
			"fire", "breach":
				Sfx.play("fire" if note.k == "fire" else "broken")
			"broken", "down", "lift", "won", "lost", "dodge", "ready", "step", "fixed":
				Sfx.play(note.k)
			"take", "key":
				Sfx.play(note.k, 0.0 if mine else -10.0)
			"wrong":
				Sfx.play("wrong", 0.0 if mine else -10.0)
				if mine:
					Input.vibrate_handheld(60)


func _pick_slot(f: Dictionary) -> void:
	var prompt := _prompt(0)
	_stage.aiming = prompt.get("kind", "") == "aim"
	if not _stage.foe.lay.data.systems.has(_target):
		_target = _stage.foe.lay.data.systems.find_key("weapons")
	_stage.marked = _target if _stage.aiming and Hands.device != "" else ""
	if not f.mounts.has(_slot) or not f.mounts[_slot].ready:
		_slot = ""
		for slot: String in f.mounts:
			if f.mounts[slot].ready:
				_slot = slot
				break


# --- Hands -----------------------------------------------------------------------------------------------------------------------------

func _prompt(which: int) -> Dictionary:
	var c: Dictionary = Game.fight.get("crew", {}).get(Game.me, {})
	var offers: Array = c.get("prompts", [])
	return offers[which] if which < offers.size() else {}


func _main_at() -> Vector2:
	return Vector2(size.x - 104 - _pad.y, size.y - 104)


func _side_at() -> Vector2:
	return _main_at() + Vector2(-142, 38)


func _symbol_at(i: int) -> Vector2:
	return _main_at() + Vector2(-148 + 98 * (i % 2) + 48, -52 + 98 * (i / 2))


func _card(i: int, count: int) -> Rect2:
	var w := 206.0
	var middle := (_pad.x + 200.0 + _side_at().x - 52.0) * 0.5
	return Rect2(middle - (count * (w + 10) - 10) * 0.5 + i * (w + 10), size.y - 98, w, 88)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Game.fight.is_empty() or _stage.ours == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var finger: Dictionary = _fingers[event.index]
		finger.at = event.position
		if finger.what == "ground" and finger.at.distance_to(finger.start) > 16.0:
			finger.what = "stick"
		if finger.what == "stick" and finger.at.distance_to(finger.start) > 58.0:
			finger.start = finger.at + (finger.start - finger.at).limit_length(58.0)


## Keyboard and gamepad.
func _key(means: Array, on: bool) -> void:
	if not is_visible_in_tree() or Game.fight.is_empty() or _stage.ours == null or (on and (Game.paused() or Game.fight.result != "")):
		return
	var kind: String = _prompt(0).get("kind", "")
	for what: String in means:
		if kind == "code" and on and what.length() == 2 and what.begins_with("s"):
			_symbol(int(what[1]))
			return
	match means[0]:
		"main":
			if kind == "aim" and on:
				Game.send({"c": "fire", "slot": _slot, "room": _target})
			else:
				_button(0, on)
		"side":
			_button(1, on)
		"target":
			if on:
				_target = _after(_stage.foe.lay.data.systems.keys(), _target)
				Sfx.play("tap", -6.0)
		"weapon":
			if on:
				_slot = _after(Game.fight.mounts.keys().filter(func(s: String) -> bool: return Game.fight.mounts[s].ready), _slot)
				Sfx.play("tap", -6.0)


func _after(list: Array, now: String) -> String:
	return list[(list.find(now) + 1) % list.size()] if not list.is_empty() else ""


func _touch(finger: int, at: Vector2) -> void:
	if Game.paused() or Game.fight.result != "":
		return
	var prompt := _prompt(0)
	_fingers[finger] = {"start": at, "at": at, "what": "none"}
	if prompt.get("kind", "") == "code":
		for i in 4:
			if at.distance_to(_symbol_at(i)) < 50.0:
				_symbol(i)
				return
	elif at.distance_to(_main_at()) < 88.0:
		_fingers[finger].what = "main"
		_button(0, true)
		return
	if at.distance_to(_side_at()) < 54.0 and _prompt(1):
		_fingers[finger].what = "side"
		_button(1, true)
		return
	var slots: Array = Game.fight.mounts.keys()
	for i in slots.size():
		if _card(i, slots.size()).has_point(at):
			if Game.fight.mounts[slots[i]].ready:
				_slot = slots[i]
				Sfx.play("tap")
			return
	if _stage.aiming:
		for room: String in _stage.foe.lay.rooms:
			for rect: Rect2 in _stage.foe.room_rects(room):
				if rect.grow(1.0).has_point(at):
					Game.send({"c": "fire", "slot": _slot, "room": room})
					return
	if at.x < size.x * 0.66:
		_fingers[finger].what = "ground"


func _lift(finger: int) -> void:
	var f: Dictionary = _fingers.get(finger, {})
	_fingers.erase(finger)
	match f.get("what", ""):
		"main":
			_button(0, false)
		"side":
			_button(1, false)
		"ground":
			var lay := _stage.ours.lay
			var tile := (f.at - _stage.ours.position) / _stage.ours.px as Vector2
			if lay.room_at(tile) != "":
				_way = lay.path(_me, tile)
				if _way.size() > 1 and lay.room_at(_way[1]) == lay.room_at(_me):
					_way.remove_at(0)


func _button(which: int, on: bool) -> void:
	if not on:
		if _down.has(which):
			_down.erase(which)
			Game.send({"c": "release"})
		return
	var prompt := _prompt(which)
	match prompt.get("kind", ""):
		"hold", "tap":
			_down[which] = prompt.id
			_way.clear()
			Game.send({"c": "press", "id": prompt.id})
			Sfx.play("tap", -8.0)
		"timing":
			if not prompt.has("jam"):
				Game.send({"c": "timing", "id": prompt.id, "ok": _in_green(prompt.id)})


## Walking off ends whatever the hands were doing.
func _let_go() -> void:
	if not _down.is_empty() and _stick().length() > 0.15:
		_down.clear()
		Game.send({"c": "release"})


func _symbol(i: int) -> void:
	var prompt := _prompt(0)
	if prompt.get("kind", "") == "code":
		Game.send({"c": "code", "id": prompt.id, "i": i})


func _needle_at() -> float:
	return fmod(_needle * 0.62, 1.0)


func _green(id: String) -> float:
	return 0.25 + 0.5 * fmod(absf(hash(id + str(_battle)) * 0.0137), 1.0)


func _in_green(id: String) -> bool:
	return absf(_needle_at() - _green(id)) < 0.085


# --- Controls and numbers --------------------------------------------------------------------------------------------------------------

func _draw_hud() -> void:
	var f: Dictionary = Game.fight
	if f.is_empty() or _stage.ours == null:
		return
	_draw_top(f)
	_draw_cards(f)
	_draw_buttons()
	_draw_calls(f)
	for finger: Dictionary in _fingers.values():
		if finger.what == "stick":
			_hud.draw_arc(finger.start, 58.0, 0, TAU, 40, Color(Look.TEXT, 0.4), 3.0, true)
			_hud.draw_circle(finger.at, 26.0, Color(Look.of_player(Game.me), 0.7))


func _pips(at: Vector2, count: int, full: int, color: Color, w: float) -> void:
	for i in count:
		var rect := Rect2(at + Vector2(i * (w + 3.0), 0), Vector2(w, 16))
		_hud.draw_rect(rect, Color(color, 0.18))
		if i < full:
			_hud.draw_rect(rect, color)


func _draw_top(f: Dictionary) -> void:
	var x := 18.0 + _pad.x
	var tone := Look.TEXT if f.hull > f.hull_max * 0.35 else Look.RED
	Look.write(_hud, "Hull %d" % f.hull, Vector2(x, 24), 20, tone, 1)
	_pips(Vector2(x + 92, 15), f.hull_max, f.hull, tone, clampf(250.0 / f.hull_max - 3.0, 4.0, 10.0))
	Look.write(_hud, "Shield", Vector2(x + 372, 24), 20, Look.SHIELD, 1)
	_pips(Vector2(x + 446, 15), f.layers_max, f.layers, Look.SHIELD, 24)
	Look.write(_hud, "Dodge", Vector2(x + 546, 24), 20, Look.AMBER, 1)
	_pips(Vector2(x + 618, 15), f.spool_max, f.spool, Look.AMBER, 24)
	# Names under the hull, in the colours of the two.
	var at := x
	for n: int in f.crew:
		var c: Dictionary = f.crew[n]
		_hud.draw_circle(Vector2(at + 7, 53), 7, Look.of_player(n))
		at += 22 + Look.write(_hud, Game.names[n] + (" (you)" if n == Game.me else "") + ("  DOWN" if c.down else ""), Vector2(at + 20, 53), 16, Look.RED if c.down else Look.TEXT, 1, Look.body) + 24
	# The enemy.
	var them: Dictionary = f.them
	var data: Dictionary = Ships.THEIRS[f.foe]
	var left := _stage.foe.position.x + _stage.foe.middle().x - 165.0
	left = minf(left, size.x - 350.0 - _pad.y)
	Look.write(_hud, data.name, Vector2(left, 24), 20, Color(str(data.tint)).lightened(0.45), 1)
	_pips(Vector2(left, 40), them.hull_max, them.hull, Look.RED, 330.0 / them.hull_max - 3.0)
	if data.shield > 0:
		_pips(Vector2(left, 62), data.shield, them.layers, Look.SHIELD, 24)
	var note := "dodging!" if f.dodging else "dodges in %d" % ceili(data.dodge[0] - data.dodge[1] - them.dodge_t)
	Look.write(_hud, note, Vector2(left + 330, 70), 16, Color.WHITE if f.dodging else Look.DIM, -1, Look.body)
	# Their guns, below their ship.
	var y := size.y - 298.0
	for i in data.guns.size():
		var gun: Dictionary = data.guns[i]
		var state: Dictionary = them.guns[i]
		var works: bool = them.rooms[gun.room].hp > 0 and them.rooms[gun.room].ion <= 0.0
		Look.write(_hud, gun.name, Vector2(left, y), 15, Look.DIM if works else Look.RED, 1, Look.body)
		var bar := Rect2(left + 96, y - 5, 120, 10)
		_hud.draw_rect(bar, Look.PANEL_UP)
		_hud.draw_rect(Rect2(bar.position, Vector2(120 * clampf(state.t / gun.every, 0.0, 1.0), 10)), (Look.AMBER if state.target else Look.DIM) if works else Look.RED.darkened(0.4))
		var aim := "" if works else "stopped"
		if works and state.target:
			aim = "whole ship" if state.target == "all" else _stage.ours.lay.room_name(state.target)
		Look.write(_hud, aim, Vector2(left + 226, y), 15, Look.AMBER if works else Look.RED, 1, Look.body)
		y += 20.0


func _draw_cards(f: Dictionary) -> void:
	var slots: Array = f.mounts.keys()
	for i in slots.size():
		var m: Dictionary = f.mounts[slots[i]]
		var gun: Dictionary = Items.WEAPONS[m.id]
		var rect := _card(i, slots.size())
		var chosen: bool = _stage.aiming and slots[i] == _slot
		Look.box(_hud, rect, Look.PANEL if not chosen else Look.PANEL_UP, Look.AMBER if m.ready else Color("2f3a5e"), 3 if chosen else 2, 12)
		Look.icon(_hud, m.id, rect.position + Vector2(30, 30), 15, Look.AMBER if m.ready else Look.TEXT)
		Look.write(_hud, gun.name, rect.position + Vector2(56, 22), 18, Look.TEXT, 1)
		var now: String = "Ready to fire" if m.ready else ("Mount broken" if f.systems[slots[i]].hp <= 0 else (gun.steps[m.step].say if m.step < gun.steps.size() else ""))
		Look.write(_hud, now, rect.position + Vector2(56, 44), 14, Look.AMBER if m.ready else Look.DIM, 1, Look.body)
		for s in gun.steps.size():
			var w: float = (rect.size.x - 24) / gun.steps.size()
			var cell := Rect2(rect.position + Vector2(12 + w * s, 66), Vector2(w - 5, 9))
			_hud.draw_rect(cell, Look.PANEL_UP.lightened(0.06))
			var done: float = 1.0 if s < m.step else (clampf(m.p, 0.0, 1.0) if s == m.step else 0.0)
			_hud.draw_rect(Rect2(cell.position, Vector2(cell.size.x * done, 9)), Look.AMBER if m.ready else Look.TWO)


func _draw_buttons() -> void:
	var prompt := _prompt(0)
	var at := _main_at()
	var tone := Look.of_player(Game.me)
	var kind: String = prompt.get("kind", "")
	var middle := at + Vector2(-62, -112)
	match kind:
		"":
			_hud.draw_arc(at, 74, 0, TAU, 48, Color(Look.TEXT, 0.14), 3.0, true)
		"wait":
			_hud.draw_arc(at, 74, 0, TAU, 48, Color(Look.TEXT, 0.14), 3.0, true)
			if prompt.has("p"):
				_hud.draw_arc(at, 74, -PI / 2, -PI / 2 + TAU * prompt.p, 48, Color(Look.TEXT, 0.4), 5.0, true)
			_remark(prompt.say, middle, Look.DIM)
		"aim":
			Look.icon(_hud, "gunnery", at, 44, Look.AMBER)
			if Hands.device == "":
				_remark(prompt.say, middle, Look.AMBER)
			else:
				_remark("%s: fire at %s" % [Hands.key_for("main"), _stage.foe.lay.room_name(_target)], middle, Look.AMBER)
				_remark("%s: other room" % Hands.key_for("target") + ("   %s: other weapon" % Hands.key_for("weapon") if _ready_count() > 1 else ""), at + Vector2(-62, 82), Look.DIM)
		"code":
			_remark(prompt.say, middle + Vector2(-20, -36), Look.TEXT)
			for i in 4:
				_hud.draw_circle(_symbol_at(i), 45, Look.INK)
				_hud.draw_circle(_symbol_at(i), 42, Look.PANEL_UP)
				Look.icon(_hud, "sym%d" % i, _symbol_at(i), 21, Look.SYMBOLS[i])
				if Hands.device != "":
					Look.write(_hud, Hands.key_for("s%d" % i), _symbol_at(i) + Vector2(0, 33), 14, Look.DIM)
				_hud.draw_rect(Rect2(middle + Vector2(-68 + i * 26, -16), Vector2(20, 8)), Look.TWO if i < prompt.typed else Look.PANEL_UP)
		"timing":
			_remark(prompt.say if not prompt.has("jam") else "Too early or too late. Again!", middle, Look.TEXT if not prompt.has("jam") else Look.RED)
			_hud.draw_circle(at, 80, Look.INK)
			_hud.draw_circle(at, 74, tone.darkened(0.55))
			var green := _green(prompt.id) * TAU - PI / 2
			_hud.draw_arc(at, 62, green - 0.085 * TAU, green + 0.085 * TAU, 16, Color("a6e36b"), 20.0, true)
			var hand := Vector2.from_angle(_needle_at() * TAU - PI / 2)
			_hud.draw_line(at, at + hand * 72, Look.TEXT, 6.0, true)
			_hud.draw_circle(at, 12, Look.TEXT)
		_:
			var pressed := _down.has(0)
			_hud.draw_circle(at, 80, Look.INK)
			_hud.draw_circle(at + Vector2(0, 0 if pressed else -4), 74, tone if not pressed else tone.darkened(0.25))
			Look.write(_hud, "HOLD" if kind == "hold" else "PRESS", at + Vector2(0, 0 if pressed else -4), 24, Look.INK)
			if Hands.device != "":
				Look.write(_hud, Hands.key_for("main"), at + Vector2(0, 26), 16, Look.INK)
			if kind == "hold":
				_hud.draw_arc(at, 82, -PI / 2, -PI / 2 + TAU * clampf(prompt.get("p", 0.0), 0.0, 1.0), 48, Color.WHITE, 8.0, true)
			_remark(prompt.say, middle, Look.TEXT)
	var side := _prompt(1)
	if side and side.kind != "wait":
		var there := _side_at()
		_hud.draw_circle(there, 48, Look.INK)
		_hud.draw_circle(there, 44, Look.PANEL_UP if not _down.has(1) else Look.PANEL)
		Look.icon(_hud, "repair" if str(side.id).begins_with("fix") else ("empty" if side.id == "drop" else "gunnery"), there + Vector2(0, -6), 14, Look.TEXT)
		Look.write(_hud, "Repair" if str(side.id).begins_with("fix") else ("Drop" if side.id == "drop" else "Also"), there + Vector2(0, 18), 14, Look.TEXT)
		if Hands.device != "":
			Look.write(_hud, Hands.key_for("side"), there + Vector2(0, 34), 14, Look.DIM)
		if side.kind == "hold":
			_hud.draw_arc(there, 48, -PI / 2, -PI / 2 + TAU * clampf(side.get("p", 0.0), 0.0, 1.0), 32, Color.WHITE, 5.0, true)


func _ready_count() -> int:
	return Game.fight.mounts.values().filter(func(m: Dictionary) -> bool: return m.ready).size()


## A line of text on a dark strip, kept inside the screen.
func _remark(text: String, at: Vector2, color: Color) -> void:
	var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	at.x = minf(at.x, size.x - _pad.y - 14.0 - w * 0.5)
	Look.box(_hud, Rect2(at.x - w * 0.5 - 12, at.y - 16, w + 24, 32), Color(Look.SPACE, 0.85), Color.TRANSPARENT, 0, 8)
	Look.write(_hud, text, at, 18, color)


## What has to be shouted across the table.
func _draw_calls(f: Dictionary) -> void:
	var mid := Vector2(_stage.ours.position.x + _stage.ours.middle().x, 92)
	if f.surge:
		var text := "Reactor surge! Both valves at once: %d" % ceili(f.surge.left)
		if f.solo:
			text = "Reactor surge! One valve, then quickly the other: %d" % ceili(f.surge.left)
		_banner(text, mid, Look.AMBER)
		mid.y += 50
	elif Game.fight.crew.has(Game.me):
		var room := _stage.ours.lay.room_at(_me)
		if f.fires.has(room) and f.crew[Game.me].item != "foam":
			_banner("Fire! Get the extinguisher or get out", mid, Look.RED)
			mid.y += 50
		elif f.breaches.has(room) and f.crew[Game.me].item != "patch":
			_banner("Air is leaking here. It needs a hull patch", mid, Look.SHIELD)
			mid.y += 50
	for slot: String in f.mounts:
		var m: Dictionary = f.mounts[slot]
		if not m.has("code") or (m.who == Game.me and not f.solo):
			continue
		var rect := Rect2(mid.x - 215, mid.y - 24, 430, 74)
		Look.box(_hud, rect, Look.PANEL, Look.of_player(m.who), 3, 12)
		Look.write(_hud, "The key" if f.solo else "Read to " + Game.names[m.who], rect.position + Vector2(18, 37), 19, Look.TEXT, 1)
		for i in m.code.size():
			Look.icon(_hud, "sym%d" % m.code[i], rect.position + Vector2(212 + i * 58, 37), 19, Look.SYMBOLS[m.code[i]])
		mid.y += 90
	if f.result != "":
		_banner("Their hull breaks!" if f.result == "won" else "The ship is lost", Vector2(size.x * 0.5, size.y * 0.42), Look.AMBER if f.result == "won" else Look.RED, 38)


func _banner(text: String, at: Vector2, color: Color, font := 20) -> void:
	var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font).x
	Look.box(_hud, Rect2(at.x - w * 0.5 - 18, at.y - font, w + 36, font * 2.0), color, Look.INK, 3, 10)
	Look.write(_hud, text, at, font, Look.INK)
