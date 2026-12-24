extends RefCounted
## Sheets of all screens, for judging the look. Run it with the Godot MCP (`run_script`); writes shots/pages.png and shots/flights.png.
## The flights are played by bots, faster than real time, up to the moments in `FLIGHTS`.

const FLIGHTS := [["yard", "wren", 3.0], ["yard", "wren", 30.0], ["embers", "lantern", 24.0], ["picket", "anvil", 20.0], ["gate", "wren", 16.0], ["gate", "wren", 21.0]]
var _shots := []


func _shot(t: SceneTree) -> void:
	for i in 3:
		await t.process_frame
	await RenderingServer.frame_post_draw
	var image := t.root.get_texture().get_image()
	image.resize(1120, 630, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	_shots.append(image)


func _sheet(path: String) -> void:
	var sheet := Image.create(2240, 630 * ceili(_shots.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1120, 630), Vector2i((i % 2) * 1120, (i / 2) * 630))
	sheet.save_png(path)
	_shots.clear()


func execute(t: SceneTree) -> Variant:
	DirAccess.make_dir_recursive_absolute("res://shots")
	t.root.size = Vector2i(1600, 900)
	await t.create_timer(0.2).timeout
	var g := t.root.get_node("Game")
	var main := t.root.get_node("Main")
	await _shot(t)
	g.sit("left")
	g.sit("pad0")
	await _shot(t)
	g.hand = 1
	g.send({"c": "mode", "id": "run"})
	await _shot(t)
	g.run._launch("wren")
	g._refresh(true)
	await _shot(t)
	g.run._open_event("pod")
	g.send({"c": "vote", "i": 0})
	await _shot(t)
	g.run.scrap = 60
	g.run.cargo = ["mortar", "drone"]
	g.run._open_shop()
	g.send({"c": "mark", "i": 1})
	await _shot(t)
	main._screen.add_child(FitPanel.new())
	await _shot(t)
	main._ask_leave()
	await _shot(t)
	main._close()
	_sheet("res://shots/pages.png")
	g.set_physics_process(false)
	for one: Array in FLIGHTS:
		g.run._launch(one[1])
		g.run._fly(one[0])
		var f: Flight = g.run.flight
		f.rng.seed = 5
		var bots := [FlightBot.new(1, 0.7, 1), FlightBot.new(2, 0.7, 2)]
		g._refresh(true)
		while f.time < one[2] and f.result == "":
			for bot: FlightBot in bots:
				bot.step(f, 1.0 / 60.0)
			f.tick(1.0 / 60.0)
			if fmod(f.time, 0.5) < 0.017:
				await t.process_frame
		main._screen._cam = f.pos
		await _shot(t)
	_sheet("res://shots/flights.png")
	g.set_physics_process(true)
	return "ok"
