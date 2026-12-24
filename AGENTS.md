# Tandem (working title)

Co-op starship game for two phones, Godot 4.8, GDScript. What it should be is in `docs/design.md`.

**This file holds working rules and pitfalls only.** How things work is in the code: every class begins with a comment on its job and on how to add to it.

## Rules

- Everything that decides anything lives in `src/sim`, runs on the host alone, and knows no nodes. Screens only read `Game.view` / `Game.fight` and call `Game.send`.
- Content (ships, weapons, modules, enemies, events) is data in `src/data`. New content should not need new code, except for a new kind of step.
- Both players get the same offers. If something works differently alone, it is in the rules (`solo`), not in a screen.
- Colours carry meaning (`Look`): coral and teal are the two players, amber is about to happen, red is broken. Do not use them for decoration.
- Phone first: thumbs, landscape, nothing smaller than 14 px at 720 lines. Several fingers at once: the fight reads touches itself, `Button` only follows the first finger.

## Tools

Each says in its head how to use it: `tools/test.sh` (tests), `tools/net.sh` (two real games with a dropped line), `tools/duel.gd` (how hard the fights are),
`tools/look.gd` (one sheet of all screens), `tools/apk.sh` (Android), `tools/sound.py`, `tools/icon.gd`.

## Pitfalls

- `set_anchors_preset` keeps the old size (zero for a new node). Use `set_anchors_and_offsets_preset`.
- Bots read the key instantly and never argue. Fights that bots win narrowly are too hard for people.
- `Game.VERSION` has to change whenever rules, data or messages change: both phones compute from their own copy of the data.
