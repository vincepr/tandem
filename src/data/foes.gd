class_name Foes
## What flies around out there, as data. How each one behaves is in `FoeMind`, one function per kind.
##
## `r` size, `hp`, `speed`, `touch` damage when it rams the hull, `scrap` average that it leaves, `plate` chance for a hull plate.
## No shield stops a ram, neither theirs nor ours into a rock.
## Big ones (`boss`) use the hull of the same name in `Ships.THEIRS`.

const ALL := {
	"mite": {"name": "Mite", "r": 12.0, "hp": 2.0, "speed": 170.0, "touch": 1, "scrap": 0.3, "plate": 0.02, "tone": "#ff8a5c"},
	"gunner": {"name": "Gunner", "r": 20.0, "hp": 7.0, "speed": 150.0, "touch": 1, "scrap": 1.5, "plate": 0.1, "tone": "#d9546a"},
	"lancer": {"name": "Lancer", "r": 21.0, "hp": 9.0, "speed": 130.0, "touch": 1, "scrap": 2.0, "plate": 0.12, "tone": "#b06be0"},
	"mine": {"name": "Mine", "r": 17.0, "hp": 3.0, "speed": 14.0, "touch": 2, "scrap": 0.3, "plate": 0.0, "tone": "#ffb84d"},
	"nest": {"name": "Nest", "r": 36.0, "hp": 26.0, "speed": 10.0, "touch": 1, "scrap": 5.0, "plate": 0.6, "tone": "#8f6a4a"},
	"rammer": {"name": "Rammer", "r": 22.0, "hp": 11.0, "speed": 175.0, "touch": 4, "scrap": 3.0, "plate": 0.25, "tone": "#d8d2c0"},
	"jackal": {"name": "Rust Jackal", "r": 58.0, "hp": 46.0, "speed": 155.0, "touch": 2, "scrap": 16.0, "plate": 1.0, "tone": "#a5583f", "boss": true,
		"line": "A scavenger. It rams, it bites, and it brings its young."},
	"moth": {"name": "Cinder Moth", "r": 60.0, "hp": 58.0, "speed": 190.0, "touch": 2, "scrap": 18.0, "plate": 1.0, "tone": "#8d4a6b", "boss": true,
		"line": "Drawn to warm hulls. Where it has been, space burns for a while."},
	"warden": {"name": "Warden of the Gate", "r": 88.0, "hp": 95.0, "speed": 42.0, "touch": 3, "scrap": 50.0, "plate": 1.0, "tone": "#4d5f8f", "boss": true,
		"line": "Its armour turns after you and nothing goes through. Fly around it, and mind the beam."},
}
