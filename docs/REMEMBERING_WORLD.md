# The Remembering World

Later chapters answer earlier choices. Every scene here is optional and never sets an objective.

## What to look for

| Choice | Where it returns |
| --- | --- |
| Brand's cage or dockets, IV | A market stall in IX, then a desk or a notice near the square in XV |
| Brannoc's face, IX | East of the return lift in X |
| Who stayed below the Relay, VII | The rack at the rear of the sleeper in XIII, then the west side of the camp in XVI |
| Loras's name and Merrow's sea, XI | A bell on the east side of the camp in XVI |
| Your mark on the Great Lock, IV | The King’s line when you fall, VI to XVII |
| Small jobs, games and favours, VII and IX | Somewhere in XV. Look for something you've seen before. |
| The menders' line, I to III | Red cords in V and XI, then a shelter by the road in XVII |

## Playtest route

1. Press **J**, then **L**. The page lists only the decisions you've made. **Left** and **Right** turn its pages. **L** returns to the journal.
2. Set **Guidance** to **Landmarks** in the pause menu. The arrow and distance disappear. The written objective stays, and so does any pin you place on the map.
3. Load a save with filed dockets and visit the night market. Take Brand's parcel. If you opened the Tide Cellar, there is a second crate to the west. Repeat with a broken cage and settle the bill, then look behind the notice in XV.
4. Come back to any reward with full supplies. It should wait for you.
5. Count the knots on both red cords. Set the shelter's toggles in the order you travelled. Walk in and take the bundle.
6. Fall in VI or later, with the mark kept and again with it filed off. The King knows you on one route and guesses on the other. **R** works while he is talking. He says nothing for your next two deaths in that chapter.
7. After taking something, save and reload. It should stay taken. Restart the chapter and it should be back.

## Fairness changes

- The trip-hammer and scalding steam in III, and the spikes and vents in X, leave you at one health at worst.
- Loading a checkpoint gives you at least half health. **F9** restores a quicksave exactly.
- The Ashen Key can be taken from the floor beside the trough.
- About a third of a bolt's damage passes an executioner's shield.

## Automated checks

```bash
./run-tests.sh tests/echo*.gd tests/fair_hazards.gd
```

`scripts/depth/remembrance.gd` derives every fact from the chapter that owns it. An echo stores one `echo/<id>` story flag, which rolls back with a chapter restart. To add one, write a module with `build`, `step` and `interact` and list it in `scripts/echoes/echoes.gd`.
