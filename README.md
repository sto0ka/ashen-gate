# Ashen Gate

A first-person dark fantasy adventure for Linux, built with Godot 4.7.2 and Forward+ Vulkan. You play Caelen, the bell-wright who helped build the city's locks. Seven years later, the bells are tolling again and people are disappearing.

![Ashen Gate — The Sunken Court Arrival](assets/preview.png)

[Play](#play) · [All levels and return routes](#campaign-routes) · [What’s new](#whats-new) · [Campaign and screenshots](#act-i-campaign-and-screenshot-gallery) · [Chapter IV](#the-inverted-quay) · [Chapter V](#the-orchard-of-voices) · [Chapter VI](#the-register) · [Chapter VII](#the-long-relay) · [Chapter VIII](#the-grey-reach) · [Bonaval gallery](#bonaval) · [Finding your way](#finding-your-way) · [Controls](#controls)

> **Special thanks to [javierb507](https://github.com/javierb507)** for creating [Bonaval](https://github.com/javierb507/Bonaval), the 3D reconstruction of Santa María de Bonaval in Retiendas, Spain. His work made it possible to walk through the monastery in Ashen Gate. [Visit the original interactive reconstruction](https://javierb507.github.io/Bonaval/) to compare the surviving ruins with the reconstructed buildings.

## Play

```bash
./run.sh
```

The launcher uses Godot 4.7.2 if installed, otherwise the bundled Linux runtime or a one-time download of the official Linux runtime.

Read the full development post on [breesquared.com](https://breesquared.com/posts/ashen-gate/).

## Campaign routes

**Eight chapters across two acts, plus the optional Bonaval interlude.** If you have a completion checkpoint from a previous build, load it and follow the next route below. Earlier decisions carry forward. A separate quicksave before a choice lets you try another outcome.

| Chapter | Where to go | How to get back |
| --- | --- | --- |
| I · [The Sunken Court](#chapter-i--the-sunken-court) | Start a new game. Explore the Cistern and Ossuary, then cross the Bell Causeway. | The aqueduct, culvert and inspection vault loop back to the Court. |
| II · [The Bell Tower](#chapter-ii--the-bell-tower) | Enter the Bell Keep through the raised portcullis. | The south arch leads back to the Court. |
| Interlude · [Santa María de Bonaval](#santa-maría-de-bonaval--the-fourth-place-at-table) | Enter the Abbey of Two Hours from the Lower Nave. Take the blue gateway before the font. | Leave by the rose-window portal and follow the lanterns south to the blue gate. |
| III · [The Kiln of Ash](#chapter-iii--the-kiln-of-ash) | Descend the Belfry Shaft after the fight in the sanctum. | Take the Archive Service Stair to the Tower. |
| IV · [The Hollow Beyond — The Inverted Quay](#the-inverted-quay) | From the Act I checkpoint, go north through the Great Ashen Gate. | Take the arch at the foot of the Wind Stair. |
| V · [The Orchard of Voices](#the-orchard-of-voices) | Knock at the north-west Lockyard door, then use it again. | The southern arch returns to the Lockyard. |
| VI · [The Register](#the-register) | Use the north-east root stair beyond the Mother Tree. | Ride the page back to the garden and follow the Orchard exit. |
| VII · [The Long Relay](#the-long-relay) | Ride the garden lift after the Walking Press. Use the brass mailbox east of the path. | Take the mail car to the Register stop and use the arch behind it. |
| VIII · [The Grey Reach](#the-grey-reach) | Finish the relief ride, take the mail car from Junction to the Register stop and climb the east ladder. | Use the south arch behind the watch fire to return to the tram. |

**Other optional routes** include [the Stillhouse](#the-stillhouse) off the Clockwork Gallery, [the Abbey of Two Hours](#abbey-of-two-hours) inside the Tower and [the Blind Post](#the-blind-post) beneath the Foundry Rim. Each is part of its surrounding chapter. The full monastery has its own map and checkpoint.

## What's new

- **Chapter VIII opens beyond the city wall.** Explore [The Grey Reach](#the-grey-reach), probe distortions in the marsh and repair a listening station. Your choices in the Relay determine who answers. The new chapter includes the original adaptive score **Fields of Static**.

- **Chapter VII takes you underground.** Ride the mail car into [The Long Relay](#the-long-relay), work a shift in Dispatch and find out who's still answering the tubes. Includes an original adaptive score, **Between Stations**.

- **Chapter VI opens above the Orchard.** [The Register](#the-register) brings a moving cathedral press, a chapter-only weapon and an original industrial-metal score. Existing Root Stair checkpoints work.

- **Chapter V is playable from the Orchard door.** The [Orchard of Voices](#the-orchard-of-voices) remembers sounds you make. Use the trees to lead hunters away, or climb the bell walk to pick up Ilse’s signal.

- **Chapter IV opens Act II.** Step through the Great Ashen Gate into [the Inverted Quay](#the-inverted-quay). Existing Act I completion saves work. Follow the Hesk raft, find out why the evacuation records disagree and return to the workshop where Caelen first cut the lock.

- **A flooded city to explore.** Cross the Court of Seals above the bell fountain, slip through a pressure-locked culvert or find Caelen’s old inspection vault. Rafts respond to your weight. Keeper Avun follows sounds through doorways and loses track of you behind cover.
- **New ways through the Tower and Kiln.** Balance a freight bridge, lower the Charging Bridge or stop a trip-hammer long enough to push an ore cart through. Catch incoming magic with **G** and aim it at a new target.
- **Two visits to Bonaval.** Change the hour inside the fictional abbey, then step through its south gateway to explore the full monastery as a separate level. The spiral stair, cloister, sacristy and chapter house are all accessible.
- **Choices that travel with you.** Answer Torin’s rhyme, trace Pell’s order through the Stillhouse and Blind Post, or decide which rescue line to haul. The journal keeps the clues, and the survey map remembers the ground you’ve seen.
- **Movement and characters.** Caelen eases into a run, carries momentum through jumps and can correct a landing in midair. His stride follows movement relative to the floor. Seraphina has a rigged 3D model, expressive gestures and a swinging lantern. The other painted characters use sculpted surfaces that catch the light as they turn.

## Graphics

Open **Escape → Vulkan Graphics** to tune the renderer. The default uses native resolution, 4× MSAA and indirect lighting. On integrated graphics, enable **FSR (75%)** and disable **4× MSAA**, **SSR Reflections** and **Indirect Lighting**. FSR renders the world at 75% of each screen dimension and keeps the interface at native resolution.

The Court opens under moonlit clouds above the flooded quays. Look for the gold bell on the gate standards and again on the woven runner in the Tower. In the Kiln, blue light picks out the ash trail above the furnace vents.

## Act I Campaign and Screenshot Gallery

Three connected chapters follow Caelen from the flooded Court to the Great Ashen Gate. The Stillhouse, the Abbey of Two Hours and the Blind Post offer shortcuts. You can also leave the Tower for the full monastery of Santa María de Bonaval. All four excursions are optional.

![First-person view of the approach with the objective, compass and resource bars visible](assets/gallery/gameplay.png)

### Chapter I — The Sunken Court

Meet Brother Torin and Archivist Seraphina at the Gatehouse. Raise the water in the **West Cistern** to ride the rafts, then listen for Keeper Avun in the **East Ossuary**. He hunts by sound. Hold **Ctrl** to move quietly and soften short landings. Try breaking an urn across a partition. Avun can follow a crash through an archway, leaving you a window to slip past. Give him room even when he’s distracted.

For a view over the fighting, take the east stair above the fountain and follow the **Guild Aqueduct Walk** west to the Cistern. Cut a brazier’s chain to drop fire on the enemies below. On the lower route, the Tide-Lock Culvert has two ways past each gate. Listen for running water and look for brass fittings. Inside the Ossuary, a bell cord can draw Avun away.

In the northern Ossuary, look for a broken lamp and a chalk mark on the west wall. The Ward-Smith’s inspection vault rewards a closer look. Find the bolt inside and hold **E** to open a route back to the Court of Seals.

![Archivist Seraphina with her lantern in the Gatehouse](assets/gallery/seraphina.png)

Back at camp, listen for Torin to ask about a skipping rhyme. Approach his slate or stand beside him to see how Caelen can answer. You can also leave it alone. If you answer, listen during the siege and look for Torin’s name in the Kiln.

| Gatehouse Grate & Archivist Seraphina | West Cistern & Buoyant Timber Rafts |
| :---: | :---: |
| ![Gatehouse Grate](assets/ch1_gatehouse_seraphina.png) | ![West Cistern](assets/ch1_west_cistern.png) |

| East Ossuary Crypt | Court of Seals & North Portcullis |
| :---: | :---: |
| ![East Ossuary](assets/ch1_east_ossuary.png) | ![Court of Seals](assets/ch1_basin_portcullis.png) |

### Chapter II — The Bell Tower

The three wards lead to the Clockwork Gallery, Pendulum Foundry and Choir Loft. Look for the **Voltaic Tuning Fork** in the west gallery. It powers the lift here and the pump in the next chapter. The side stairs also reach the choir.

Above the nave, **Porters’ Crossing** links the Gallery to the Foundry. Read the shift board beside the east scale. A porter’s weight on one pan leaves you free to stand on the other. Breaking the red brake is quicker, but costs you the porters’ bonus.

| Lower Nave & Porters’ Crossing | Pendulum Foundry and its swinging clapper |
| :---: | :---: |
| ![Lower Nave](assets/ch2_lower_nave.png) | ![Pendulum Foundry](assets/ch2_pendulum_foundry.png) |

| Choir Loft & Harmonic Chimes | Open-Sky Belfry Sanctum — Lord Malcor |
| :---: | :---: |
| ![Choir Loft](assets/ch2_choir_loft.png) | ![Belfry Sanctum Boss](assets/ch2_belfry_boss.png) |

#### The Stillhouse

Follow the steam at the south end of the Clockwork Gallery. There are two ways through the pressure lock. Beyond it, trace the brass speaking tubes to hear what Pell did on the night of the Tithe. Listen at the bench before taking the shortcut back to the Lower Nave.

| The Stillhouse entrance | Pell’s relay |
| :---: | :---: |
| ![Steam escaping beneath the Stillhouse arch](assets/gallery/stillhouse.png) | ![Brass speaking tubes beneath the vaulted ceiling](assets/gallery/relay.png) |

<a id="bonaval"></a>

### Bonaval

![Santa María de Bonaval from the east, with the stair turret and bell gable beyond the south portal](assets/gallery/monastery-east.png)

**Architecture by [javierb507](https://github.com/javierb507/Bonaval).** The original [Bonaval viewer](https://javierb507.github.io/Bonaval/) lets you explore the monastery across different periods. Ashen Gate uses its Three.js geometry in two places. The Abbey of Two Hours borrows individual pieces for a time puzzle. The separate monastery level uses the full reconstructed building, with changes to the doors, stair turret and chapter house for first-person exploration.

The sisters’ story, the fire and Caelen’s memories are fictional. The [source credits and conversion notes](licenses/Bonaval.md) identify the original revision and explain how the game builds its Godot meshes.

#### Abbey of Two Hours

Turn right as you enter the Lower Nave and follow the east arch. Stand at the font and press **E**. Watch the gaps in the upper gallery as the hour changes. Take the south stair and look for the bell rope across the nave. You can always walk back through the entrance. Ringing the little bell opens a second way out beneath it, into the Pendulum Foundry. Remember the rhythm when you reach the hammermen’s anvil in Chapter III.

| After the fire | Before the fire |
| :---: | :---: |
| ![Bonaval in ruins](assets/gallery/bonaval-ruins.png) | ![The restored abbey and high crossing](assets/gallery/bonaval-first.png) |

| Portal from the Lower Nave | The singers’ walk |
| :---: | :---: |
| ![Four receding stone arches frame the entrance to the abbey](assets/gallery/bonaval-portal.png) | ![The upper gallery crossing beside the rose window](assets/gallery/bonaval-singers.png) |

#### Santa María de Bonaval — The Fourth Place at Table

Step through the Lower Nave’s east arch into the Abbey of Two Hours. Turn right before the font and walk through the blue gateway on the south wall. This loads a separate level with its own map, journal clues and checkpoint. Both hours lead there. To return at any time, walk out through the monastery’s rose-window portal and follow the lanterns south to the blue gate.

![The monastery from above, looking across the cloister toward the church](assets/gallery/monastery-aerial.png)

The sisters laid three places, but someone washed a fourth bowl. Look for their accounts beside the choir stalls, in the sacristy and by the cloister well. To get around the choir stalls, follow the nave west and double back along the north aisle. Follow the cloister’s east walk to the chapter house. **J** reopens the accounts. **F5** saves even a partly played sequence.

The spiral stair has a separate entrance outside, just west of the south portal. The west doors also open onto the grounds.

| South portal | North cloister |
| :---: | :---: |
| ![The rose window seen from the south road](assets/gallery/monastery-approach.png) | ![The cloister well and arcades](assets/gallery/monastery-courtyard.png) |

![View down the nave between the choir stalls toward the high altar](assets/gallery/monastery-west.png)

### Chapter III — The Kiln of Ash

From the aqueduct valve, watch the **Charging Bridge** lower. Climb the stokers’ stair and cross above the hall for a one-way descent into the Smeltery via the hopper. A hiss warns of the trip-hammer’s stroke. Time the ore cart between blows, freeze the governor for a few seconds, or follow the pipe to the steam main.

![The Charging Bridge seen from the stokers’ stair](assets/gallery/charging-bridge.png)

The Belfry Shaft drops you onto the Foundry Rim. Follow the ash footprints to the rail to see the Great Bell. The **Frozen Aqueduct** supplies water and the **Deep Smeltery** supplies slag. You need both to temper the Ashen Key. If you left the fork behind, the Archive Service Stair leads back to the Tower.

| Foundry Rim & Archivist Seraphina | Crucible Hall — The Ladle (Crucible Colossus) |
| :---: | :---: |
| ![Foundry Rim](assets/ch3_foundry_rim.png) | ![Crucible Colossus](assets/ch3_crucible_colossus.png) |

#### The Blind Post

Look south from the Frozen Aqueduct for the Watch routing table. Push the brass die or lift and release it with **G**. The lever by the entrance recalls it. Follow the model houses into Dispatch, where you can sign the order or leave it alone. If you restored the Stillhouse relay, try the receiver on the east wall. The exit returns you beneath the Foundry Rim.

Once the Watch has been diverted, look low on the houses along Tanner’s Row. Watch the neighboring bolts when you move one. A child’s drawing in Dispatch offers a clue. The bolts are optional and won’t decide what happens to the order.

| The Watch routing table | Tanner’s Row |
| :---: | :---: |
| ![The brass die and two illuminated floor plates](assets/gallery/post.png) | ![The model houses outside Dispatch](assets/gallery/row.png) |

<details>
<summary>View the end of Act I (spoiler)</summary>

![The Great Ashen Gate opens onto the Hollow Beyond](assets/ch3_great_ashen_gate.png)

</details>

### The Menders’ Line

Look for the laundry seal on the west side of the South Cloister. In the Tower, two ropes on the south wall serve different groups of survivors. Pick a line, then look for its mate at the Foundry Rim. Hold on and walk backwards to the chalk stripe.

### The Fourth Candle

There’s a loose button on a doll at the West Cistern. Look for it near the birdcage. In the Tower, stop at Malcor’s candles in the Choir Loft and listen. You can pick the thread up again at the western vessel rack under the Foundry Rim, even if you missed both clues. Walk to either end of the rack to see the choice before pressing **E**, or leave it alone. After the Gate opens, walk over to Seraphina to hear what she makes of it.

## The Inverted Quay

**Act II, Chapter IV — The Hollow Beyond.** Load your Act I completion checkpoint and walk north through the open Great Gate. If you saved at the very edge, press **E** when prompted. The arch behind you leads back to the Kiln.

![The Wind Stair approaches the Inverted Quay beneath the sky sea](assets/gallery/hollow-quay.png)

The bell gives three seconds’ warning. The Hesk raft, loose cargo and staggered enemies rise with the tide. **RMB** holds the deck in place for nine seconds. **E** on deck lets you take the name-iron for a heavier axe blow or put it down to jump higher. Watch for a way to light the east wharf. Look up after you do.

| Customs House | Bell-Slip IV |
| :---: | :---: |
| ![The lamplit departures counter at Customs](assets/gallery/hollow-customs.png) | ![The suspended barge from the north gantry](assets/gallery/hollow-barge.png) |

Visit either district first. In **Customs**, speak through the bars and compare the paperwork with what you remember of the Court. The quartermaster’s stair gives you a two-way shortcut to the high wharf. At the **Bell-Slip**, look for the paired scales and the red shackles. The lever by the entrance recalls lost ballast. The north arcade has a shortcut you can open from the vault.

Both seals open the **Lockyard** under the bell. The blue lights mark shelter when the sea pulls. Look for Caelen’s old bench in the west workshop. The final decision is permanent within that save. Knock at the Orchard door to hear the answer and make a checkpoint. Press **E** again to pass through into Chapter V. You can still explore or retrace your route to the Kiln.

![The blue shelter lights leading to the Great Lock](assets/gallery/hollow-lockyard.png)

## The Orchard of Voices

**Act II, Chapter V.** If you already knocked at the end of Chapter IV, load that checkpoint and use the door in the north-west corner of the Lockyard. Walk back through the arch at the southern end of the Orchard to return.

![The lantern path beneath the voice fruit](assets/gallery/orchard.png)

Watch the lamps on the approach. They repeat a pattern you can play on the high walk. Both stairs reach it. If you miss the signal, check **J**. Below the walk, the trees remember sound and light. Press **E** near a bough to prime a decoy. At the chorus the hunters follow the echoes. Look in the north-east corner for the Listener’s Cache.

Visit the **Grafting Hospital** to the west and the **Voice-Mill** to the east in either order. At the mill you can move the ballast, climb the galleries to the governor pins, or use the **Voltaic Tuning Fork** on the coils above the windbreaks. The bell walk gives a clue to the timing. Follow the lit branches above the north gate to the **Mother Tree** once both districts are clear.

| The bell walk above the listening trees | The Voice-Mill and its two coils |
| --- | --- |
| ![Hunters below the high walk](assets/gallery/orchard-walk.png) | ![The wind race seen from the west entrance](assets/gallery/voice-mill.png) |

![The Mother Tree and the galleries of organ pipes](assets/gallery/mother-tree.png)

In the drowned amphitheatre, watch which root lights up when the choir sings. The hospital decision changes the encounter. Keep a separate save before the Mother Tree’s final offer if you want to see both outcomes. After the bloom, listen at the root stair in the north-east to hear Seraphina and save your progress. Use the stair again to enter Chapter VI.

## The Register

**Act II, Chapter VI · Hell in Triplicate.** From an existing Orchard completion save, return to the north-east root stair and press **E**. Follow the ruled path past Seraphina’s desk, step onto the page and pull it. Ride the same page back up to revisit the Orchard.

![The garden above the Register](assets/gallery/register-pear.png)

Take **The Last Word** on the Receiving Floor. Aim at the wall behind a crowd and press **5** to pull the collectors into a single impression. Mark the floor to launch them instead. Look for glowing brass type to refill the three sockets. The seal only works in the Register. Change its key in the pause menu, where you can also soften its flash and shake.

| Receiving Floor | Furnace conveyor |
| --- | --- |
| ![The opening rush down the nave](assets/gallery/register-rush.png) | ![A press above the moving type in the Red Indexes](assets/gallery/register-index.png) |

Cross east to the **Red Indexes**. Take the balcony above the patrol or ride the furnace conveyor. Look for a backwards name before reversing the governor. The downhill crossover leads back to the Receiving Floor. Follow the supply train west and turn north.

![The Walking Press and its escort](assets/gallery/register-warrant.png)

Watch the red lanes in the **Walking Press**. Its punches can break its own chains. Ordinary weapons work on the chain guides, so an empty seal needn’t stop you. Dock the head after the press kneels, then take the garden lift at the far end. The choice you made at the Mother Tree determines who answers the roll.

**The Ink Runs Red** is an original 150 BPM score. The Orchard knock carries into the bells under the metal riff. Two synchronized 32-bar loops let the percussion and distorted strings enter during combat. The [offline score generator](tools/register_score.py) uses NumPy, SciPy and FFmpeg. The game ships with both rendered tracks.

## The Long Relay

**Act II, Chapter VII.** Load the garden checkpoint after the Walking Press. Use **E** at the brass mailbox east of the garden path, step aboard the mail car and press **E** again. You can move, look around and save while the car runs.

![The mail car at the Register stop](assets/gallery/relay-tram.png)

At **Junction**, look for an undelivered drawing before you clock in. Listen to the staff in Dispatch as you sort the carriers. The shift starts quietly enough to learn where the tools are kept.

![Dispatch before the alarm](assets/gallery/relay-dispatch.png)

In the **Pneumatic Exchange**, look for a way to steady the machinery. The west pan responds to weight and the condenser reacts to Frost. If you fall into the sump, look for the service stairs.

![Steam crossing the Exchange intake](assets/gallery/relay-exchange.png)

Follow the east line to the **Lung**. The pipes on the table mirror the ones underfoot. Listen to the wells before you commit the pressure. Who you helped earlier can change what’s possible here.

![The glass pressure tank and routing table](assets/gallery/relay-lung.png)

![The upper works from Outfall](assets/gallery/relay-shaft.png)

The relief car runs from **Outfall** back to Junction. Take the mail car to the Register stop. Use the arch to visit Seraphina’s desk in the garden for the Night Roll, or climb the east ladder to Chapter VIII.

**Between Stations** builds its rhythm from wheel clicks and pneumatic hisses. The two 80-second loops share a 96 BPM pulse so the alarm can bring in the heavier beat without restarting the music. The [score generator](tools/relay_score.py) uses NumPy, SciPy and FFmpeg. Both tracks ship with the game.

## The Grey Reach

**Act II, Chapter VIII · The wire outside the wall.** At the end of the Long Relay, ride the relief car to Junction. Board the mail car for the Register. At the stop, look east for the ladder marked **Grey Reach** and press **E**. The arch beside it still goes to the garden.

![The Grey Crown above the listening horns and the station’s rooftop receiver room](assets/gallery/reach-masthead.png)

Read Mara’s field note beside the **watch fire**. Beyond the shelter, the road splits. Recover a copper coil from the western mail wreck and a tuning reed from the eastern pump works in either order. You can visit the northern listening station early to hear the signal before repairing the transmitter.

| West · Mail wreck | East · Old Sluice-Pump Works |
| --- | --- |
| ![The wreck’s copper coil behind pockets of distorted air](assets/gallery/reach-coil.png) | ![The jammed water wheel above the flooded pump house](assets/gallery/reach-millrace.png) |

- **Listen for clicks.** Aim and press **5** or **RB** to throw an iron button. It quiets a fold for ten seconds. At the pump works it triggers the vortex instead. Wait for the discharge before crossing. Hunters hear the impact too.
- **Watch the wires.** You get 14 seconds of warning before a wire storm. Follow the compass to cover and check for **Sheltered** on the HUD. The ten-second surge passes, and the compass resumes your objective.
- **Explore above the wheel.** Try the west counterweight pan or investigate the roof brake. The high pipe bridge leads toward the sluice-keeper’s cache. Look for a postwoman’s bag back along the rail line.

![A hunter crossing the wet flats as a wire storm closes in](assets/gallery/reach-storm.png)

Fit both parts downstairs at the **listening station**. The outdoor stair on the east side leads to the glass observation room. The voices you hear depend on whom you brought home from the Relay. Listen through the call before choosing who should hear your reply. The choice is permanent within that save.

![Looking south from the observation deck across the road to the city](assets/gallery/reach-horizon.png)

Follow the wire back to the watch fire to sign the log. The southern arch takes you down to the Long Relay. You can also leave early and return to finish the crossing.

<details>
<summary>After the transmission · screenshot</summary>

![Walkers carrying lamps down the road after a broadcast](assets/gallery/reach-home.png)

</details>

**Fields of Static** is an original 75 BPM score built from bent strings, a distant reed and a heartbeat rhythm. Two synchronized 102.4-second loops carry the music from exploration into storms and combat. The [score generator](tools/reach_score.py) rebuilds both tracks.

## Finding your way

Press **Tab** to locate the gold objective ring. The compass shows horizontal distance and tells you when the target is above or below you. The map labels the main landmarks and adds each optional route when you find its entrance. Look for **Return open** when the shortcut is ready.

The survey fills in as you explore. Teal shows your floor, bronze shows higher ground and slate shows lower ground. Click explored ground to guide the compass back there. Right-click to clear the pin, or reach it to resume tracking the gold objective.

| Survey of the Court and West Cistern | From the south portal to the cloister |
| :---: | :---: |
| ![The Aqueduct Walk connects two explored areas of the Court](assets/gallery/court-survey.png) | ![Bonaval’s survey map marks the chapter house, sacristy and return gate](assets/gallery/monastery-survey.png) |

Press **J** to reread clues. **F5** saves your game and **F9** restores it, including progress on the Choir Loft chimes and Stillhouse relay. After a wrong chime, check the inscription beside the bells.

## Controls

| Input | Action |
| --- | --- |
| `WASD` / Mouse | Move / Look |
| `Shift` / `C` (`Alt`) / `Space` | Sprint / Aether Dash / Jump (coyote time + ledge mantle) |
| Hold `Ctrl` | Tread carefully for precise footing and quieter landings from short jumps. Hard falls still make noise and deal normal damage. |
| `5` / right bumper | Fire the Last Word in Chapter VI or throw an iron button in Chapter VIII. Both use the same rebindable key. |
| `1` / `2` / `3` / `4` | Runed Cleaver-Axe / Briar Arbalest / Cinder Thurible / Voltaic Tuning Fork |
| `LMB` | Attack / Fire / Hurl held object |
| `RMB` | Frost Bolt (10 Blue Mana) — freezes foes, water channels, spouts, and steam pipes |
| `MMB` / `X` | Timed Parry — negates blow, stuns attacker, restores +25 Blue Mana |
| `Q` | Telekinetic Repulse (15 Blue Mana) — wall-slams foes, reflects orbs, swings pendulum |
| `G` | Telekinetic Grasp — levitate urns/blocks/casks or **rip tower shields off Executioners** |
| Mouse wheel | Move a grasped object closer or farther away |
| `G` on an incoming spell | Catch it within 8 m. Aim and press `LMB` or `Q` within four seconds to send it back. |
| `E` | Interact (NPCs, unpicking locks, levers, valves, alchemical fonts, inscriptions) |
| `F` | Alchemical Flask (+45 HP, refilled at Alchemical Fonts) |
| `Tab` / `J` | Automap / Story Journal |
| `F5` / `F9` | Quicksave / Quickload (plus automatic milestone checkpoints) |
| `R` | Reload latest checkpoint after death |
| `Escape` | Pause & Settings Menu (sensitivity, difficulty, Vulkan graphics toggles) |

## Verification Suites

Run the campaign, physics, story and geometry checks from the repository root. Each suite gets its own temporary save directory so tests leave your playthrough untouched. Check the output for engine errors even when a suite prints PASS.

```bash
for suite in tests/*.gd; do
  XDG_DATA_HOME="$(mktemp -d)" ./run.sh --headless --script "$suite" || break
done
```
