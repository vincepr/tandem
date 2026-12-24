extends RefCounted
## One sheet with the main screens, for judging the look. Run it with the Godot MCP (`run_script`); writes shots/sheet.png.
## The fight is played by bots until `SECONDS`.

const SECONDS := [4.0, 26.0]
var _shots := []


func _shot(t: SceneTree) -> void:
	for i in 3:
		await t.process_frame
	await RenderingServer.frame_post_draw
	var image := t.root.get_texture().get_image()
	image.resize(960, 432, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	_shots.append(image)


func execute(t: SceneTree) -> Variant:
	t.root.size = Vector2i(1600, 720)
	await t.create_timer(0.2).timeout
	var g := t.root.get_node("Game")
	await _shot(t)
	g.my_name = "Ada"
	g.host()
	g.play_alone()
	g.run.solo = false
	g.state = "on"
	g.run.command(1, {"c": "mode", "id": "run"})
	g._push_view(true)
	await _shot(t)
	g.run._launch("wren")
	g.run.command(1, {"c": "vote", "i": 0})
	g._push_view(true)
	await _shot(t)
	g.run._open_event("pod")
	g._push_view(true)
	await _shot(t)
	g.run.scrap = 60
	g.run.cargo = ["mortar", "drone"]
	g.run._open_shop()
	g.run.command(2, {"c": "mark", "i": 1})
	g._push_view(true)
	await _shot(t)
	return await _fight(t, g)


func _fight(t: SceneTree, g: Node) -> String:
	g.run._fight("jackal")
	g._push_view(true)
	await t.process_frame
	var b: Battle = g.run.battle
	var bots := []
	for n: int in [1, 2]:
		var bot := BattleBot.new(n, 0.6, n)
		bot.send = func(cmd: Dictionary) -> void: b.command(n, cmd)
		bot.walk = func(pos: Vector2) -> void:
			b.walk(n, pos)
			if n == 1:
				g.get_node("/root/Main")._screen._me = pos
		bots.append(bot)
	for until: float in SECONDS:
		while b.time < until:
			for bot: BattleBot in bots:
				bot.step(1.0 / 30.0, b.view(), b.lay)
			b.tick(1.0 / 30.0)
			if fmod(b.time, 1.0) < 0.03:
				await t.process_frame
		await t.create_timer(0.25).timeout
		await _shot(t)
	_shots.append(_shots[-1])
	b._ignite("C", 60.0)
	b.breaches["K"] = 0.2
	b.systems["shields"].hp = 0
	b.systems["w0"].hp = 1
	b._start_surge()
	b.crew[2].down = true
	b.foe.rooms["S"].hp = 0
	b.foe.rooms["E"].burn = 9.0
	b.crew[2].pos = Vector2(3.5, 2.5)
	b._shoot({"from": "foe", "gun": 0, "to": "W", "t": 0.3, "dur": 1.4})
	b._shoot({"from": "us", "slot": "w1", "gun": "lance", "to": "W", "t": 0.2, "dur": 0.8})
	await t.create_timer(0.12).timeout
	_shots.pop_back()
	await _shot(t)
	var sheet := Image.create(1920, 432 * ceili(_shots.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 960, 432), Vector2i((i % 2) * 960, (i / 2) * 432))
	DirAccess.make_dir_recursive_absolute("res://shots")
	sheet.save_png("res://shots/sheet.png")
	return "%d shots" % _shots.size()
