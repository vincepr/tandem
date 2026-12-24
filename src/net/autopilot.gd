class_name Autopilot extends Node
## Plays a whole journey by itself over the real connection: `-- host bot` on one side, `-- join=127.0.0.1 bot` on the other.

var mode := "run"

var _bot: BattleBot
var _battle := -1
var _wait := 1.0


func _process(dt: float) -> void:
	if Game.state != "on" or Game.view.is_empty():
		return
	var view := Game.view
	if view.phase == "battle":
		if Game.fight.is_empty() or not Game.fight.crew.has(Game.me):
			return
		if _battle != view.battles:
			_battle = view.battles
			_bot = BattleBot.new(Game.me, 0.8, Game.me)
			_bot.send = Game.send
			_bot.walk = Game.walk
		_bot.step(dt, Game.fight, ShipLayout.of(view.ship.id))
		return
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = randf_range(0.5, 1.2)
	match str(view.phase):
		"lobby":
			if Game.hosting and (not view.solo or "solo" in OS.get_cmdline_user_args()):
				Game.send({"c": "mode", "id": mode})
		"vote":
			if view.vote.done < 0 and not view.vote.picks.has(Game.me):
				Game.send({"c": "vote", "i": hash(view.vote.title) % view.vote.options.size() if randf() < 0.8 else 0})
		"shop":
			Game.send({"c": "mark", "i": randi() % view.shop.offers.size()})
			if randf() < 0.3:
				Game.send({"c": "ready", "on": true})
		"told", "end":
			Game.send({"c": "ready", "on": true})
