# The Thinking Enemy

## Playtest route

Start Chapter II at the Lower Nave. Save with **F5** before entering the west arch. Use **F9** to repeat an approach. In debug builds, **F7** shows the nearest enemy’s role, action and windup, and logs nearby combatants with their IDs.

1. **Read the gallery.** Approach the Moon-Clock checkpoint. Let the shrieker close while keeping the executioner and acolyte in view. Check whether you can tell who is committing to a strike and who is moving for an angle. Expect at most one nearby melee windup alongside one ranged windup.
2. **Test the response.** Back through the arch after being spotted. Watch for nearby allies turning toward the disturbance. Use the divider to break sight and compare that response with a direct charge.
3. **Watch a wounded enemy regroup.** Bring a guard under one-third health, then stop attacking. Expect a single retreat lasting about 2.6 seconds. Step back into reach and check that it can attack again.
4. **Interrupt a strike.** Wait for the melee warning, then parry with **X**. The interrupted strike should deal no delayed damage. Watch for the counter window before attacking. Replay and dodge with **C** instead.
5. **Listen at the clock.** Freeze the leaking steam pipe with **RMB**. Beyond the gear, a stalker now guards the west vault. Throw a loose object away from the opening and listen for the pursuit. A distraction buys time to pass. It won’t protect you at arm’s length.
6. **Vary your spells.** Chill a healthy guard and land a second Frost hit before the chill expires. Repeat after thawing. Expect 5 seconds, then 2.5, then 1.25. Extra Frost hits during a solid freeze do not refresh it. Wait eight seconds from the last freeze to restore its full duration, then switch to the Voltaic Fork on a wet or chilled target. Check that parrying still gives the usual opening.
7. **Manage supplies.** With full blue mana, cross the crystal in the south approach at (10, 15.7). It should stay put. Cast Frost away from it, return and check that the gain matches the missing mana. Reload and verify the pickup follows the saved state.
8. **Check persistence.** Defeat the vault stalker, save, then reload. No duplicate should spawn. Surviving enemies should have fresh combat timers. Check that the gear can still be frozen and both the vault and the return route remain usable.

## Automated checks

The squad suite checks attack slots, loss of contact, retreat and boss isolation. The resistance suite checks the two independent eight-second reset timers. The catalog suite exercises malformed data and fallback values. The integration suite verifies the gallery roster, supply caps, repeated control effects and old kill IDs. The hearing suite checks a separate stalker in the Court.

```bash
./run-tests.sh tests/thinking_enemy.gd tests/resolve.gd tests/combat_catalog.gd tests/combat_integration.gd tests/avun_hearing.gd tests/tower_guidance.gd tests/physics_magic.gd
```
