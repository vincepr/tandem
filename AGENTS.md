# Tandem (working title)

Co-op starship game for two people at one PC screen, with keyboard, controllers or Android phones in their hands. Godot 4.8, GDScript. What it should be is in `docs/design.md`.

**This file holds working rules and pitfalls only.** How things work is in the code: every class begins with a comment on its job and on how to add to it.

## Rules

- Everything that decides anything lives in `src/sim` and knows no nodes. Screens read it and call `Game.send`.
- A phone is only a controller. Nothing in the rules or on the big screen may depend on one being there, and everything must be playable with a stick and three buttons.
- Content (ships, weapons, modules, foes, sectors, events) is data in `src/data`. Only a new kind of foe needs code (`FoeMind`).
- If something works differently alone, it is in the rules (`solo`), not in a screen.
- Colours carry meaning (`Look`): coral and teal are the two players, amber is about to happen, red is broken or hostile, light blue is the shield. Do not use them for decoration.
- Everything that hurts is announced first.
- Read from a sofa: nothing smaller than 14 px at 720 lines.

## Tools

Each says in its head how to use it: `tools/test.sh` (tests), `tools/net.sh` (PC and two phones for real, with a dropped line), `tools/duel.sh` (how hard the flights are),
`tools/look.gd` (sheets of all screens), `tools/apk.sh` (Android), `tools/sound.py`, `tools/icon.gd`. Start arguments of the game are listed in `src/ui/main.gd`.

## Pitfalls

- `set_anchors_preset` keeps the old size (zero for a new node). Use `set_anchors_and_offsets_preset`.
- A headless script that does not load waits forever: always go through `tools/godot.sh`, which has a time limit.
- `draw_circle` by the hundred and polygon cutting in every frame cost half the frame time. Use `Look.dot`, and keep cut shapes.
- Bots never talk or panic, but they also leave guns empty that people would use. Treat `duel.sh` as a comparison between versions, not as the truth.
- `Game.VERSION` has to change whenever the messages between PC and phone change. The phone app has to be built again then.
