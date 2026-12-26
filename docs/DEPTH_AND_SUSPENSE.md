# Ashen Gate | What makes the next bell worth hearing?

**Design study · spoilers through XVIII · baseline f434030**\
Prepared for the next playtest. Everything proposed below is a design option. The audit combines a source review, three independent Opus story passes, Neon’s encounter and audio review, DeepSeek’s systems review, and published developer accounts. No player sessions or retention data were available for this study.

## Recommendation

**Make the player responsible for something they understand before they understand the whole world.** In the Court, a man is hammering on a bar. A woman has a very good reason to keep it closed. The player is a locksmith. Let them get their hands on the mechanism.

The campaign can build an entire argument out of that one situation. By the Breach, the player has become the person at the winch deciding who gets through. By the Isle, they can decide whether anyone should hold that power alone.

The most valuable experiment is a new version of the Court from the first bell to the first return to Torin. Keep the existing layout, enemy roster, save format and controls. Test whether players come back for Torin even when the objective points elsewhere. If that fails, rewriting another seventeen chapters would be premature.

## Where the depth is getting lost

| Observable evidence | Likely player experience | First change to test |
|---|---|---|
| The first two counts are roughly eight seconds apart. The third comes early. Ware begs for help at 10.6 seconds into the fracture. Seraphina acts at 17.2 and the bar moves at 18.6. [Court sequence](../scripts/chapters/chapter_1_court.gd#L1871) | The strongest moment of uncertainty resolves on a clock. My expert character watches somebody else do the work. | Give me a mechanical way to change who is exposed and what gets through. Keep an autonomous resolution if I do nothing. |
| Torin promises to remember at 20.2 seconds into his camp sequence. The objective commits at 24.8 and the breach follows at 27.3. [Camp](../scripts/chapters/chapter_1_court.gd#L1951) | The promise competes with instructions and an imminent attack. | Move technical detail onto the actual equipment. Give the promise a quiet reply and a later physical test. |
| Six of the last eight chapters use paired prerequisites before their climax. See the code links below. | After enough repetitions I predict the next objective before I see the room. | Change what the second task means after the first, or let me proceed with incomplete information. |
| [Echo tests](../tests/echo_matrix.gd#L2) explicitly protect enemy rosters, transitions, objectives and chapter state against mutation during echo construction. | An old decision can be acknowledged beautifully yet leave my next plan unchanged. | Preserve ambient echoes. Give the receiving chapter ownership of a few substantial consequences. |
| The [base music check](../scripts/main.gd#L1814) sees any enemy within 20 m. Several chapters then override it. | Music can announce a hidden threat or keep insisting I am in danger while I listen to a friend. | Separate what an enemy knows from what the player has reason to suspect. |
| [Torin’s rhyme](../scripts/torin_rhyme.gd#L32) already lets me chalk the words, hum or leave. The form of my answer comes back in the Kiln. | I can remember an intimate thing I did without consulting a decision log. | Use this as the reference scene. Preserve unanswered questions and silence as valid play. |

The repeated gates are [XI pressure and consent](../scripts/chapters/chapter_11_cathedral.gd#L31), [XII workshop and garden](../scripts/chapters/chapter_12_house.gd#L56), [XIV lung and loom](../scripts/chapters/chapter_14_flesh.gd#L118), [XV list and seal](../scripts/chapters/chapter_15_watch.gd#L108), [XVII two thorns](../scripts/chapters/chapter_17_briars.gd#L190) and [XVIII two halves](../scripts/chapters/chapter_18_isle.gd#L92). This counts the shape of progression, not the quality of the individual puzzles. Keep the two halves. By XVIII they should mean something.

## What shipped games teach us

These sources describe production decisions and design reasoning. They do not establish that any one technique increases campaign completion. The last column gives our own experiments.

| Developer evidence | Why it works in context | Ashen Gate experiment and limit |
|---|---|---|
| Valve, Mike Booth, [The AI Systems of Left 4 Dead, particularly slide 81](https://cdn.akamai.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf#page=81) | Valve measures intensity and distinguishes the end of a peak from actual recovery. A fight still winding down can consume the entire supposed breather. | Start Torin’s quiet scene only when the last attack or pursuit has ended. Delay discretionary reinforcements, never erase a visible enemy. Borrow the distinction, leave the co-op spawn director behind. |
| Creative Assembly, [Building Fear in Alien: Isolation](https://gdcvault.com/play/1021852/Building-Fear-in-Alien) | A creature’s senses and the player’s audiovisual understanding of the space make anticipation possible. | Let the player hear Avun investigate an incidental sound before making them choose whether to make one. Threats obey the demonstrated rule. Do not make all guards omniscient hunters. |
| Santa Monica Studio, [Building a Better Boat](https://blog.playstation.com/?p=203778) | Mimir’s stories have short exits fitted to the disembark animation and can pick up later. Listening need not compete with getting off the boat. | Let Seraphina finish one thought between lift stops. Save the last complete thought. Resume at the next quiet opportunity with a relevant pickup, never make the player wait for the lift. |
| Campo Santo, [Do You Copy?](https://www.gdcvault.com/play/1024415/Do-You-Copy-Dialog-System) | Firewatch’s developers describe moving from abundant interrupting barks toward longer conversations that can restart. | Give one exchange priority over repeatable tips. If combat changes the facts, replace the rest with an aftermath line. Never replay a dead character’s pending request. |
| CD Projekt Red, Paweł Sasko, [10 Key Quest Design Lessons](https://gdcvault.com/play/1028897/10-Key-Quest-Design-Lessons) | The talk explicitly connects emotional impact, brevity, consequence structure, novelty and production cost. | Give a mission a reversal that changes the verb. Recover a witness list, discover whose safety depends on its secrecy, then arrange testimony without exposing the route home. Reuse the same hall. |
| Guerrilla, Leszek Szczepański, [Building Non-linear Narratives in Horizon Zero Dawn, slides 16–18](https://media.gdcvault.com/gdc2017/Presentations/Szczepanski_Leszek_Building%20Non-linear.pdf#page=16) | A graph of events gives writers and designers a shared description of which scenes become possible. | Sketch the three ways to reach the gearbox before writing the lines. Branch briefly, rejoin physically, keep the meaningful difference. No new quest editor required. |
| Sucker Punch, [Ghost of Tsushima developer Q&A](https://blog.playstation.com/?p=329947) | Wind already belonged to the art direction before it became a navigation tool. Players can keep watching the world. | Let a pressure change shake the lamps along the pipe I have just charged. Keep the optional compass and accessible text. Avoid putting the same glowing trail in every district. |
| Arkane, [Harvey Smith on compelling worlds](https://www.gamedeveloper.com/design/-i-dishonored-2-i-director-harvey-smith-on-creating-compelling-worlds) | People with their own concerns give a location life beyond their reaction to the player. | Brand finishes a docket, shelters it from the tide and chooses whose papers to save. The player can exploit or help that routine. Build one legible routine before considering citywide schedules. |
| Larian, [Community Update 22](https://forums.larian.com/ubbthreads.php?Number=872944&page=all&ubb=showflat) | Who enters a conversation affects which proficiencies and responses are available. | A mute Caelen can demonstrate a signature by cutting its pattern. An interpreter can challenge what he means. Give silence its own opportunity and cost. Avoid a new stat sheet. |
| Mobius Digital, [Sparking Curiosity-Driven Exploration, slide 15](https://media.gdcvault.com/GDC%2B2021/beachum_gdc_2021%281%29.pdf#page=15) | Outer Wilds makes understanding itself a means of progress. This independent game is especially relevant to our locks. | Let a returning player operate a bypass by recognizing a pattern before reading the clue. Validate the action, never whether they opened a journal. Keep an accessible conventional route. |
| Naughty Dog, [The Last of Us Part II and chronology](https://blog.playstation.com/2025/07/08/introducing-the-last-of-us-part-ii-remastered-chronological-experience-out-today/) | The studio describes deliberately ordering perspectives and memories to affect how motives are interpreted. | Let the player condemn Varrow, discover evidence of care and then find evidence of complicity. Make each interpretation useful before overturning it. Avoid interrupting play with explanatory flashbacks. |

A useful check on this research is the [Przybylski, Rigby and Ryan review of game motivation](https://selfdeterminationtheory.org/SDT/documents/2010_PrzybylskiRigbyRyan_ROGP.pdf). For each significant encounter ask three questions. Could I pursue a plan of my own? Did I become better at reading the world? Did somebody care how I did it? Our current tests are strongest on whether the door opens. Those three questions require people at the keyboard.

## The first twenty minutes

These are target beats, not measured playtimes. Advance them by events. A curious player may spend the entire session in the Cistern.

### Arrival and discrepancy · roughly 0–3 minutes

Torin is repairing a strap with one hand. He stops when he recognises Caelen. Give the player the opportunity to pass him. Seraphina counts. The chain at the grate takes the strain just before each normal toll. On the third, the sound arrives before the chain moves. Torin loses a word. The player now has a measurable reason to distrust the bell.

Keep the witness who calls Caelen an exile. Cut any second explanation of the bell until something has demonstrated the damage. The first useful question is simple. *What did that sound take from him?*

### The bar · 3–6 minutes

Ware is already the man who left an unfired arbalest at the shrine and signed the note ([Court, lines 116–117](../scripts/chapters/chapter_1_court.gd#L116)). Let his decision to spare the crowd help the player now.

1. Show the slipping ratchet and its bright worn tooth through the grille. Ware pushes his lantern under the bar. Seraphina braces the winch. Her warning stays short. “If I lift it, they follow him in.”
2. **Lift early.** Use the near-side release. Ware gets the lantern and his warning through. The pursuers have a clear line into the room. His lantern later illuminates a physical way around the seated watchmen.
3. **Brace.** Jam the ratchet with a loose block, using the existing object handling if available or a hand-operated catch. The gap stays narrow. Ware can pass the lantern but the pursuit stays outside until the collapse. The mechanism remains jammed, costing the player the easy return until they pull the block out from the other side.
4. **Do nothing or arrive late.** Seraphina makes her existing decision. Preserve the collapse and default encounter. Her choice is hers. Nobody reproaches the player for missing an unseen prompt.

**Editorial constraint.** Ware dies in the current collapse and has a later echo. In the small prototype, telegraph the arch breaking before the player acts and make the promise explicitly about passing the lantern. Never advertise “Save Ware” and kill him regardless. If testers consistently believe saving him was the promise, either build his survival route with a living replacement for his echo or cut the apparent rescue choice.

Prototype the lantern handoff and one alternate outcome first. The brace is a second experiment if players understand the first. Freeze no camera. Disable the countdown while paused. Provide a generous hold or toggle option. Commit the result once before moving collision. If a player runs past, retain the existing reconciliation path.

### The promise · 6–9 minutes

Move the objective registration ahead of the camp interruption. Put the directions where players use them, on a ram with no water, a square socket with no crank, and an arrow scratched on the loose handle. Keep Torin’s promise to meet at the gearbox. Let the player choose chalk, humming or no answer as today. Avoid a second tutorial over the moment he remembers Agna.

A short exchange to test, with the slate visible:

> **Torin** — Write it big.\
> **Caelen** — Your eyes?\
> **Torin** — No. I want to see it from the other side of the room.

If you turn around after leaving, he is already testing the distance. That action is the end of the exchange. No journal translation is needed.

### The Ossuary · 9–16 minutes

The player hears a loose ring drop. Avun turns away from the path he was keeping. Leave enough time to watch where he goes. A thrown urn, the existing bell cord and a careful crossing are now three ways to apply a rule the player has seen.

The existing [blackout](../scripts/chapters/chapter_1_court.gd#L2022) already has positional stingers at two seats and an executioner reinforcement. Preserve those. Before the crank comes free, the same two seats scrape under pressure. Seen in Ware’s light, their seat pins are connected to the crank. The player can jam one, move a noisemaker to draw Avun away, or trust their combat skill. Leave the chalk-marked bypass accessible to someone who already knows it. On failure, the scraping seat should explain what happened.

### The return · 16–20 minutes

Let the player see Torin’s abandoned bowl and hear a failed attempt at the rhyme. Hold the next optional bark. At the gearbox he has put his hand in the square socket to remember why he came.

- Chalk route — he copied the shape of the crank beneath Agna’s name. He braces it for you.
- Hummed route — he keeps the beat while you turn. The beat marks a safe interval in the machinery.
- Silence — he has wedged his boot under the ratchet. It works. He solved something without us.
- Cistern first — arrive to pressure already in the ram. Use the same hand gesture to signal the imminent stroke. Do not refer to an earlier dry return.
- Straight to the gearbox — the reunion stands on its own. The bowl adds dread for people who passed the camp.

Keep the existing siege and the rhyme’s later outcome. If a player stops to check on him, let the room stay quiet long enough for the gesture to finish.

## A campaign a player can explain to a friend

**The personal question** — Can I trust the woman who kept the list, and can she trust the man who built the lock?\
**The mystery** — What happens to someone whose name travels through a lock?\
**The final decision** — Who gets to commit another person to a duty?

Keep one immediate uncertainty and one distant promise alive. Pay off something at each departure. A train ticket or letter can show the route onward after the current relationship has moved.

### Seraphina and the last column

Seraphina wants to ask why in the [Court](../scripts/chapters/chapter_1_court.gd#L1937). In the [Kiln](../scripts/chapters/chapter_3_kiln.gd#L148), she admits substituting a family for her sister. Caelen’s [hidden notch](../scripts/chapters/hollow_lockyard.gd#L338) was his attempt to interfere. Both decided for other people. The emotional payoff is that each must eventually ask permission.

The line to build around is already there. Seraphina remembers drawing a moving infant’s thumb twice. Make the double thumb a mark the player can recognise on brass. First it looks like a forgery. Then it identifies the child. Finally it proves who drew the original list. No character needs to lecture about bureaucracy.

- **VI, a quiet offer.** At the Night Roll she turns the pen around, point toward herself. Caelen can sign, leave the space blank or walk away. She blots a blank line just as carefully as a signature. This is an optional return. “Never met here” remains its own state.
- **X, a reversal.** The woman who asked for an open gate now needs it shut. After the portcullis falls, let a late knock come through the side. Reuse the Court’s ratchet. If Caelen admits stragglers, she asks which names may be recorded. Give an unnamed arrival a practical role, such as holding the winch. If he keeps it closed, let him guide them by tapping the safe route on the pipe. Silence leaves the default encounter intact.
- **XV, a cost.** Her signed account includes his notch. Present it to Rusk to draw the Watch’s attention onto the two authors, buying time for the neighbours. Withhold it and use the existing protection route. Filing costs a safe, anonymous passage for Caelen. No variant may expose a private Hesk record. Preserve Witness and Seal as the actual verdict.
- **XVIII, an answer.** A message arrives at the cliff before the mainland letter. “When you cut it, whose name did you have in mind?” Let the player lay down the file, turn the sword to show the join, or put the tools away. She sends back a page with a place for her own name first. If she never got the confession, the page bears her official stamp instead. No compulsory reconciliation.

Keep Seraphina remote after X. Let Ilse challenge Caelen’s account when she speaks for him. If Ilse is rooted, give her sister the same amount of dramatic space, including the right to be angry. A silent player character should still initiate consequential actions.

### The master’s promise

The [Breach](../scripts/chapters/chapter_10_breach.gd#L571) suggests people arrive somewhere. Let the player investigate that claim. In [Merrow](../scripts/chapters/cathedral_nave.gd#L595), a volunteered name works differently from a stolen one. In [Yesterday](../scripts/chapters/house_testimony.gd#L560), Varrow appears to have saved a child by substituting himself. In the [Fleshworks](../scripts/chapters/flesh_core.gd#L460), Caelen learns his childhood practice locks became templates for hearts.

**Proposed reveal, subject to canon review.** Varrow kept promising an apprentice and delivering the boy’s work in his place. The first substitution saved Caelen. The next thirty years of them powered an industry. A player who wants to defend him and a player who wants to condemn him should be able to point at the same evidence.

Make the evidence manipulable. In XII the player cuts a ward and leaves a small error. In XIV they turn the plate, see the same error beneath Varrow’s mark, and use it to hold the valve through one missed breath. The Keep route has the existing delivery note. The Burn route has the matching socket and a rubbing on the opposite face. Both support the inference. Preserve the different evidence. Let the Tender wait until the player touches the mark before responding.

At the cliff, give the sword one job before promising XIX. A ferry brake slips. **Mend** allows Caelen to span the mechanism with one blade and personally hold it while the crew cross. He has control but cannot go first. **Share** lets the two houses pin opposite ratchets. Caelen crosses between them while trusting both to hold. Let the Witness cover an absent helper. The sound of the first gate returns, this time at the expected interval. A final traveller makes it through. Only then deliver the mainland letter. This resolves the present journey without settling the entire mythology.

### Continuity work before recording or expanding dialogue

| Check | Evidence and editorial decision needed |
|---|---|
| Pip | [Vigil](../scripts/hesk_vigil.gd#L118) and the Kiln use feminine references. [Train](../scripts/chapters/iron_engine.gd#L404) and [Tribunal](../scripts/chapters/watch_verdict.gd#L441) use masculine ones. Pick one continuity, preferably the established opening account. Check every subtitle, plaque and journal variant. |
| Mara | [Vessel](../scripts/hesk_vigil.gd#L146) to train passenger needs a perceptible bridge. If the Hollow returns people, let us recognise a vessel’s dent in a passenger’s hand before she explains. Keep the private version anonymous. |
| Dates | [Seven years](../scripts/main.gd#L271), [forty nights](../scripts/chapters/hollow_lockyard.gd#L338) and three days since the writ can describe separate events. Label the start and end of each in the writers’ timeline. The [700-year-old copyist](../scripts/chapters/cathedral_nave.gd#L820) needs an explicit link to the House or a distinction between Varrow and his predecessor. Avoid inventing immortality just to repair a date. |
| Private knowledge | Track who actually witnessed an act. Never let a remote NPC know a private choice simply because a global flag exists. Distinguish what happened from what someone heard. |

## Eighteen chapters, eighteen different demands

Each row below proposes **one change** on existing ground. Prioritize substitutions for current tasks. Do not stack all of these on top of the current running time.

| Chapter | Player’s problem | Playable change and consequence |
|---|---|---|
| I · Court | What can I get through the bar? | Alter Ware’s handoff. Come back to find out whether Torin remembered. |
| II · Tower | Which bell is telling the truth? | Hear the same sequence from the nave and the loft. A delayed mechanical echo betrays a false strike. Silence its clapper to cross while the hunter listens elsewhere. The conventional route stays open. |
| Bonaval | Who washed the fourth bowl? | Keep this a sheltered interlude. Allow laying a fourth place before reading the accounts. The sound of a chair on stone is enough acknowledgement. No combat reward. |
| III · Kiln | Was a child deliberately counted twice? | Overlay two impressions against the furnace glow. Let the player recognise the moving thumb before Seraphina admits it. Confront her early or let her volunteer it. |
| IV · Quay | Who gets dry passage? | Give the first crossing of the Tide Cellar to a porter or use it yourself. Helping costs a tide but leaves a porter on the far winch during the next surge. No seal for either route. |
| V · Orchard | What will speaking cost? | Before the irreversible offer, let the player try a short stretch without a voice. Ilse can interpret a warning. Roots transmit a different warning when she is absent. Restore both before commitment. |
| VI · Register | Can I erase an entry without erasing a person? | Let a blank impression run through the press. Follow the sheet and see which occupied berth loses its lamp. Redirect the next print. Keep the signing scene optional. |
| VII · Relay | Who can I trust with the other job? | Teach one crew a route while the system is quiet. During the failure they can finish it without Caelen. If the line breaks, the player can still run the route personally. |
| VIII · Reach | Is that really our caller? | Compare a distress call with the relay’s actual work rhythm. Answer one beat early to test whether it is a loop. A wrong answer attracts attention but never silences Wenna or removes the final choices. |
| IX · Parish | Whose identity am I spending? | A borrowed seal can face its owner at a staffed checkpoint. A copy can pass an unattended reader. Switch routes after suspicion. Brannoc reacts to what he actually sees. |
| X · Breach | Who is still outside? | Reprise the Court’s bar from the other side during a lull. The player recognises the sound before the objective appears. |
| XI · Cathedral | Who is authorised to open this? | Let pressure alone open a listening slit. Hear the family before entering their quarter. If consent comes first, they signal the safe stroke from the far side. Whichever wing comes first changes how the other plays. |
| XII · Yesterday | What did my master hide? | Cut a trial mark yesterday and inspect its scorched negative today. Let the player deduce the strongbox’s position early. Keep the testimony available even when discovered out of order. |
| XIII · Pilgrimage | Whose ticket heats the car? | Divert steam between the firebox and sleeper. A warm car permits a private conversation. A cold car brings passengers together at the grate and creates different corroboration. No invisible death timer. |
| XIV · Fleshworks | Will the machine recognise my hand? | Use the old cutting error to hold the Mother Valve. Let the player make the discovery through their fingers before the journal names it. |
| XV · Watch | Can witnesses reach court unseen? | Let one early witness appear before both errands are complete. Their account changes where the player wants the patrol looking. File or withhold the confession. |
| XVI · Expedition | What does a usable road cost? | Align the survey with Eda’s palm. A shelter appears on the map while a line advances up her wrist. Let the player break alignment and find the long route before choosing wagons or walking. |
| XVII · Briars | Will I inherit the knight’s habit? | Each thorn changes a move the knight demonstrates from behind the hedge. The first can be studied safely. Keep the duel, shorten the second fetch if its lesson is already mastered. |
| XVIII · Isle | Who holds when I let go? | Let the Witness notice a deliberately lowered blade. Keep the existing offer and parry alternatives. Play the ferry crossing consequence before teasing the next city. |

## Suspense the player can reason about

**What the player hears must be true.** Quiet walking can work even when the player is scared. Fear is useful when it makes someone change a plan. A soundtrack that reveals enemies behind walls trains players to listen to the mixer instead of the room.

| Situation | Sound and visible evidence | What the player can do |
|---|---|---|
| Unaware enemy behind stone | Room tone, water, existing ambient stem. No alarm from distance alone. | Listen, explore or leave. |
| A sound is investigated | Turn toward the actual source, directional steps, a hanging chain disturbed. Brief caption with direction. Keep the main combat layer out. | Throw a second object, stop moving, choose another crossing. |
| Contact | Confirmed hostile action, visible recognition or incoming damage opens the combat mix. Use the existing windup geometry and sound. | Fight, interrupt, break contact. |
| Search | Footfalls continue toward the last known position. Ease the combat mix down after immediate attacks finish. Let the player hear a wrong turn. | Leave quietly, risk a noisy shortcut or set an ambush. |
| Recovery | Allow one unclaimed quiet interval. Start with 8–12 seconds for a short exchange and measure interruptions. | Stay to hear the answer or keep moving. Resume later only if still relevant. |

Pilot this in the Court. [The current mix](../scripts/main.gd#L1814) has important exceptions. Yesterday’s second part expresses time, the Iron Line expresses motion, and the Reach uses weather. Preserve those authored meanings. Do not replace all chapter music with a global danger formula. Use existing stems, spatial foley and short silences first.

For one risky lock, keep the familiar hold. Let releasing it pause the ratchet while a patrol passes. A fast pull rattles the chain and finishes now. A careful pull spends exposure time. Both succeed. Test the noise cost against a real hearing enemy. A timed three-pin minigame on every door would reproduce the problem with extra inputs.

## How to build this without breaking the campaign

1. **Stage one scene graph on paper.** Arrival → discrepancy → Ware’s handoff → collapse → Torin’s promise → either wing → reunion. For every arrow specify the visible change, the person who can know and the default when skipped. Keep the existing story director as the sequence owner.
2. **Separate event, knowledge and consequence.** The Court owns a small outcome such as unobserved, passed or braced. Only an actor who was present may describe it. A later chapter derives an opportunity from the fact and stores its own irreversible result. Repeated visits rebuild the result without firing dialogue or rewards again. Older saves with no evidence default to unknown, never “you abandoned him”.
3. **Protect ambient echoes.** Keep [Remembrance](../scripts/depth/remembrance.gd) as the query surface and [Echoes](../scripts/echoes/echoes.gd) optional. Put changed patrols, available testimony or cooperative actions in the destination chapter’s normal build and step logic. Never bypass the echo isolation test by mutating the same objects earlier. Use existing trust, voice and privacy facts where they fit.
4. **Give conversations an exit.** Use [Narrative’s line completion signal](../scripts/narrative.gd#L13). Only finished thoughts advance the conversation. If interrupted, retain a semantic beat ID, not a playback timestamp. Check actor presence, knowledge and conflicting world changes before resuming. A completed rescue invalidates a pending plea.
5. **Offer information in layers.** A moving hand or a sound first. A character’s reaction on a second failed attempt. Exact instructions on request, or immediately in full guidance. Captions, clear silhouettes, remappable controls and non-timed alternatives must carry the same information. No mandatory pitch recognition.
6. **Record irreversible results before the checkpoint.** Test saves immediately before the handoff, mid-collapse and after the reunion. Restart must restore the chapter-entry snapshot. Test old saves, both orders, skipped dialogue, death, repeated interaction, full inventory, no audio, both Orchard branches and private Hesk. Verify the route and the person’s reaction, not just the flag.

### Three playable increments

| Order | Scope | Remove or shorten | Exit condition |
|---|---|---|---|
| 1 · The bar | Court handoff, Torin reunion, one room of awareness-driven audio. Prototype with existing props and text. | Front-loaded camp instructions, duplicate status lines and proximity-only score in the trial area. | Players explain the risk, try distinct tactics and notice Torin without a compulsory conversation. |
| 2 · The other side | Kiln thumb evidence, X wicket, one resumable Seraphina conversation, one prior fact changing a route. | One repeated lore explanation and one routine interaction on the affected path. | Players recognise the callback unprompted and make a different plan because of it. |
| 3 · What the work bought | XII–XIV maker’s mark, XV testimony, XVIII playable consequence. | A redundant terminal or confirmation where the player has already demonstrated intent. Keep safeguards on irreversible choices. | Players can explain Varrow’s conflicting motives and name a consequence they experienced before the next-city letter. |

**Defer** a global reputation score, random betrayals, more collectible journals, a universal puzzle framework, new skill trees and a permanent companion following through all eighteen maps. Each adds maintenance before we know which human question a player wants answered.

## Playtest for desire to continue

Use the [published playtest](https://github.com/sto0ka/ashen-gate/releases/tag/playtest-2026.12.26) as the comparison build. Recruit two small independent groups of first-time players, initially five per build. Give both the same settings and time. Keep veterans in a separate sequence-break pass. These are diagnostic sessions. Ten players cannot establish a completion-rate lift.

- **Before play.** Ask permission to observe. Give only controls. Do not mention Torin, Ware, the bar or any desired outcome. Avoid asking players to think aloud during suspense.
- **Observe.** Record the first self-directed detour, what drew the player there, the first moment they changed a plan, voluntary returns, missed dialogue, reloads after a consequence, repeated failed inputs and where they naturally stop. A long pause can mean curiosity or confusion. Ask about it afterwards.
- **Offer a real stopping point.** Once the gearbox sequence resolves, offer to end the session with equal compensation or let them play ten extra minutes. Note their reason. If feasible, offer a later session without a story reminder. Ask what they remembered before showing the save.
- **Debrief without feeding answers.** “What do you think happened at the gate?” “What did you expect your action to change?” “Who would you go back for?” “What are you hoping to find out next?” “When did the game surprise you unfairly?”
- **Initial decision rule.** Aim for four of five prototype players understanding the handoff stakes, three naming a person or unresolved question without prompting, and two genuinely different tactics observed. Any progress lock, inaccessible cue or false promise of rescue gets reviewed even if the numbers look good. Predeclare these design targets. They are not industry benchmarks.
- **Longer validation.** For consenting testers, track chapter entry, first meaningful decision, exit, next-session return and campaign finish by build. Separate fresh runs from restored late saves. Compare players given the same follow-up window. Include quit reasons, crashes and abandoned attempts. Do not interpret people who have not had time to finish as confirmed dropouts.

**Decision after the pilot.** If players remember the mechanism but nobody remembers Torin, spend the next pass on his behaviour and the quiet interval. If they remember Torin but never notice the bar, improve staging. If everyone picks the same solution because only one actually helps, change the consequence. If people understand both and still want to stop, test the unanswered question at the exit before investing in more content.
