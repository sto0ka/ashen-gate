# Ashen Gate

A first-person dark fantasy adventure for Linux, built with Godot 4.7.2 and Forward+ Vulkan. You play Caelen, the bell-wright who helped build the city's locks. Seven years later, the bells are tolling again and people are disappearing.

![Ashen Gate — The Sunken Court Arrival](assets/preview.png)

[Play](#play) · [Campaign and screenshots](#act-i-campaign-and-screenshot-gallery) · [Finding your way](#finding-your-way) · [Controls](#controls)

## Play

```bash
./run.sh
```

The launcher uses Godot 4.7.2 if installed, otherwise the bundled Linux runtime or a one-time download of the official Linux runtime.

Read the full development post on [breesquared.com](https://breesquared.com/posts/ashen-gate/).

## Graphics

Open **Escape → Vulkan Graphics** to tune the renderer. The default uses native resolution, 4× MSAA and indirect lighting. On integrated graphics, enable **FSR (75%)** and disable **4× MSAA**, **SSR Reflections** and **Indirect Lighting**. FSR renders the world at 75% of each screen dimension and keeps the interface at native resolution.

The Court opens under moonlit clouds above the flooded quays. Look for the gold bell on the gate standards and again on the woven runner in the Tower. In the Kiln, blue light picks out the ash trail above the furnace vents.

## Act I Campaign and Screenshot Gallery

Three connected chapters follow Caelen from the flooded Court to the Great Ashen Gate. Take the main route or explore two optional areas connected by Pell’s story. Both lead back to familiar ground, and you can finish Act I without visiting either.

![First-person view of the approach with the objective, compass and resource bars visible](assets/gallery/gameplay.png)

### Chapter I — The Sunken Court

Meet Brother Torin and Archivist Seraphina at the Gatehouse. Raise the water in the **West Cistern** to ride the rafts, then listen for Keeper Avun in the **East Ossuary**. He hunts by sound. Hold **Ctrl** to move quietly and soften short landings.

| Gatehouse Grate & Archivist Seraphina | West Cistern & Buoyant Timber Rafts |
| :---: | :---: |
| ![Gatehouse Grate](assets/ch1_gatehouse_seraphina.png) | ![West Cistern](assets/ch1_west_cistern.png) |

| East Ossuary Crypt | Court of Seals & North Portcullis |
| :---: | :---: |
| ![East Ossuary](assets/ch1_east_ossuary.png) | ![Court of Seals](assets/ch1_basin_portcullis.png) |

### Chapter II — The Bell Tower

The three wards lead to the Clockwork Gallery, Pendulum Foundry and Choir Loft. Look for the **Voltaic Tuning Fork** in the west gallery. It powers the lift here and the pump in the next chapter. The side stairs also reach the choir.

| Lower Nave & Stained-Glass God-Rays | Pendulum Foundry (`PinJoint3D` Clapper) |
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

### Chapter III — The Kiln of Ash

The Belfry Shaft drops you onto the Foundry Rim. Follow the ash footprints to the rail to see the Great Bell. The **Frozen Aqueduct** supplies water and the **Deep Smeltery** supplies slag. You need both to temper the Ashen Key. If you left the fork behind, the Archive Service Stair leads back to the Tower.

| Foundry Rim & Archivist Seraphina | Crucible Hall — The Ladle (Crucible Colossus) |
| :---: | :---: |
| ![Foundry Rim](assets/ch3_foundry_rim.png) | ![Crucible Colossus](assets/ch3_crucible_colossus.png) |

#### The Blind Post

Look south from the Frozen Aqueduct for the Watch routing table. Push the brass die or lift and release it with **G**. The lever by the entrance recalls it. Follow the model houses into Dispatch, where you can sign the order or leave it alone. If you restored the Stillhouse relay, try the receiver on the east wall. The exit returns you beneath the Foundry Rim.

| The Watch routing table | Tanner’s Row |
| :---: | :---: |
| ![The brass die and two illuminated floor plates](assets/gallery/post.png) | ![The model houses outside Dispatch](assets/gallery/row.png) |

<details>
<summary>View the end of Act I (spoiler)</summary>

![The Great Ashen Gate opens onto the Hollow Beyond](assets/ch3_great_ashen_gate.png)

</details>

### The Fourth Candle

There’s a loose button on a doll at the West Cistern. Look for it near the birdcage. In the Tower, stop at Malcor’s candles in the Choir Loft and listen. You can pick the thread up again at the western vessel rack under the Foundry Rim, even if you missed both clues. Walk to either end of the rack to see the choice before pressing **E**, or leave it alone. After the Gate opens, walk over to Seraphina to hear what she makes of it.

## Finding your way

Press **Tab** to locate the gold objective ring. The compass shows horizontal distance and tells you when the target is above or below you. The map labels the main landmarks and adds each optional route when you find its entrance. Look for **Return open** when the shortcut is ready.

| Tower map with the Stillhouse return barred | Kiln map with the Blind Post return open |
| :---: | :---: |
| ![Bell Tower landmarks and the Stillhouse](assets/gallery/tower-map.png) | ![Kiln landmarks and the Blind Post shortcut](assets/gallery/kiln-map.png) |

Press **J** to reread clues. **F5** saves your game and **F9** restores it, including progress on the Choir Loft chimes and Stillhouse relay. After a wrong chime, check the inscription beside the bells.

## Controls

| Input | Action |
| --- | --- |
| `WASD` / Mouse | Move / Look |
| `Shift` / `C` (`Alt`) / `Space` | Sprint / Aether Dash / Jump (coyote time + ledge mantle) |
| Hold `Ctrl` | Tread carefully for precise footing and quieter landings from short jumps. Hard falls still make noise and deal normal damage. |
| `1` / `2` / `3` / `4` | Runed Cleaver-Axe / Briar Arbalest / Cinder Thurible / Voltaic Tuning Fork |
| `LMB` | Attack / Fire / Hurl held object |
| `RMB` | Frost Bolt (10 Blue Mana) — freezes foes, water channels, spouts, and steam pipes |
| `MMB` / `X` | Timed Parry — negates blow, stuns attacker, restores +25 Blue Mana |
| `Q` | Telekinetic Repulse (15 Blue Mana) — wall-slams foes, reflects orbs, swings pendulum |
| `G` | Telekinetic Grasp — levitate urns/blocks/casks or **rip tower shields off Executioners** |
| `E` | Interact (NPCs, unpicking locks, levers, valves, alchemical fonts, inscriptions) |
| `F` | Alchemical Flask (+45 HP, refilled at Alchemical Fonts) |
| `Tab` / `J` | Automap / Story Journal |
| `F5` / `F9` | Quicksave / Quickload (plus automatic milestone checkpoints) |
| `R` | Reload latest checkpoint after death |
| `Escape` | Pause & Settings Menu (sensitivity, difficulty, Vulkan graphics toggles) |

## Verification Suites

Run the campaign, physics, story and geometry checks from the repository root. Each suite gets its own temporary save directory so tests leave your playthrough untouched.

```bash
for suite in smoke physics_magic story_beats geometry_audit; do
  XDG_DATA_HOME="$(mktemp -d)" ./run.sh --headless --script "tests/$suite.gd" || break
done
```
