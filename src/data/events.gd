class_name Events
## The stories between the fights, as data.
##
## `notes`: two hints, one per player. Whoever plays with a phone reads theirs there alone, so they have to talk before they vote.
## An option may have `cost` (scrap) or `need` (a module that must be fitted). One of its `ends` is drawn by weight `w`; `do` is what happens:
## scrap, hull (+ or -), item ("any" or an id), plates, broken (so many stations are broken when you fly on), fight (an id in `Sectors`).
## Every event needs one option that is always open.

const ALL := {
	"pod": {
		"title": "A pod that still blinks", "place": "Drifting pod",
		"text": "An escape pod tumbles across your course. Its lamp still blinks, slowly, like somebody falling asleep. The hatch was welded shut from the outside.",
		"notes": ["Through the window you see frost on the inside. Something in there is breathing.", "The weld is fresh. Whoever closed this pod did it a few days ago, and in a hurry."],
		"options": [
			{"say": "Cut it open.", "ends": [
				{"w": 5, "text": "A mechanic falls into your arms, half frozen and furious. She patches your hull while she swears at both of you, then takes the next freighter home.", "do": {"hull": 5, "plates": 1, "scrap": 6}},
				{"w": 4, "text": "The thing in the pod had eaten the passenger long ago. You get it out of the airlock again, but not before it has bitten.", "do": {"hull": -2, "broken": 1, "scrap": 12}}]},
			{"say": "Scan it first, then decide with a clear head.", "need": "scanner", "ends": [
				{"w": 1, "text": "One heartbeat, human, slow. You warm the pod up before you open it. The passenger pays the way passengers pay out here: with parts.", "do": {"item": "any", "scrap": 10}}]},
			{"say": "Strip the outside for scrap and leave it closed.", "ends": [
				{"w": 1, "text": "Good metal, easy work. Neither of you looks through the window again.", "do": {"scrap": 14}}]},
			{"say": "Leave it alone.", "ends": [{"w": 1, "text": "The blinking gets smaller. It does not stop.", "do": {}}]}],
	},
	"toll": {
		"title": "The toll", "place": "Narrow passage",
		"text": "Two wrecks have been chained together across the only safe lane. A voice, very polite: \"Twenty for the passage. Or we could look at what you have aboard, together.\"",
		"notes": ["There is only one engine signature behind the wrecks. One ship, not a fleet.", "The chains are fixed with old mining charges. They would go off if somebody shot at them."],
		"options": [
			{"say": "Pay the twenty.", "cost": 20, "ends": [
				{"w": 3, "text": "\"A pleasure.\" The chain drops. Somebody even waves.", "do": {}},
				{"w": 1, "text": "\"You are the first in months who simply paid.\" The voice sounds touched. A crate drifts over as the chain drops.", "do": {"item": "any"}}]},
			{"say": "Shoot at the chain and run.", "ends": [
				{"w": 3, "text": "The charges go up like a string of lamps. You are through before anybody has stopped shouting, with a few new dents.", "do": {"hull": -3, "scrap": 8}},
				{"w": 2, "text": "The chain breaks. So does somebody's patience.", "do": {"fight": "jackal"}}]},
			{"say": "Refuse, and load the guns.", "ends": [{"w": 1, "text": "\"What a pity,\" says the voice, and stops being polite.", "do": {"fight": "jackal"}}]}],
	},
	"choir": {
		"title": "A choir on all channels", "place": "Singing dust",
		"text": "Inside the dust cloud every speaker aboard begins to hum the same three notes. Metal grains crawl over the hull and settle where it is damaged.",
		"notes": ["Where the grains have settled, old cracks are gone. The metal looks better than new.", "The hum is getting louder near the reactor. Your teeth hurt."],
		"options": [
			{"say": "Hold still and let it work.", "ends": [
				{"w": 5, "text": "After an hour the song ends in the middle of a bar. The hull is whole where it was broken, and a little thicker.", "do": {"hull": 7}},
				{"w": 3, "text": "The dust mends the hull, then goes on to the wiring. You leave with your ears ringing and something sparking behind the wall.", "do": {"hull": 4, "broken": 1}}]},
			{"say": "Sing back.", "ends": [
				{"w": 3, "text": "One of you is terrible at it. The dust seems to find that charming and leaves something heavy in the airlock.", "do": {"item": "any"}},
				{"w": 2, "text": "The cloud falls silent. Then something in it, much larger than dust, turns around.", "do": {"fight": "moth"}}]},
			{"say": "Fly through, scoops open.", "ends": [{"w": 1, "text": "The scoops fill with fine, singing metal. It fetches a fair price as long as nobody listens.", "do": {"scrap": 16, "hull": -1}}]}],
	},
	"twins": {
		"title": "Your own ship", "place": "Echo",
		"text": "A ship of your type lies dead ahead, dark, with your name on the hull. Its airlock stands open. The logbook in there ends tomorrow.",
		"notes": ["The last line of the log is in your partner's handwriting: \"Do not let them take the crate.\"", "The last line of the log is in your partner's handwriting: \"We should have taken the crate.\""],
		"options": [
			{"say": "Take the crate.", "ends": [
				{"w": 1, "text": "It holds exactly what you would have packed.", "do": {"item": "any"}},
				{"w": 1, "text": "It holds a part, and a beacon that has just started to call somebody.", "do": {"item": "any", "fight": "moth"}}]},
			{"say": "Take spare plates from the hull. They fit, after all.", "ends": [{"w": 1, "text": "They fit perfectly, down to the scratches.", "do": {"hull": 6}}]},
			{"say": "Turn around and never speak of it.", "ends": [{"w": 1, "text": "When you look back, its lights are on.", "do": {"scrap": 5}}]}],
	},
}
