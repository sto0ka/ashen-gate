# Ashen Gate

A first-person dark fantasy adventure for Linux and Windows, built with Godot 4.7.2 and Forward+ Vulkan. You play Caelen, the bell-wright who helped build the city's locks. Seven years later, the bells are tolling again and people are disappearing.

![Ashen Gate — The Sunken Court Arrival](assets/gallery/preview.jpg)

[Play](#play) · [All levels and return routes](#campaign-routes) · [What’s new](#whats-new) · [Campaign and screenshots](#act-i-campaign-and-screenshot-gallery) · [Chapter IV](#the-inverted-quay) · [Chapter V](#the-orchard-of-voices) · [Chapter VI](#the-register) · [Chapter VII](#the-long-relay) · [Chapter VIII](#the-grey-reach) · [Chapter IX](#the-glass-parish) · [Chapter X](#the-breach) · [Chapter XI](#the-drowned-cathedral) · [Chapter XII](#the-house-of-yesterday) · [Chapter XIII](#the-iron-pilgrimage) · [Chapter XIV](#the-fleshworks) · [Chapter XV](#the-city-that-watches) · [Chapter XVI](#the-black-expedition) · [Chapter XVII](#the-crown-of-briars) · [Chapter XVIII](#the-isle-of-two-blades) · [Bonaval gallery](#bonaval) · [Finding your way](#finding-your-way) · [Controls](#controls)

> **Special thanks to [javierb507](https://github.com/javierb507)** for creating [Bonaval](https://github.com/javierb507/Bonaval), the 3D reconstruction of Santa María de Bonaval in Retiendas, Spain. His work made it possible to walk through the monastery in Ashen Gate. [Visit the original interactive reconstruction](https://javierb507.github.io/Bonaval/) to compare the surviving ruins with the reconstructed buildings.

## Play

Playtest builds for Linux and Windows are on [itch.io](https://sto0ka.itch.io/ashen-gate). To run it from source on Linux:

```bash
./run.sh
```

The campaign runs through **Chapter XVIII, [The Isle of Two Blades](#the-isle-of-two-blades)**. After planting or wearing the crown, take the ferry beyond the knight’s field. Once the expedition has its orders, walk north past the two signal posts to the last mile marker. After the Tribunal verdict, take the north road just east of the Tribunal entrance in the square. Finished the First Engine? Take the optic lift at its north end to climb into the city. To reach the Fleshworks, load a stopped train save and look to the right of the firebox for the feed pipe. If you’ve finished the House of Yesterday, head back down the drive. The Iron Line mirror is east of the way back to Merrow. Finished the Drowned Cathedral? Take the east mirror in the crossing, just beside the north gate. If you have already held the wall, load your Breach checkpoint and board the diving bell at the north end of the rampart. Coming back from Chapter VIII? Take the night lift at the watch fire to the Glass Parish. If you already settled the Crown, look for the gate in the north wall, northwest of the House of Accounts.

The launcher uses Godot 4.7.2 if installed, otherwise the bundled Linux runtime or a one-time download of the official Linux runtime.

If Vulkan cannot open a window, try `./run.sh --rendering-method gl_compatibility`. The OpenGL renderer keeps the chapter palettes and uses simpler lighting and fog.

Read the full development post on [breesquared.com](https://breesquared.com/posts/ashen-gate/).

## Campaign routes

**Eighteen chapters across three acts, plus the optional Bonaval interlude.** If you have a completion checkpoint from a previous build, load it and follow the next route below. Earlier decisions carry forward. A separate quicksave before a choice lets you try another outcome.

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
| IX · [The Glass Parish](#the-glass-parish) | Sign the watch log and take the night lift east of the fire. | The south end of the market leads back to the lift at any time. |
| X · [The Breach](#the-breach) | Settle the Crown in the House of Accounts. Head northwest to the Breach gate in the Parish’s north wall. | Use the return lift at the south end of the wall to go back to the Glass Parish. |
| XI · [The Drowned Cathedral](#the-drowned-cathedral) | Defeat the Gate-Lord and board the diving bell on the north rampart with **E**. | Follow the glass passage south to the bell and press **E** to return to the Breach. |
| XII · [The House of Yesterday](#the-house-of-yesterday) | Settle the tide in Merrow, return to the crossing and use the mirror to the right of the cathedral gate. | Take the central mirror at the south end of the drive. If the grille is down, turn the hour with **T**. |
| XIII · [The Iron Pilgrimage](#the-iron-pilgrimage) | Settle the master’s fate. At the south end of the drive, use the **Iron Line** mirror beside the Merrow mirror. | The mirror at the rear of the sleeper leads back to the estate throughout the journey. |
| XIV · [The Fleshworks](#the-fleshworks) | Wait for the train to stop at Hoarfrost Halt. Use the feed pipe in the engine chapel. If the pump is cold, prime it with **E** first. | The south pipe in the breathing hall brings you back beside the firebox. |
| XV · [The City That Watches](#the-city-that-watches) | Settle the Mother Valve, then take the optic lift at the north end of the First Engine. | The south optic lift returns you to the First Engine at any time. |
| XVI · [The Black Expedition](#the-black-expedition) | Deliver the Tribunal verdict and take the north road on the east side of the entrance. | Walk south through the camp arch to return to Toll Street. |
| XVII · [The Crown of Briars](#the-crown-of-briars) | Settle the signal in the Glass Basin and cross the last mile to the north. | Take the south arch back to the first column. |
| XVIII · [The Isle of Two Blades](#the-isle-of-two-blades) | Settle the crown and board the north ferry beyond the cliff stone. | The south landing takes you back to the knight’s field. |

**Other optional routes** include [the Stillhouse](#the-stillhouse) off the Clockwork Gallery, [the Abbey of Two Hours](#abbey-of-two-hours) inside the Tower and [the Blind Post](#the-blind-post) beneath the Foundry Rim. Each is part of its surrounding chapter. The full monastery has its own map and checkpoint.

## What's new

- **Less standing about.** Calls and bells start sooner, storms pass quicker, and people come to you instead of waiting to be asked. The first half hour moves faster too.
- **Shields answer to the heavy blow.** Light axe swings do half their harm against a shield, and the third one breaks it.
- **The foundry on the wall fights differently.** In Chapter X the fire now walks through the room lane by lane. It glows before it burns, and it doesn't care whose side you're on.
- **The last two champions are painted**, and hold their swords like they mean it. People, animals, cloth, trees and furniture have been redone all over the game.
- **Five small faults are gone.** Among them: a gamepad trigger that stayed held after the menu, and a lift that left without you when you loaded.
- **Falling costs less.** Long speeches stay heard and hard-won work stays done: the big fights now keep a checkpoint at the door and at every step, and you never get up without at least one flask. A new game never drops you back into an old one.
- **The axe feeds the other weapons.** Every hit gives back a little green mana as well as blue.
- **The quiet roads aren't empty.** Listen on the long walks in Bonaval, XI, XII and XVIII. Some corners of VII, IX and XVII have been lived in, too.
- **Easier to read.** Signs that were half covered or buried in a wall have been moved, and none of them read backwards from behind any more. Prompts name the key you need, and a hint you haven't used comes back later. Signs, bells, lamps and pipes that used to float now hang from something.
- **Your own keys, or a gamepad.** Every action can be moved to another key or mouse button under **Controls** in the menu, and the prompts follow. Pick up a pad and they switch to its buttons.
- **Set it up for your own eyes and hands.** The new **Comfort** page has field of view, larger text, press-once running, inverted look and camera shake.
- **It finds its own pace.** If the picture the game picked at the first start is too much for your machine, it goes one step lighter and tells you. Your own choice is never changed. The orchard's leaves, and the moon's shadows on Medium, now cost less to draw and look the same.
- **Saves keep more.** Pushed blocks, dropped flasks and what you were in the middle of are still there when you load. If you save while somebody is speaking in the first three chapters, they go on from the same line.
- **What cannot be undone is asked twice.** The choices that close a door behind you now want a second press, in every chapter.
- **Old tools, new work.** Picks, a knock, frost and Grasp each find something to do in places that used to ignore them. Steam can’t be parried any more, and Repulse only breaks what stands in front of you.
- **Pick it up again after a month.** The last page of the journal says where you are, why you came, what is next and what you carry, and it opens there after a load. Up and Down jump between chapters. No names cover each other on the map.
- **No find is wasted.** Come upon healing when you need none and you get a flask for later. The count of secrets on the map is honest too.
- **People get to finish.** Ways onward wait for whoever is speaking, nobody can walk past the end of the story, and its last book can be read again.
- **One chapter leads to the next.** Last words are heard before the door opens, each ending points to the next road, and short messages wait until the chapter card has gone.
- **Nobody sees through walls.** The people in a room have work to do until they see or hear you. Walk carefully and you can watch them first. Lose them and they go back to it.
- **Three big fights use their room.** Keeper Avun, your own Echo and the Gate-Lord can each be caught out by the place they stand in. Every old way to win still works.
- **Signs belong to the streets now.** Words are carved, chalked, painted or printed on something you can walk up to, and none of them turn to follow you. The dead of the first three chapters are painted like everyone else.
- **You can hear where you are.** Steps change on boards, iron, grass and water. A blow, a shield and a stone wall no longer sound alike, everyone who speaks has a voice, and the menus and the journal answer.
- **Six rooms fight back.** In XI the water you let in is part of the fight, in XIII so is the boiler, and in XIV the hall breathes and takes everybody on the floor with it. The clock in XII, the gas lamps in XV and the glass in XVI now join in too. Watch the floor for the light that comes first.
- **The big fights play fair.** The ring on the floor is as wide as the blow that follows it, nothing that was called up can hurt you once its master has fallen, and there is no strip of floor where you can stand and wait it out.
- **People have more to say.** Go back to somebody after things have changed and you will hear something new instead of the same line.
- **You always know where to go next.** The goal at the top follows you through to the end of every chapter, and points onward after it.
- **Furniture is built, not boxed.** Crates have battens, desks have panels and tops, and what the fires brought down lies where it fell.
- **The campaign has an ending.** Once the island is settled, take the ferry home. The keeper writes down everybody who gets there, and wants to know who the lamps are for.
- **Knock on things.** **K** knocks on whatever is in front of you. Most of it is a door, a crate or a wall. In a few places somebody answers, and in one chapter you'll be asked not to. Bells, horns, dials and organ pipes sound when you touch, knock on or hit them, and a bell brings whoever stands watch.
- **Cut them short, if you must.** Doors onward wait until nobody is speaking. Before some of the big choices one press ends the speech, and the choice itself still asks for its own. The way back never waits.
- **The King is still listening.** From Chapter VI on, he may have something to say when you fall. What he says depends on what you did to the Great Lock in Chapter IV.
- **Small things come back.** Play a game, take on a kind little job, or let somebody open a door for you. Some of it won’t matter until several chapters later.
- **Every chapter looks different.** New stone, light, sky and weapons, and eighty townspeople redrawn as painted characters. A [Low preset](#graphics) keeps it playable on integrated graphics.
- **There’s something new to find in every chapter.** Get a copied seal past two different guards, watch a knight through a hole in a hedge, or cut a small mistake in one chapter and find it again two chapters later. You can walk past almost all of it. [Playtest notes for the later chapters (spoilers)](docs/LATE_CHAPTERS_PLAYTEST.md).
- **Chapter XVIII follows the west wind.** The knight’s sword was made for two hands. Sail to [the island where it broke](#the-isle-of-two-blades), recover both halves and learn who stayed behind.
- **Chapter XVII opens the hedge gate.** Recover two missing thorns in either order, face the Rust-Crowned Knight and decide what becomes of his oath. [Walk the last mile](#the-crown-of-briars).
- **Chapter XVI follows the missing expedition.** Read the first column’s signals, lure hunters with the horns and decide how to bring the survivors home. [Explore the Glass Basin](#the-black-expedition).
- **Chapter XV enters a city under martial law.** A 24-second watch and its six-second sweep govern the streets. Get past the toll, gather the witness list and steal the command seal, and face the Tribunal. [Enter the city](#the-city-that-watches).
- **Chapter XIV descends below the Hollow.** The machine that grows the train’s hearts also rents out eyes. Follow its breath through [The Fleshworks](#the-fleshworks) and decide who gets to see through them.
- **Chapter XIII takes the Iron Line north.** Cross a moving cathedral train, bring its boiler back to life and hear the passengers’ accounts before you decide what to do with the master’s ticket. [Board the train](#the-iron-pilgrimage).
- **Chapter XII lets you move between two hours of the same estate.** Grow a path across a fire, repair a clock and find out why Caelen’s master kept his name in the house. [See both hours](#the-house-of-yesterday).
- **Chapter XI takes Caelen beneath the sea.** Descend through Merrow, restore pressure in the west, rescue a family in the east and decide what the cathedral will sing. Two decisions give the chapter four endings. The new [gallery and music](#the-drowned-cathedral) cover the descent and both sides of the crossing.
- **Chapter X opens Act III on a besieged city wall at night.** In [The Breach](#the-breach), kick enemies into spikes with **Q**, drop the portcullis on the crowd and lure the Gate-Lord under a suspended capstone. Your Crown decision changes the opening. The new score, **The Last Watch**, adds percussion as the fighting starts.
- **Chapter IX brings Caelen back inside the wall.** In [The Glass Parish](#the-glass-parish), someone has been renting his face. Trace the lease through a neon-lit night market, splice street power and break into the House of Accounts.
- **Safer saves and clearer directions.** [Restart Chapter](#finding-your-way) restores the start of your visit after confirmation. The compass follows unfinished chapters when you backtrack. The Orchard root stair and clinic roof now work without a jump.
- **Chapter VIII opens beyond the city wall.** Explore [The Grey Reach](#the-grey-reach), probe distortions in the marsh and repair a listening station. Your choices in the Relay determine who answers. The new chapter includes the original adaptive score **Fields of Static**.

- **Chapter VII takes you underground.** Ride the mail car into [The Long Relay](#the-long-relay), work a shift in Dispatch and find out who's still answering the tubes. Includes an original adaptive score, **Between Stations**.

- **Chapter VI opens above the Orchard.** [The Register](#the-register) brings a moving cathedral press, a chapter-only weapon and an original industrial-metal score. Existing Root Stair checkpoints work.

- **Chapter V is playable from the Orchard door.** The [Orchard of Voices](#the-orchard-of-voices) remembers sounds you make. Use the trees to lead hunters away, or climb the bell walk to pick up Ilse’s signal.

- **Chapter IV opens Act II.** Step through the Great Ashen Gate into [the Inverted Quay](#the-inverted-quay). Existing Act I completion saves work. Follow the Hesk raft, find out why the evacuation records disagree and return to the workshop where Caelen first cut the lock.

- **A flooded city to explore.** Cross the Court of Seals above the bell fountain, slip through a pressure-locked culvert or find Caelen’s old inspection vault. Rafts respond to your weight. Keeper Avun follows sounds through doorways and loses track of you behind cover.
- **New ways through the Tower and Kiln.** Balance a freight bridge, lower the Charging Bridge or stop a trip-hammer long enough to push an ore cart through. Catch incoming magic with **G** and aim it at a new target.
- **Two visits to Bonaval.** Change the hour inside the fictional abbey, then step through its south gateway to explore the full monastery as a separate level. The spiral stair, cloister, sacristy and chapter house are all accessible.
- **The world remembers.** Brand, the Relay crews and Brannoc Tull turn up again, changed by what you did. Press **J**, then **L**, to read your decisions so far. For fewer markers, set **Guidance** to **Landmarks** in the pause menu. [Playtest route](docs/REMEMBERING_WORLD.md).
- **Choices that travel with you.** Answer Torin’s rhyme, trace Pell’s order through the Stillhouse and Blind Post, or decide which rescue line to haul. The journal keeps the clues, and the survey map remembers the ground you’ve seen.
- **Movement and characters.** Caelen eases into a run, carries momentum through jumps and can correct a landing in midair. His stride follows movement relative to the floor. The people you meet are painted. The light around them picks out their shape and they turn to face you.

## Graphics

Open **Escape → Graphics** and pick **Low**, **Medium** or **High**. A new install starts on High with a separate graphics card and on Low with integrated graphics. If you already have a settings file, your choices stay as they were.

Low draws the world at up to 75% of each screen dimension, less on a larger screen (60% at 1080p), and keeps the interface at native resolution. If the game still runs slowly it takes one step down by itself. It leaves out volumetric fog, reflections, ambient occlusion and indirect lighting. High turns all of them on and adds 4× MSAA. You can also flip any switch yourself, and the preset then reads **Custom**. OpenGL has fewer effects and uses bilinear scaling in place of FSR.

The Court opens under moonlit clouds above the flooded quays. Look for the gold bell on the gate standards and again on the woven runner in the Tower. In the Kiln, blue light picks out the ash trail above the furnace vents.

## Act I Campaign and Screenshot Gallery

Three connected chapters follow Caelen from the flooded Court to the Great Ashen Gate. The Stillhouse, the Abbey of Two Hours and the Blind Post offer shortcuts. You can also leave the Tower for the full monastery of Santa María de Bonaval. All four excursions are optional.

![First-person view of the approach with the objective, compass and resource bars visible](assets/gallery/gameplay.jpg)

### Chapter I — The Sunken Court

Listen to the chain before each toll. When Ware calls out, look at the lantern cradle on your side of the bar. What you do there can help you read the machinery in the Ossuary. When you come back with the crank, stop by Torin’s camp before heading to the gearbox.

Meet Brother Torin and Archivist Seraphina at the Gatehouse. Raise the water in the **West Cistern** to ride the rafts, then listen for Keeper Avun in the **East Ossuary**. He hunts by sound. Hold **Ctrl** to move quietly and soften short landings. Try breaking an urn across a partition. Avun can follow a crash through an archway, leaving you a window to slip past. Give him room even when he’s distracted.

For a view over the fighting, take the east stair above the fountain and follow the **Guild Aqueduct Walk** west to the Cistern. Cut a brazier’s chain to drop fire on the enemies below. On the lower route, the Tide-Lock Culvert has two ways past each gate. Listen for running water and look for brass fittings. Inside the Ossuary, a bell cord can draw Avun away.

In the northern Ossuary, look for a broken lamp and a chalk mark on the west wall. The Ward-Smith’s inspection vault rewards a closer look. Find the bolt inside and hold **E** to open a route back to the Court of Seals.

![Archivist Seraphina with her lantern in the Gatehouse](assets/gallery/seraphina.jpg)

Back at camp, listen for Torin to ask about a skipping rhyme. Approach his slate or stand beside him to see how Caelen can answer. You can also leave it alone. If you answer, listen during the siege and look for Torin’s name in the Kiln.

| Gatehouse Grate & Archivist Seraphina | West Cistern & Buoyant Timber Rafts |
| :---: | :---: |
| ![Gatehouse Grate](assets/gallery/ch1_gatehouse_seraphina.jpg) | ![West Cistern](assets/gallery/ch1_west_cistern.jpg) |

| East Ossuary Crypt | Court of Seals & North Portcullis |
| :---: | :---: |
| ![East Ossuary](assets/gallery/ch1_east_ossuary.jpg) | ![Court of Seals](assets/gallery/ch1_basin_portcullis.jpg) |

### Chapter II — The Bell Tower

Two bells keep different time in the Choir Loft. Watch their chains, then use **E** to wedge a clapper. The hunter follows the bell that still rings. You can move the wedge if the stairs get crowded.

In the west gallery, watch the shield guard and listen for the hunter behind the Moon-Clock. A thrown object can draw the hunter away from the opening. Mana crystals and flasks stay where they are if you’re already full. [Combat playtest route](docs/THINKING_ENEMY.md)

The three wards lead to the Clockwork Gallery, Pendulum Foundry and Choir Loft. Look for the **Voltaic Tuning Fork** in the west gallery. It powers the lift here and the pump in the next chapter. The side stairs also reach the choir.

Above the nave, **Porters’ Crossing** links the Gallery to the Foundry. Read the shift board beside the east scale. A porter’s weight on one pan leaves you free to stand on the other. Breaking the red brake is quicker, but costs you the porters’ bonus.

| Lower Nave & Porters’ Crossing | Pendulum Foundry and its swinging clapper |
| :---: | :---: |
| ![Lower Nave](assets/gallery/ch2_lower_nave.jpg) | ![Pendulum Foundry](assets/gallery/ch2_pendulum_foundry.jpg) |

| Choir Loft & Harmonic Chimes | Open-Sky Belfry Sanctum — Lord Malcor |
| :---: | :---: |
| ![Choir Loft](assets/gallery/ch2_choir_loft.jpg) | ![Belfry Sanctum Boss](assets/gallery/ch2_belfry_boss.jpg) |

#### The Stillhouse

Follow the steam at the south end of the Clockwork Gallery. There are two ways through the pressure lock. Beyond it, trace the brass speaking tubes to hear how Pell sent the Watch to the wrong street. Listen at the bench before taking the shortcut back to the Lower Nave.

| The Stillhouse entrance | Pell’s relay |
| :---: | :---: |
| ![Steam escaping beneath the Stillhouse arch](assets/gallery/stillhouse.jpg) | ![Brass speaking tubes beneath the vaulted ceiling](assets/gallery/relay.jpg) |

<a id="bonaval"></a>

### Bonaval

![Santa María de Bonaval from the east, with the stair turret and bell gable beyond the south portal](assets/gallery/monastery-east.jpg)

**Architecture by [javierb507](https://github.com/javierb507/Bonaval).** The original [Bonaval viewer](https://javierb507.github.io/Bonaval/) lets you explore the monastery across different periods. Ashen Gate uses its Three.js geometry in two places. The Abbey of Two Hours borrows individual pieces for a time puzzle. The separate monastery level uses the full reconstructed building, with changes to the doors, stair turret and chapter house for first-person exploration.

The sisters’ story, the fire and Caelen’s memories are fictional. The [source credits and conversion notes](licenses/Bonaval.md) identify the original revision and explain how the game builds its Godot meshes.

#### Abbey of Two Hours

Turn right as you enter the Lower Nave and follow the east arch. Stand at the font and press **E**. Watch the gaps in the upper gallery as the hour changes. Take the south stair and look for the bell rope across the nave. You can always walk back through the entrance. Ringing the little bell opens a second way out beneath it, into the Pendulum Foundry. Remember the rhythm when you reach the hammermen’s anvil in Chapter III.

| After the fire | Before the fire |
| :---: | :---: |
| ![Bonaval in ruins](assets/gallery/bonaval-ruins.jpg) | ![The restored abbey and high crossing](assets/gallery/bonaval-first.jpg) |

| Portal from the Lower Nave | The singers’ walk |
| :---: | :---: |
| ![Four receding stone arches frame the entrance to the abbey](assets/gallery/bonaval-portal.jpg) | ![The upper gallery crossing beside the rose window](assets/gallery/bonaval-singers.jpg) |

#### Santa María de Bonaval — The Fourth Place at Table

Step through the Lower Nave’s east arch into the Abbey of Two Hours. Turn right before the font and walk through the blue gateway on the south wall. This loads a separate level with its own map, journal clues and checkpoint. Both hours lead there. To return at any time, walk out through the monastery’s rose-window portal and follow the lanterns south to the blue gate.

![The monastery from above, looking across the cloister toward the church](assets/gallery/monastery-aerial.jpg)

The sisters laid three places, but someone washed a fourth bowl. Look for their accounts beside the choir stalls, in the sacristy and by the cloister well. To get around the choir stalls, follow the nave west and double back along the north aisle. Follow the cloister’s east walk to the chapter house. **J** reopens the accounts. **F5** saves even a partly played sequence.

The spiral stair has a separate entrance outside, just west of the south portal. The west doors also open onto the grounds.

| South portal | North cloister |
| :---: | :---: |
| ![The rose window seen from the south road](assets/gallery/monastery-approach.jpg) | ![The cloister well and arcades](assets/gallery/monastery-courtyard.jpg) |

![View down the nave between the choir stalls toward the high altar](assets/gallery/monastery-west.jpg)

### Chapter III — The Kiln of Ash

In the undercroft, stand beside the brass handprints and press **E** to slide one over the other. Step between them to take an impression. Bring it to Seraphina before the pour if you want to hear what she makes of it.

From the aqueduct valve, watch the **Charging Bridge** lower. Climb the stokers’ stair and cross above the hall for a one-way descent into the Smeltery via the hopper. A hiss warns of the trip-hammer’s stroke. Time the ore cart between blows, freeze the governor for a few seconds, or follow the pipe to the steam main.

![The Charging Bridge seen from the stokers’ stair](assets/gallery/charging-bridge.jpg)

The Belfry Shaft drops you onto the Foundry Rim. Follow the ash footprints to the rail to see the Great Bell. The **Frozen Aqueduct** supplies water and the **Deep Smeltery** supplies slag. You need both to temper the Ashen Key. If you left the fork behind, the Archive Service Stair leads back to the Tower.

| Foundry Rim & Archivist Seraphina | Crucible Hall — The Ladle (Crucible Colossus) |
| :---: | :---: |
| ![Foundry Rim](assets/gallery/ch3_foundry_rim.jpg) | ![Crucible Colossus](assets/gallery/ch3_crucible_colossus.jpg) |

#### The Blind Post

Look south from the Frozen Aqueduct for the Watch routing table. Push the brass die or lift and release it with **G**. The lever by the entrance recalls it. Follow the model houses into Dispatch, where you can sign the order or leave it alone. If you restored the Stillhouse relay, try the receiver on the east wall. The exit returns you beneath the Foundry Rim.

Once the Watch has been diverted, look low on the houses along Tanner’s Row. Watch the neighboring bolts when you move one. A child’s drawing in Dispatch offers a clue. The bolts are optional and won’t decide what happens to the order.

| The Watch routing table | Tanner’s Row |
| :---: | :---: |
| ![The brass die and two illuminated floor plates](assets/gallery/post.jpg) | ![The model houses outside Dispatch](assets/gallery/row.jpg) |

<details>
<summary>View the end of Act I (spoiler)</summary>

![The Great Ashen Gate opens onto the Hollow Beyond](assets/gallery/ch3_great_ashen_gate.jpg)

</details>

### The Menders’ Line

Look for the laundry seal on the west side of the South Cloister. In the Tower, two ropes on the south wall serve different groups of survivors. Pick a line, then look for its mate at the Foundry Rim. Hold on and walk backwards to the chalk stripe.

### The Fourth Candle

There’s a loose button on a doll at the West Cistern. Look for it near the birdcage. In the Tower, stop at Malcor’s candles in the Choir Loft and listen. You can pick the thread up again at the western vessel rack under the Foundry Rim, even if you missed both clues. Walk to either end of the rack to see the choice before pressing **E**, or leave it alone. After the Gate opens, walk over to Seraphina to hear what she makes of it.

## The Inverted Quay

**Act II, Chapter IV — The Hollow Beyond.** Load your Act I completion checkpoint and walk north through the open Great Gate. If you saved at the very edge, press **E** when prompted. The arch behind you leads back to the Kiln.

![The Wind Stair approaches the Inverted Quay beneath the sky sea](assets/gallery/hollow-quay.jpg)

The bell gives three seconds’ warning. Watch the brass gauges at the raft well and the freight lines overhead. When the ribbons lift, the surge is close. The Hesk raft, loose cargo and staggered enemies rise with the tide. **RMB** holds the deck in place for nine seconds. **E** on deck lets you take the name-iron for a heavier axe blow or put it down to jump higher. Watch for a way to light the east wharf. Look up after you do.

| Customs House | Bell-Slip IV |
| :---: | :---: |
| ![The lamplit departures counter at Customs](assets/gallery/hollow-customs.jpg) | ![The suspended barge from the north gantry](assets/gallery/hollow-barge.jpg) |

Visit either district first. In **Customs**, speak through the bars and compare the paperwork with what you remember of the Court. The quartermaster’s stair gives you a two-way shortcut to the high wharf. At the **Bell-Slip**, look for the paired scales and the red shackles. The lever by the entrance recalls lost ballast. The north arcade has a shortcut you can open from the vault.

Follow the chalk prints from the handcart to the **Tide Cellar** grate on the west gangplank. Ask Brand about the bonded stores before you descend. The winch on the far side opens a passage to Bell-Slip. Forcing the machinery is quick, but the Watch can hear it on the quay. You can always leave through the west grate. [Living Quay playtest](docs/LIVING_QUAY.md)

Before taking the first crossing, look for Noll and his freight. If you give him your turn, look for his handiwork on the hospital side of the Orchard approach. The spacing of the brass weights matters.

Both seals open the **Lockyard** under the bell. The blue lights mark shelter when the sea pulls. In the west workshop, try the returned lock before reading Caelen’s bench. Step to either side to turn the wheel and feel each tooth from the centre. Watch the hanging weight. The final decision is permanent within that save. Knock at the Orchard door to hear the answer and make a checkpoint. Press **E** again to pass through into Chapter V. You can still explore or retrace your route to the Kiln.

![The blue shelter lights leading to the Great Lock](assets/gallery/hollow-lockyard.jpg)

## The Orchard of Voices

**Act II, Chapter V.** If you already knocked at the end of Chapter IV, load that checkpoint and use the door in the north-west corner of the Lockyard. Walk back through the arch at the southern end of the Orchard to return.

![The lantern path beneath the voice fruit](assets/gallery/orchard.jpg)

Watch the lamps on the approach. They repeat a pattern you can play on the high walk. Both stairs reach it. If you miss the signal, check **J**. Below the walk, the trees remember sound and light. Press **E** near a bough to prime a decoy. At the chorus the hunters follow the echoes. Look in the north-east corner for the Listener’s Cache.

Visit the **Grafting Hospital** to the west and the **Voice-Mill** to the east in either order. At Bed III in the hospital, look at what the ferryman’s hand is reaching for. Watch the trees when he knocks. Return to his cot after deciding the fate of the grafts.

At the mill, catch the Chorus with the **Voltaic Tuning Fork** on the first coil. Answer on the second in the quiet, or strike a red pin in the galleries while the first coil holds the song. For a way without timing, set a millstone on each pan. Once the sails stop, draw the trapped voice through a speaking tube in the silo. Listen for the hunter’s footsteps, then slip past or redirect the voice to the opposite wall. Follow the lit branches above the north gate to the **Mother Tree** once both districts are clear.

| The bell walk above the listening trees | The Voice-Mill and its two coils |
| --- | --- |
| ![Hunters below the high walk](assets/gallery/orchard-walk.jpg) | ![The wind race seen from the west entrance](assets/gallery/voice-mill.jpg) |

![The Mother Tree and the galleries of organ pipes](assets/gallery/mother-tree.jpg)

In the drowned amphitheatre, watch which root lights up when the choir sings. The hospital decision changes the encounter. After the Echo, hear the Mother Tree’s offer and return to the prompter’s stone. Try each side to learn what it would mean to lose a voice. You can leave these rehearsals at any time. The choice at the roots is permanent, so keep a separate save to see both endings. After the bloom, listen at the root stair in the north-east to hear Seraphina and save your progress. Use the stair again to enter Chapter VI. [Orchard playtest (spoilers)](docs/ORCHARD_PLAYTEST.md)

## The Register

**Act II, Chapter VI · Hell in Triplicate.** From an existing Orchard completion save, return to the north-east root stair and press **E**. Follow the ruled path past Seraphina’s desk, step onto the page and pull it. Ride the same page back up to revisit the Orchard.

![The garden above the Register](assets/gallery/register-pear.jpg)

Take **The Last Word** on the Receiving Floor. Aim at the wall behind a crowd and press **5** to pull the collectors into a single impression. Mark the floor to launch them instead. Look for glowing brass type to refill the three sockets. The seal only works in the Register. Change its key in the pause menu, where you can also soften its flash and shake.

| Receiving Floor | Furnace conveyor |
| --- | --- |
| ![The opening rush down the nave](assets/gallery/register-rush.jpg) | ![A press above the moving type in the Red Indexes](assets/gallery/register-index.jpg) |

Cross east to the **Red Indexes**. Take the balcony above the patrol or ride the furnace conveyor. Look for a backwards name before reversing the governor. The downhill crossover leads back to the Receiving Floor. Follow the supply train west and turn north.

![The Walking Press and its escort](assets/gallery/register-warrant.jpg)

Watch the red lanes in the **Walking Press**. Its punches can break its own chains. Ordinary weapons work on the chain guides, so an empty seal needn’t stop you. Dock the head after the press kneels, then take the garden lift at the far end. The choice you made at the Mother Tree determines who answers the roll. Before you leave the hall, try the small proof press on the west side and watch the blue lamps along the wall. Back in the garden, Seraphina has a question at her desk. Use the pen to sign or the blotter to leave the line blank. You can also walk away.

**The Ink Runs Red** is an original 150 BPM score. The Orchard knock carries into the bells under the metal riff. Two synchronized 32-bar loops let the percussion and distorted strings enter during combat. The [offline score generator](tools/register_score.py) uses NumPy, SciPy and FFmpeg. The game ships with both rendered tracks.

## The Long Relay

**Act II, Chapter VII.** Load the garden checkpoint after the Walking Press. Use **E** at the brass mailbox east of the garden path, step aboard the mail car and press **E** again. You can move, look around and save while the car runs.

![The mail car at the Register stop](assets/gallery/relay-tram.jpg)

At **Junction**, look for an undelivered drawing before you clock in. Listen to the staff in Dispatch as you sort the carriers. The shift starts quietly enough to learn where the tools are kept. Talk to Dot, then talk to her again. Something you teach her now can matter in all three rooms.

![Dispatch before the alarm](assets/gallery/relay-dispatch.jpg)

In the **Pneumatic Exchange**, look for a way to steady the machinery. The west pan responds to weight and the condenser reacts to Frost. If you fall into the sump, look for the service stairs.

![Steam crossing the Exchange intake](assets/gallery/relay-exchange.jpg)

Follow the east line to the **Lung**. The pipes on the table mirror the ones underfoot. Listen twice at each well to hear where the crew disagree. Stand square to hear them again, or step to one side of the horn to answer. Only the lift controls spend pressure. After sealing the line, visit the muster and try the Dispatch tube west of the Outfall gate.

![The glass pressure tank and routing table](assets/gallery/relay-lung.jpg)

![The upper works from Outfall](assets/gallery/relay-shaft.jpg)

If you carried the drawing from Junction, look for the private post at the foot of the Outfall shaft. When a reply comes, check how it was addressed.

The relief car runs from **Outfall** back to Junction. Take the mail car to the Register stop. Use the arch to visit Seraphina’s desk in the garden for the Night Roll, or climb the east ladder to Chapter VIII. [Register and Relay playtest (spoilers)](docs/REGISTER_RELAY_PLAYTEST.md)

**Between Stations** builds its rhythm from wheel clicks and pneumatic hisses. The two 80-second loops share a 96 BPM pulse so the alarm can bring in the heavier beat without restarting the music. The [score generator](tools/relay_score.py) uses NumPy, SciPy and FFmpeg. Both tracks ship with the game.

## The Grey Reach

**Act II, Chapter VIII · The wire outside the wall.** At the end of the Long Relay, ride the relief car to Junction. Board the mail car for the Register. At the stop, look east for the ladder marked **Grey Reach** and press **E**. The arch beside it still goes to the garden.

![The Grey Crown above the listening horns and the station’s rooftop receiver room](assets/gallery/reach-masthead.jpg)

Read Mara’s field note beside the **watch fire**. Beyond the shelter, the road splits. Recover a copper coil from the western mail wreck and a tuning reed from the eastern pump works in either order. You can visit the northern listening station early to hear the signal before repairing the transmitter.

| West · Mail wreck | East · Old Sluice-Pump Works |
| --- | --- |
| ![The wreck’s copper coil behind pockets of distorted air](assets/gallery/reach-coil.jpg) | ![The jammed water wheel above the flooded pump house](assets/gallery/reach-millrace.jpg) |

- **Listen for clicks.** Aim and press **5** or **RB** to throw an iron button. It quiets a fold for ten seconds. At the pump works it triggers the vortex instead. Wait for the discharge before crossing. Hunters hear the impact too.
- **Watch the wires.** You get 14 seconds of warning before a wire storm. Follow the compass to cover and check for **Sheltered** on the HUD. The ten-second surge passes, and the compass resumes your objective.
- **Explore above the wheel.** Try the west counterweight pan or investigate the roof brake. The high pipe bridge leads toward the sluice-keeper’s cache. Look for a postwoman’s bag back along the rail line.

![A hunter crossing the wet flats as a wire storm closes in](assets/gallery/reach-storm.jpg)

Fit both parts downstairs at the **listening station**. The outdoor stair on the east side leads to the glass observation room. The voices you hear depend on whom you brought home from the Relay. Listen through the call before choosing who should hear your reply. The choice is permanent within that save. Before you reply, compare the two sounders on the east bench. Only one of them has somebody at the other end.

![Looking south from the observation deck across the road to the city](assets/gallery/reach-horizon.jpg)

Follow the wire back to the watch fire to sign the log. Take the night lift east of the fire to enter the Glass Parish. The southern arch takes you down to the Long Relay. You can also leave early and return to finish the crossing.

<details>
<summary>After the transmission · screenshot</summary>

![Walkers carrying lamps down the road after a broadcast](assets/gallery/reach-home.jpg)

</details>

**Fields of Static** is an original 75 BPM score built from bent strings, a distant reed and a heartbeat rhythm. Two synchronized 102.4-second loops carry the music from exploration into storms and combat. The [score generator](tools/reach_score.py) rebuilds both tracks.

## The Glass Parish

**Act II, Chapter IX · One face, one fare.** The night lift opens onto a street where you can buy supper, a new pair of eyes or a few hours in someone else’s name. Look for the porter at the soup stall. He knows how to get past the watch. Your broadcast in the Grey Reach determines who made it to market.

![The neon signs and umbrella carriers of the night market](assets/gallery/glass-market.jpg)

The House of Accounts stands north of the **Glass Walk**. You need two seals to get in. Start at the clinic in the west or the skyrail in the east. You can change course at any time.

| West · The Mending House | East · Line IV |
| --- | --- |
| ![The clinic front under its neon sign](assets/gallery/glass-clinic.jpg) | ![Looking through the carriage towards the terminus](assets/gallery/glass-skyrail.jpg) |

At the **Seal Market**, ask Marrow Kett about an appointment. The surgeon makes rounds, the roof has a skylight and even a watchful clerk has to deal with a broken sign. Finding the owner of the identity seal gives you another way to get it. Afterwards, try your new papers at the two posts in Lamp Square. One is a machine and one is a woman with a lamp.

At the **skyrail**, ride the carriage north to the transit seal. If the platform is too hot, follow the conduits to the shunts or climb the signal loft. The balcony above the western entrance has a shortcut back to the street.

![The House of Accounts and the Civic Saint seen from the Glass Walk](assets/gallery/glass-parish.jpg)

- **Splice a signal.** Aim at a pink-striped post and press **5** or **RB**. The grid goes down for 16 seconds and the street guards stop moving. Target a single enemy to interrupt an attack. The tool reaches 30 metres and recharges in four seconds.
- **Climb the Glass Walk.** Look for stairs on either side of the street where the market ends. Try the toll box when the grid goes dark.
- **Answer the night line.** There are two boarding courts behind the stalls. Someone in Room 41 has been awake for weeks.

The **House of Accounts** has its own power supply. The teller can explain the leases. Check the plinth and the alley behind it for halo feeds, then find the breaker out front. You have **42 seconds** to get past the ward. If the timer runs out inside, you return to the plaza without a mark on your record. A live sentry beam still records your face. Throw the breaker again to retry. Once the seals are in place, step away from the socket to make your choice. Quicksave first.

<details>
<summary>What changes when the street goes dark</summary>

![The Civic Saint breaking up and hidden lease information on the unlit signs](assets/gallery/glass-blackout.jpg)

</details>

**One Face, One Fare** is an original 120 BPM track. A glass bell repeats over a pulsing organ and synth bass. Blackouts and combat bring in the second layer of drums and distorted bass. The [score generator](tools/glass_score.py) renders both 64-second loops.

The Night Lift at the south end of the market takes you back to the watch fire at any time. For Chapter X, settle the Crown and take the north wall gate to the west of the House of Accounts.

## The Breach

**Act III, Chapter X · The wall’s last argument.** The Wardens have thrown open the lower gates and the Hollow’s tide is battering the city wall at night. Built in the spirit of *Dark Messiah of Might and Magic*, the level turns the wall itself into the weapon and treats **Repulse (`Q`)** as the kick.

![The Sable Gate and its twin watchtowers from the southern approach](assets/gallery/breach-gate.jpg)

Follow the wall north through three wards. Each has a checkpoint.

1. **The Sable Gate.** The lower ward is lined with iron spike palisades along both side walls. Hold the gate mouth against the **tide-crowd** (swarm shriekers), kick them into the spikes, or pull the gate chain lever (**E**) to drop the portcullis onto the mob for a crush kill. Once the gate is down and the yard is quiet, listen at the wall east of the arch.
2. **The Weeping Foundry.** Beyond the gate, fire vents and forge machinery flank the inner wall, guarded by shriekers and shielded **wall-breakers** (executioners). Pull the foundry winch (**E**) to purge the vent lane. You can use it against the guards or slip past them.
3. **The Last Rampart.** The narrow wall-top opens onto sheer drop-offs into the Hollow on both sides. Kick enemies over the edge, then bait **The Gate-Lord** — a shielded boss — beneath the suspended capstone and pull the capstone lever (**E**) to drop it on him.

- **Use `Q` as the kick.** Telekinetic Repulse launches enemies into the side-wall spike palisades for an instant kill or straight off the rampart into the Hollow. Use **E** on the portcullis, foundry and capstone levers, and **G** to rip shields off wall-breakers when fighting up close.
- **Chain kills with mana.** Spike and drop-off kills restore **+20 Blue Mana** and trigger style banners (**IMPALED!**, **OVER THE WALL!**, **CRUSHED!** and **THE CAPSTONE FALLS!**), letting you keep the kicks rolling instead of trading blows.

| The Weeping Foundry | The mark on the Last Rampart |
| --- | --- |
| ![Shriekers guarding the vent lanes in the Weeping Foundry](assets/gallery/breach-foundry.jpg) | ![The lit mark beneath the suspended capstone](assets/gallery/breach-rampart.jpg) |

![The Gate-Lord beside the lit strike zone, seen from the chain](assets/gallery/breach-chain.jpg)

*Captured in Godot at 1600 × 900 with Forward+ and the HUD hidden.*

If the stone misses, let it rise. Circle behind the Gate-Lord on the west side, then return along the east side and pull the chain as he crosses the impact zone. The return lift at the south end of the wall takes you back to the Glass Parish at any time.

**The Last Watch** is a 100 BPM march for the wall. Distant horns trade calls over bowed strings. When combat starts, a second layer brings in drums and rattling iron in groups of three, three and two. The [score generator](tools/breach_score.py) renders both synchronized 76.8-second loops.

## The Drowned Cathedral

**Act III, Chapter XI · Merrow.** A city lies beneath the wall, its street lamps still burning. Through the glass of the diving bell you can see the cathedral and, if you look up, something enormous passing between its towers. You can look around throughout the descent or press **E** to dock immediately.

![The submerged spires of Merrow seen through the diving bell](assets/gallery/cathedral-arrival.jpg)

Follow the dry passage to the crossing. Watch the diver outside the glass. The three sounding pipes inside can answer a knock.

| The glass passage | The crossing |
| :---: | :---: |
| ![Fish and kelp outside the glass tunnel](assets/gallery/cathedral-walk.jpg) | ![The pressure gate between the two districts](assets/gallery/cathedral-hub.jpg) |

Take the districts in either order.

- **West · Pressure Works.** Flood the basin to drive the turbine and raise the raft. For a dry crossing, explore beyond the bulkhead with Voltaic and look for a counterweight pan. The gangplank follows the raft.
- **East · Gillwrights’ Quarter.** A family is trapped behind a pressure door. Read the tide rhyme beside the bell or search the rooftops for another way in. Ask Fenn how he wants his father remembered. The two sides hear each other through the pipes, so the order you take them in changes both.

| The Pressure Works | The Gillwrights’ Quarter |
| :---: | :---: |
| ![The drained basin and West Seal beyond the raft](assets/gallery/cathedral-lock.jpg) | ![Lamplit houses beneath the sea glass](assets/gallery/cathedral-street.jpg) |

**North · The nave.** Follow the old rhyme across the galleries. The raised aisles are safe when the tide runs down the middle. Listen to Merrow before deciding what goes in the last pin of the drum. A separate **F5** save before the offering lets you revisit both decisions.

![The channel between the cathedral galleries, facing the Undertoll](assets/gallery/cathedral-nave.jpg)

**Air Between the Bells** is an original score in 6/8. Organ, bell tones and a distant whale call carry the descent. As fighting starts, the pumps divide the same six beats into groups of two and three. The [score generator](tools/cathedral_score.py) renders two synchronized 96-second loops.

## The House of Yesterday

**Act III, Chapter XII · The Guild estate.** In Merrow, a mirror opens on the east side of the crossing after you settle the tide. Through it lies the house where Caelen learned to cut keys. A fire has destroyed the roof. Turn the hour and the lamps are just being lit.

| Today | Yesterday |
| :---: | :---: |
| ![Moonlight over the burned gatehouse](assets/gallery/house-today.jpg) | ![The same clock and gate before the fire](assets/gallery/house-yesterday.jpg) |

Press **T**, your bound chapter tool key or the **right bumper** to change the house around you. You keep your position and direction. Set down anything you’re carrying first. If the other hour would put a wall in your path or remove the bridge under your feet, step clear and try again.

- **West · The horologist’s workshop.** Read the ledger and turn the regulator pins in the intact workshop. Or visit after the fire and move the fallen beam. Either route earns the brass escapement.
- **East · The conservatory.** Plant a cutting in the light of the setting sun. Come back in the moonlight to see what survived. The stone landings on either side of the upper bridge are safe places to change the hour.
- **North · The master’s rooms.** Bring the escapement and living key. Look at the same wall twice, and leave something on the small workbench while you’re there. Both decisions at the clock require confirmation. Press **F5** before deciding if you want to try the other ending.

| The glasshouse at sunset | The same view after the fire |
| :---: | :---: |
| ![Intact glasshouse, rose beds and fountain](assets/gallery/house-glass.jpg) | ![Moonlight on the ironwood and the broken gallery](assets/gallery/house-grove.jpg) |

![The brass regulator and suspended gear train in the west workshop](assets/gallery/house-regulator.jpg)

**A Waltz for an Empty Stair** runs for forty bars in 3/4. In the ruins you hear a ticking mechanism, low bowed notes and the teeth of a music box. Turning the hour brings the other players back in on the same beat. Both [original parts](tools/house_score.py) loop together every 80 seconds.

There’s an extra secret for anyone who takes a detour on the drive. The map counts it once you’ve found it.

## The Iron Pilgrimage

**Act III, Chapter XIII · The frozen wastes.** Your master had a ticket for the morning after the fire. His train is still running. Every clock on board reads 6:40.

| The glass-roofed sleeper | Beyond the windows |
| :---: | :---: |
| ![The runner through the sleeper beneath the aurora](assets/gallery/iron-sleeper.jpg) | ![The aurora over the ice from a sleeper window](assets/gallery/iron-window.jpg) |

Walk forward from the rear mirror. The snow and telegraph poles rush by on both sides. Look beyond them for the figures frozen into the gorge.

- **Sleeper.** The stove is cold on the way out. Once steam returns, come back here to warm your hands and recover health. The brass valve by the north door can send that steam to the sleeper or the engine, as often as you like. The passengers behave differently in the cold. Someone has left a drawing on a blanket.
- **Freight.** Use **G** to move both coal blocks onto the grate, or read the stoker’s log and turn the three valves with **E**. The side stairs lead to a gallery above the boiler floor.
- **Engine chapel.** Show the conductor your ticket. Listen to at least two passengers before setting the regulator. Your decision in the House changes how you set it. The last choice takes a second press to confirm.

| The signal line | The freight gallery |
| :---: | :---: |
| ![A signal lamp passing the window under the aurora](assets/gallery/iron-giant.jpg) | ![A view from the boiler catwalk](assets/gallery/iron-boiler.jpg) |

| The engine chapel | The firebox |
| :---: | :---: |
| ![The brass ribs of the engine chapel](assets/gallery/iron-aisle.jpg) | ![Organ pipes and the engine heart above the firebox](assets/gallery/iron-pipes.jpg) |

**Night Mail for the Uncounted** pairs a concertina melody with the rhythm of wheels crossing rail joints. The percussion fades as the train brakes at Hoarfrost Halt. The two [original parts](tools/iron_score.py) share a 32-bar loop at 96 BPM.

## The Fleshworks

**Act III, Chapter XIV · Below Hoarfrost Halt.** On the Iron Line you heard the engine beat. Down here, something answers.

The ribs open and close every eight seconds. The dial in the crossing and the **INHALE / EXHALE** indicator show the same cycle. You can tackle the wings in either order.

- **West lungs.** Jump between the three pistons and ride the outbreath to the balcony, or find the windway valve and take the stairs.
- **East nerve loom.** Ivory screens break the moving beams’ line of sight. Read the sight ledger or climb above the loom to find another way through.
- **First Engine.** When both wings answer, the north jaws part. Find the Tender and examine the Mother Valve on the beat. There’s a smaller plate on its south side that turns. The final choice takes a second press to confirm.

| The south approach | The Breathing Hall |
| :---: | :---: |
| ![Ivory ribs and hanging cardiac bells arching above the south approach and its glowing floor vein](assets/gallery/flesh-pipe.jpg) | ![The crossing floor dial lit for both wings as the north jaws part to reveal the First Engine](assets/gallery/flesh-hall.jpg) |

| West lungs | East nerve loom |
| :---: | :---: |
| ![Rising piston platforms beneath the vaulted ivory arches of the west lung](assets/gallery/flesh-lungs.jpg) | ![Vertical cyan nerve threads, ganglia pedestals and ivory screens in the east nerve loom](assets/gallery/flesh-loom.jpg) |

| The First Engine | The Mother Valve |
| :---: | :---: |
| ![The caged heart of the First Engine flanked by the eye-bank and the Mother Valve](assets/gallery/flesh-heart.jpg) | ![The beating heart and apprentice cradle facing the open Mother Valve on the outbreath](assets/gallery/flesh-finale.jpg) |

**The Second Sound** pairs low reeds and glass tones with a double heartbeat. The [original score](tools/flesh_score.py) runs for twelve breaths per loop, with a second layer that builds as you approach the heart.

## The City That Watches

**Act III, Chapter XV · Under martial law.** The optic lift at the north end of the First Engine carries you up through the roof of the Hollow into a city that never blinks. The watch sweeps the streets for the last **six seconds** of each **24-second cycle**. The HUD counts down the curfew, then flips to a **SWEEP** warning, and a bell rings just before the watch turns. Hold **Ctrl** to tread carefully when it does.

![The toll square under the watch towers](assets/gallery/watch-square.jpg)

The lift sets you down at the south edge of the **Square**, outside the cordon. A wounded guard keeps the toll on **Toll Street**, and the street runs north toward the Tribunal. There are four ways past him.

- **Bargain.** Ask about his knee. If you can spare a healing flask, press **E** a second time to offer it.
- **Tavern — The Last Round.** Borrow the delivery badge from under the till, then show it to the guard. He waves deliveries through.
- **Rooftop.** Take the south stair to the roof walk and descend the stairs on the far side of the cordon.
- **Drain.** Look for the cellar stairs behind the bar and follow the drain beneath the checkpoint.

| The roof walk | The watch towers |
| :---: | :---: |
| ![The rooftop route over the toll gate](assets/gallery/watch-roof.jpg) | ![Looking up through the city haze](assets/gallery/watch-sky.jpg) |

Once through, the city opens west and east. Visit either district first.

- **West · Lamplighters’ Ward.** Collect the witness list at the cellar. Put out the lamps and turn the watch-globe aside, or lower the awnings from the rooftops to get the neighbours across.
- **East · Curfew Arsenal.** Vent the boiler to disable the armoured guard, or climb the gantry and slip in through the skylight. Steal the Watch’s command seal.

| The Lamplighters’ Ward | The Curfew Arsenal |
| :---: | :---: |
| ![The lamplit ward and its ledger](assets/gallery/watch-ward.jpg) | ![The arsenal behind its curfew gate](assets/gallery/watch-arsenal.jpg) |

With both items in hand, enter the **Tribunal** through the north gate. The accused will only speak between sweeps. Hear their story and the magistrate’s before deciding what to do. The verdict takes a second press to confirm.

On the way, look for the bookbinder’s shop across from the night ferry. Its last passengers need a few seconds of darkness. Somebody is already waiting in the corner by the court wall. If Seraphina told you everything in the Kiln, she has left something for you at the filing window too.

![The Tribunal at the north end of the city](assets/gallery/watch-tribunal.jpg)

The south optic lift at the edge of the Square descends back to the First Engine at any time, so you can return to the Fleshworks and climb back without losing progress. Both endings of the Fleshworks lead here, and what Caelen did at the Mother Valve follows him into the city.

**Nine Windows** is an original 6/8 score — a toll on a shutter, an answer from the next street and a missed reply. Four 24-second patrols follow the watch cycle, and a second layer of marching boots and brushed drums enters with the sweep. The [score generator](tools/watch_score.py) renders two synchronized 96-second loops.

## The Black Expedition

**Act III, Chapter XVI · The fourth interval.** At the snow line the column’s tracks stop. Beyond the last tents, the ground is warm enough to sleep on. Someone in the buried city is answering the horns.

![The second column’s camp in the glass forest](assets/gallery/expedition-camp.jpg)

Read the field book by the tents. Its clue gives the order of the three horns. For help, climb the west stair and focus the survey lens. The answering horn will light up and the compass will point to it.

Every twelve seconds, an amber ring travels across the basin. **Stand still when it reaches you** or the glass repeats your footsteps for the hunters. The lookout is high enough to escape the wave. Ring a solved horn again to draw hunters away from your next stop.

| From the lookout | The Listening Wall |
| :---: | :---: |
| ![A view across the basin from the west platform](assets/gallery/expedition-lens.jpg) | ![The horn below the Listening Wall](assets/gallery/expedition-wall.jpg) |

Beyond the wall, find Eda and hear what happened to the first column. The brass sight on the table can find you shelter for the night, if you can watch what it does to her wrist. There’s an older way west of the towers. The two northern signal posts offer different ways home. Use the same post twice within four seconds to confirm. The south road back to the city stays open throughout.

![The suspended seed above the first column’s refuge](assets/gallery/expedition-city.jpg)

**The Fourth Interval** pairs ringing glass and a low reed with a field drum that joins during the wave and in combat. The [score generator](tools/expedition_score.py) renders both 96-second loops.

## The Crown of Briars

**Act III, Chapter XVII · The weight of iron.** The knight who waited at the mile marker has gone ahead. Behind him, a hedge has closed across the road. The woman mending the road still comes to work every morning.

![The last mile beneath the eclipse](assets/gallery/briars-road.jpg)

Look for the two waystones. **West** leads to the Iron Thorn in the hill keep. **East** leads to the Silver Thorn in the wind barrows. Either can come first. Both fit the gate to the north. There’s a tear in the hedge at head height. Look through it before you set off, and again when you have the first thorn.

In the keep, climb the southern rampart and open the postern for a shorter way back. In the barrows, kindle the pitch cairns and turn the vane, or look beneath the south yard for the root crypt.

| The burial ground | North ridge |
| :---: | :---: |
| ![The approach to the mausoleum](assets/gallery/briars-barrow.jpg) | ![The wind vane by the cloister](assets/gallery/briars-ridge.jpg) |

**Pilgrim’s Rest** restores health, both kinds of mana and up to three flasks, and writes a checkpoint. You start with one rest. Each thorn adds another, so you can save a rest for the duel. After the fight, return to the crown and use the same choice twice within four seconds to confirm.

![Pilgrim’s Rest on the road to the hedge gate](assets/gallery/briars-rest.jpg)

[The Weight of Iron](tools/briars_score.py) runs in three beats to the bar. Low strings, bells and a wordless choir follow the road. The drums join them in combat and on the knight’s field. Both parts loop together every 90 seconds.

## The Isle of Two Blades

**Act III, Chapter XVIII · A Reed in Two Hands.** The coastline cut into the crown is real. At the landing a ferry-keeper sits tying knots for a missing crew. Four knots, four people. The first time you come back, look at the pole again.

![The island road from the ferry](assets/gallery/isle-shore.jpg)

You can visit the two houses in either order. The reeds bend towards your objective. Watch the countdown on the HUD for the gale that comes every twelve seconds.

- **House of Reed, west.** Free the ferry crew to open Reed House. The tall reeds conceal you during a gale. Cut the alarm rope if you want to keep reinforcements away.
- **House of Ash, east.** Take the maple terraces up to the rope bridge. Open both louvers and let the gale feed the forge, or climb into the rafters and release the hammer. Unbar the shortcut from above for a quicker descent.

| Reed Village | Cliff Forge |
| --- | --- |
| ![The village courtyard beyond the reeds](assets/gallery/isle-village.jpg) | ![The cliff forge above the gorge](assets/gallery/isle-forge.jpg) |

Carry both halves north to meet the Last Witness. Time three parries with **X**, or step close and offer the halves with **E**. At the cliff stone, stand on the side you want and press **E** twice to confirm. The ferry stays open throughout. Once the blade is settled, look at the glass on the west side of the cliff, then listen for a bell as you come back to the landing. [Late chapters playtest (spoilers)](docs/LATE_CHAPTERS_PLAYTEST.md) Two optional discoveries on the shore road reward a slower walk back.

[A Reed in Two Hands](tools/isle_score.py) gives the flute a five-note phrase that the strings pick up as the wind rises. The drums follow the same 96-second loop, so the melody keeps its place when a fight starts.

## Finding your way

Press **Tab** to locate the gold objective ring. The compass shows horizontal distance and tells you when the target is above or below you. The map labels the main landmarks and adds each optional route when you find its entrance. Look for **Return open** when the shortcut is ready.

The survey fills in as you explore. Teal shows your floor, bronze shows higher ground and slate shows lower ground. Click explored ground to guide the compass back there. Right-click to clear the pin, or reach it to resume tracking the gold objective.

| Survey of the Court and West Cistern | From the south portal to the cloister |
| :---: | :---: |
| ![The Aqueduct Walk connects two explored areas of the Court](assets/gallery/court-survey.png) | ![Bonaval’s survey map marks the chapter house, sacristy and return gate](assets/gallery/monastery-survey.png) |

**New Game** asks for confirmation. If you quit before saving or reaching a checkpoint, **Continue** still opens your most recent save. The first checkpoint replaces the previous checkpoint. Your quicksave remains available with **F9** until you press **F5** again.

**Restart Chapter** in the pause menu restores your most recent arrival in the current chapter, including your inventory, journal and earlier decisions. Confirming replaces the automatic checkpoint and leaves the F5 save alone. A return visit starts from the progress you brought back with you. For an older save without an entry snapshot, use **Load Last Checkpoint** or cross a chapter boundary to create a new snapshot.

Press **J** to reread clues. **F5** saves your game and **F9** restores it, including progress on the Choir Loft chimes and Stillhouse relay. After a wrong chime, check the inscription beside the bells.

## Controls

These are the defaults. Change them under **Controls** in the pause or start menu.

| Input | Action |
| --- | --- |
| `WASD` / Mouse | Move / Look |
| `Shift` / `C` (`Alt`) / `Space` | Sprint / Aether Dash / Jump (coyote time + ledge mantle) |
| Hold `Ctrl` | Tread carefully for precise footing and quieter landings from short jumps. Hard falls still make noise and deal normal damage. |
| `5` / right bumper | Fire the Last Word in VI, throw an iron button in VIII, splice a signal in IX or turn the hour in XII. |
| `T` | Turn the hour in XII. |
| `1` / `2` / `3` / `4` | Runed Cleaver-Axe / Briar Arbalest / Cinder Thurible / Voltaic Tuning Fork |
| `LMB` | Attack / Fire / Hurl held object. Axe hits return 6 Blue and 2 Green Mana. |
| `RMB` | Frost Bolt (10 Blue Mana) — freezes foes, water channels, spouts, and steam pipes, and cools the hot Ashen Key |
| `MMB` / `X` | Timed Parry — negates blow, stuns attacker, restores +25 Blue Mana |
| `Q` | Telekinetic Repulse (15 Blue Mana) — wall-slams foes, reflects orbs, swings pendulum; in X, kicks foes into spike palisades and off the rampart |
| `G` | Telekinetic Grasp — levitate urns/blocks/casks or **rip tower shields off Executioners** |
| Mouse wheel | Move a grasped object closer or farther away |
| `G` on an incoming spell | Catch it within 8 m. Aim and press `LMB` or `Q` within four seconds to send it back. |
| `E` | Interact (NPCs, unpicking locks, levers — including portcullis and capstone drops in X — valves, alchemical fonts, inscriptions) |
| `K` | Knock on whatever is in front of you. It sounds like what it's made of, and anything awake nearby hears it. |
| `F` | Alchemical Flask (+45 HP, refilled at Alchemical Fonts) |
| `Tab` / `J` | Automap / Story Journal |
| `F7` / `F8` | Debug builds only — nearby combatants / Chapter IV Quay state |
| `F5` / `F9` | Quicksave / Quickload (plus automatic milestone checkpoints) |
| `R` | Reload latest checkpoint after death |
| `F11` / `Alt+Enter` | Fullscreen on or off |
| `Escape` | Pause & Settings Menu (volume, music, fullscreen, sensitivity, keys, comfort, difficulty, graphics options) |

### Gamepad

| Input | Action |
| --- | --- |
| Left stick / Right stick | Move / Look. A light touch on the left stick treads carefully. |
| `A` / `B` / `L3` | Jump / Dash / Run |
| `X` / `Y` | Use / Repulse |
| `RT` / `LT` / `R3` | Attack / Frost Bolt / Parry |
| `LB` / `RB` | Grasp / Chapter tool |
| D-pad left / right | Change weapon, or move a grasped object closer / farther away |
| D-pad up / down | Flask / Map |
| `Back` + `X` / `RB` | Journal / Knock |
| `Back` + `Y` / `B` | Quicksave / Quickload |
| `A` after death | Reload latest checkpoint |
| `Start` | Menu |

## Retaking the pictures

The pictures in this file come from fixed cameras in `tools/gallery.gd`. `OUT` must be an existing folder. Leave out `ONLY` to take them all.

```bash
OUT=/tmp/pictures ONLY=ch5_orchard,isle-forge ./run.sh --resolution 1280x720 --script tools/gallery.gd
```

## Playtest builds

`./package-itch.sh` builds the Windows and Linux downloads into `dist/itch`. The [page text](packaging/ITCH_PAGE.md) covers the itch.io settings and upload. The first run downloads the Godot export templates, about 1 GB.

For the separate Linux runtime bundle, run `./package-linux.sh` from the same commit. Check `ashen-gate-linux/version.txt` inside `dist/ashen-gate-linux.tar.gz` against `dist/itch/version.txt` before sharing it.

## Verification suites

The [island crossing](tests/isle.gd) covers old saves, both ferry trips, wind timing, discoveries and the north gate. The [village](tests/isle_village.gd), [forge](tests/isle_forge.gd) and [Witness](tests/isle_witness.gd) suites exercise the alternate routes. The [cliff story](tests/isle_story.gd) checks both endings and the earlier choices that shape them.

The [last mile](tests/briars.gd) checks migration from older saves, travel both ways, rests and two optional discoveries. The [keep](tests/briar_keep.gd) and [barrows](tests/briar_barrow.gd) cover the two thorns and their shortcuts. The [duel](tests/briar_duel.gd) checks parries, dodges, retreat and the second phase. The [oath](tests/briar_oath.gd) covers the road-mender and the final choice.

The [Black Expedition route](tests/expedition.gd) checks both verdicts, travel from older saves, the survey stairs, sound detection, decoys, the two signals and a hidden discovery.

The [City That Watches route](tests/watch.gd) checks both Mother Valve endings, the optic lift, all four ways past the toll and the south return. The [Lamplighters’ Ward](tests/watch_ward.gd), [Curfew Arsenal](tests/watch_arsenal.gd) and [Tribunal verdict](tests/watch_verdict.gd) suites cover each district’s objective and the finale checkpoint.
The [Fleshworks route](tests/flesh.gd) checks both tickets, older saves, the return pipe and the finale checkpoint. Separate suites cover [riding the pistons](tests/flesh_pistons.gd), the [lungs](tests/flesh_lung.gd), [nerve loom](tests/flesh_loom.gd) and [First Engine](tests/flesh_core.gd).
The [Iron Line route](tests/iron.gd) covers a pre-train save, both freight stairs, the chapel, a reload while braking and the return mirror. The [boiler](tests/iron_freight.gd) and [conductor](tests/iron_engine.gd) tests check both puzzle routes and both endings.

The [estate crossing](tests/house.gd), [conservatory](tests/house_crossing.gd), [workshop](tests/house_keys.gd) and [finale](tests/house_finale.gd) tests exercise both hours, protected crossings, checkpoint restores and the way back to Merrow.

The [Cathedral route test](tests/cathedral_route.gd) checks the wet and dry crossings, the organ stops and all four ending checkpoints. The [live descent test](tests/cathedral_dive.gd) checks the moving bell and hatch.

The [live siege test](tests/breach_live.gd) steers Caelen from the arrival lift with movement and action inputs while enemy AI runs. The [sky test](tests/sky_lifecycle.gd) checks that changing chapters keeps the same sky resource and resets its colours. To check GPU cleanup on a display, run `./run.sh --rendering-method gl_compatibility --script tests/sky_lifecycle.gd` and inspect the shutdown log after the pass message.

Run all suites from the repository root with `./run-tests.sh`. The runner isolates each suite’s saves, checks for engine errors even after a PASS message and reports stalled tests. Each suite has five minutes by default. To run selected checks with a longer timeout, use

```bash
TEST_TIMEOUT=600s ./run-tests.sh tests/campaign_recovery.gd tests/geometry_audit.gd
```

## Licence

Copyright © 2026 sto0ka. All rights reserved. The source is here to read, not to reuse: see [LICENSE](LICENSE). Godot Engine, the Cinzel, Caveat Brush and IM Fell English typefaces and the Bonaval geometry keep their own terms, listed in the same file.
