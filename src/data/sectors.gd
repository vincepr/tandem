class_name Sectors
## The places you fly through, as data.
##
## Always the same course: bring all `pods` aboard (somebody has to go out and get them, see `Eva`), then the `boss` comes (if there is one), then the gate opens and you fly in.
## `size` radius of the place, `rocks` how many, `clouds` burning clouds, `guards` one group per pod (they sleep until you come near),
## `shut` how many pods sit in crystal that has to be shot open, `flow` [seconds, groups]: every so often one of the groups arrives, at most `most` at once.
## Now and then one of the `RARE` comes along with such a group, in any place.

const RARE := {"kind": "rammer", "chance": 0.18}

const ALL := {
	"yard": {"name": "The scrapyard", "line": "Drifting wrecks, three pods, and something that lives there.",
		"size": 2100.0, "rocks": 60, "pods": 3, "shut": 1, "boss": "jackal", "most": 5,
		"guards": [["mite", "mite", "mite"], ["gunner", "mine"], ["nest"]],
		"flow": [18.0, [["mite", "mite", "mite"], ["gunner"], ["mite", "mite", "gunner"]]]},
	"embers": {"name": "The ember field", "line": "Burning clouds and mines. Three pods, and wings in the smoke.",
		"size": 2100.0, "rocks": 26, "clouds": 18, "pods": 3, "shut": 1, "boss": "moth", "most": 5,
		"guards": [["mine", "mine", "gunner"], ["lancer", "mite", "mite"], ["nest"]],
		"flow": [18.0, [["mite", "mite", "mite", "mite"], ["mine", "gunner"], ["lancer"]]]},
	"picket": {"name": "The picket line", "line": "Lancers on watch around four pods. No big one, but no quiet either.",
		"size": 2200.0, "rocks": 48, "pods": 4, "shut": 2, "boss": "", "most": 5,
		"guards": [["lancer", "lancer"], ["gunner", "gunner"], ["lancer", "gunner"], ["nest", "mine"]],
		"flow": [17.0, [["gunner", "mite", "mite"], ["lancer"], ["mite", "mite", "mite", "mite"]]]},
	"gate": {"name": "The gate", "line": "The way out, and the one who guards it.",
		"size": 1150.0, "rocks": 12, "pods": 0, "shut": 0, "boss": "warden", "most": 3, "guards": [],
		"flow": [22.0, [["mite", "mite", "mite"], ["mite", "mite"], ["gunner"]]]},
	"jackal": {"name": "Ambush: Rust Jackal", "line": "It was waiting for you.",
		"size": 1050.0, "rocks": 16, "pods": 0, "shut": 0, "boss": "jackal", "most": 4, "guards": [], "flow": [20.0, [["mite", "mite"], ["gunner"]]]},
	"moth": {"name": "Ambush: Cinder Moth", "line": "Something in the dust has turned around.",
		"size": 1050.0, "rocks": 8, "clouds": 4, "pods": 0, "shut": 0, "boss": "moth", "most": 4, "guards": [], "flow": [20.0, [["mite", "mite"], ["mine"]]]},
}
