extends SceneTree
## How hard are the fights? Bots play every ship against every enemy: `tools/godot.sh -s res://tools/duel.gd -- [rounds=12] [skill=0.7] [ship=wren] [solo]`
## Prints wins, how long it took, the hull that was left, and how often somebody went down.


func _initialize() -> void:
	var rounds := 12
	var skill := 0.7
	var solo := false
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("rounds="):
			rounds = int(arg.get_slice("=", 1))
		elif arg.begins_with("skill="):
			skill = float(arg.get_slice("=", 1))
		elif arg.begins_with("ship="):
			only = arg.get_slice("=", 1)
		elif arg == "solo":
			solo = true
	for ship_id: String in Ships.OURS:
		if only != "" and ship_id != only:
			continue
		for foe: String in Ships.THEIRS:
			var wins := 0
			var seconds := 0.0
			var hull := 0.0
			var downs := 0
			for i in rounds:
				var b := fight(ship_id, foe, skill, solo, i + 1)
				wins += int(b.result == "won")
				seconds += b.time
				hull += float(b.ship.hull) / b.ship.hull_max
				downs += int(b.get_meta("downs"))
			print("%-8s %-7s won %3d%%  %4.0f s  hull left %3d%%  downs %.1f" % [ship_id, foe, 100 * wins / rounds, seconds / rounds, 100 * hull / rounds, float(downs) / rounds])
	quit()


static func fight(ship_id: String, foe: String, skill: float, solo: bool, rng_seed: int) -> Battle:
	var data: Dictionary = Ships.OURS[ship_id]
	var b := Battle.new({"id": ship_id, "hull": data.hull, "hull_max": data.hull, "fit": data.fit.duplicate()}, foe, {}, solo, rng_seed)
	var bots := []
	for n: int in b.crew:
		var bot := BattleBot.new(n, skill, rng_seed * 10 + n)
		bot.send = func(cmd: Dictionary) -> void: b.command(n, cmd)
		bot.walk = func(pos: Vector2) -> void: b.walk(n, pos)
		bots.append(bot)
	var downs := 0
	var was := {}
	while b.result == "" and b.time < 400.0:
		var f := b.view()
		for bot: BattleBot in bots:
			bot.step(1.0 / 30.0, f, b.lay)
		b.tick(1.0 / 30.0)
		for n: int in b.crew:
			if b.crew[n].down and not was.get(n, false):
				downs += 1
			was[n] = b.crew[n].down
	b.set_meta("downs", downs)
	return b
