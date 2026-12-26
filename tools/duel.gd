extends SceneTree
## How hard are the sectors? Bots fly every ship through each: `tools/godot.sh -s res://tools/duel.gd -- [rounds=4] [skill=0.7] [ship=wren] [sector=yard] [solo]`
## Prints wins, how long it took, the hull that was left, plates used up and left, scrap found, how often a station broke, and how much of the time somebody was at the shield.


const STEP := 1.0 / 30.0          ## Half as fine as the game, twice as quick to measure.


func _initialize() -> void:
	var opt := {"rounds": "4", "skill": "0.7", "ship": "", "sector": ""}
	var solo := false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "solo":
			solo = true
		else:
			opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var rounds := int(opt.rounds)
	for ship_id: String in Ships.OURS:
		if opt.ship not in ["", ship_id]:
			continue
		for sector: String in ["yard", "embers", "picket", "gate"]:
			if opt.sector not in ["", sector]:
				continue
			var sum := {"won": 0, "time": 0.0, "hull": 0.0, "plates": 0, "scrap": 0, "broken": 0, "charges": 0, "trips": 0, "lost_out": 0, "specials": 0, "shift": 0.0}
			var stages := {}
			var by := {}
			for i in rounds:
				var f := fly(ship_id, sector, float(opt.skill), solo, i + 1)
				sum.won += int(f.result == "won")
				sum.time += f.time
				sum.shift += f.get_meta("shift")
				sum.hull += float(f.ship.hull) / f.ship.hull_max
				sum.plates += f.ship.plates
				sum.scrap += f.scrap
				sum.broken += int(f.get_meta("broken"))
				for what: String in ["charges", "trips", "lost_out", "specials"]:
					sum[what] += int(f.get_meta(what))
				for who: String in f.get_meta("by"):
					by[who] = by.get(who, 0) + f.get_meta("by")[who]
				if f.result != "won":
					var where := "%s %d" % [f.stage, f.pods_home]
					stages[where] = stages.get(where, 0) + 1
			print("%-8s %-7s won %3d%%  %4.0f s  hull %3d%%  plates %.1f  scrap %4.1f  broken %.1f  shield %.0f%%  specials %.1f  charges %.1f  trips %.1f (%.1f lost)  %s" % [ship_id, sector, 100 * sum.won / rounds, sum.time / rounds, 100 * sum.hull / rounds,
				float(sum.plates) / rounds, float(sum.scrap) / rounds, float(sum.broken) / rounds, 100.0 * sum.shift / maxf(1.0, sum.time), float(sum.specials) / rounds, float(sum.charges) / rounds, float(sum.trips) / rounds, float(sum.lost_out) / rounds, "lost at " + str(stages) if stages else ""])
			print("    hurt by ", by)
	quit()


static func fly(ship_id: String, sector: String, skill: float, solo: bool, rng_seed: int, limit := 300.0) -> Flight:
	var data: Dictionary = Ships.OURS[ship_id]
	var f := Flight.new({"id": ship_id, "hull": data.hull, "hull_max": data.hull, "fit": data.fit.duplicate(), "plates": 1}, sector, [1] if solo else [1, 2], rng_seed)
	var bots := f.crew.keys().map(func(n: int) -> FlightBot: return FlightBot.new(n, skill, rng_seed * 10 + n))
	var broken := 0
	var count := {"cell_done": 0, "out": 0, "reel": 0, "special": 0}
	var by := {}
	var shift := 0.0
	while f.result == "" and f.time < limit:
		for bot: FlightBot in bots:
			bot.step(f, STEP)
		f.tick(STEP)
		shift += STEP * int(f.at_station("shield") > 0)
		for what: Dictionary in f.fx:
			broken += int(what.k == "broken")
			if count.has(what.k):
				count[what.k] += 1
			if what.k == "hit":
				by[what.by] = by.get(what.by, 0) + int(what.dmg)
		f.fx.clear()
	f.set_meta("broken", broken)
	f.set_meta("shift", shift)
	f.set_meta("specials", count.special)
	f.set_meta("charges", count.cell_done)
	f.set_meta("trips", count.out)
	f.set_meta("lost_out", count.reel)
	f.set_meta("by", by)
	return f
