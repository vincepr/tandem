# Tandem: design

A co-op starship for two phones on one table. FTL's fights, stories and trading, but nobody gives orders to a crew: you **are** the crew.

## The idea in one sentence

There is always one job more than you have hands, and the best things only work if you talk.

## Pillars

1. **Four hands, five jobs.** Every fight asks for more than two people can do. Deciding what to leave undone is the game.
2. **Say it out loud.** Information is split between the phones: a key only your partner sees, a hint only you notice. Never replace talking with an icon.
3. **Hands, not menus.** Every system is worked by standing at it and doing its steps. A new weapon is a new sequence of hands, not a bigger number.
4. **The ship is the difficulty.** Layouts and slots change where the ways cross and who can help whom. That matters more than hull points.
5. **Nobody decides alone.** Course, stories and money need both. The coin makes giving in worth something.

## A fight

Real time, no pause. Losing means the hull is gone or both are down.

| Job | Where | Alone or together |
|---|---|---|
| Load weapons, step by step | weapon mounts, stores | the heavy ones together |
| Aim and fire | Gunnery | one |
| Dodge a volley | helm, with thrust pumped at the engine | two places, one after the other |
| Bring shields back faster | shield room | one |
| Fire, leaks, repairs | wherever it hurts | one, but somebody else has to cover |
| Reactor surge | valves at both ends of the ship | together, at the same moment |
| Lift the partner up | where they fell | the other one |

Fair, never random where it hurts: the enemy shows its target seconds before it fires, its dodges are announced, ours are a matter of timing.
A target is information: leave the room, dodge, or accept it.

**Enemies** each ask something else: the Jackal's harpoon ignores shields (dodge it), the Moth sets fires (one of you is a fireman), the Warden
surges the reactor (you both have to drop everything).

## Between fights

- **Map:** short branching way, 10 to 15 minutes, a guardian at the end. Shops and stories are visible, so you argue about the course.
- **Stories:** each player gets another hint. Then you vote.
- **Vote:** both agree, or the clock runs and the coin decides. The coin then changes hands. Who gives in keeps it.
- **Trader:** a thing is bought when both have marked it.
- **Slots:** light and heavy mounts, bays for modules, and the reactor's power as the limit for all of them.

## Ships

- **Wren:** one long corridor. The one to learn on.
- **Anvil:** no corridor, three mounts. Fast, but every hit strikes something useful and fire is next door at once.
- **Lantern:** a ring with two ways to everywhere, strong shields, one gun, thin hull.

## Next, in this order

1. Play it with two people. What do you shout at each other? Where is somebody bored? Those answers come before new content.
2. Unlocks: new ships by reaching the gate with the others.
3. More chains for weapons (cooling, two-place reloads, a gun that wants to be fed while it fires) and more enemies that attack the way you work: boarders, a magnet that pulls shells away.
4. Joining over Bluetooth as another transport under the same game (`src/net/game.gd`).
5. iPhone build (needs a Mac).

## Open questions

- Should the two have different abilities (engineer, gunner), or stay the same and find their roles?
- Should a journey be saved, so that it can go on tomorrow?
- Which language? All text is English for now.
