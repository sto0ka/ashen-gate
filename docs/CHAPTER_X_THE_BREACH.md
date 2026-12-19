# Ashen Gate — Chapter X (working title) · *The Breach*

> Original design proposal. The [playable chapter guide](../README.md#the-breach) describes the shipped mechanics. The opening now responds to all three Crown decisions, and Repulse uses the campaign controls.

**Theme:** *Dark Messiah of Might and Magic* — first-person melee where **the environment is the weapon** and the kick (here: Repulse) is the most satisfying verb in the game.

**Design rule for this chapter:** *If an enemy can die by the player's sword, it should die better by the player's surroundings.* Every arena is a trap you point at things.

---

## 1. The fantasy (story hook)

The ending of Chapter IX — debts forgiven, the Crown's ledger burned — has one consequence nobody predicted: the Wardens who once policed the debt now have nothing to guard, so they've thrown open the lower gates and **the Hollow's tide has reached the city wall.** A starving, displaced mob — some still human, some not — is battering at the last district standing.

Caelen doesn't fight them because he's a hero. He fights because **the road home is behind them.** This chapter is the siege: hold the wall, or be swept off it.

*One-sentence pitch:* "You don't win the siege by killing everyone — you win it by making the city fight for you."

---

## 2. The core verb — **the kick**

The chapter's identity is a repurposed **Repulse (Q)**, tuned for Dark Messiah energy:

- **The Kick.** Repulse becomes a close-range, low-cost shove. Enemies are *launched*, not nudged — momentum matters.
- **Environmental kills** — the heart of the design. Any of these is an instant kill (or huge damage + stagger) when an enemy is kicked/thrown into it:
  - **Spike palisades** (new — the Dark Messiah signature).
  - **Drop-offs** — off the wall, into the Hollow's reach.
  - **Fire** — braziers, oil slicks (existing fire-patch tech), forge vents.
  - **Crushers & trip-hammers** — reuse the Ch III trip-hammer, but now *player-aimed*.
  - **Collapsing floors / swinging chains** — kick an enemy under a suspended load and drop it.
- **The reward loop.** Environmental kills refund blue mana and flash a style banner ("IMPALED", "OVER THE WALL", "ASHED"). This turns Repulse from a utility into the engine that lets you chain kicks — Dark Messiah's adrenaline.

---

## 3. The first minute

Caelen drops onto a collapsing **gatehouse walkway** under torchlight. A shrieker rushes him. The game *teaches the kick without words*: the only way forward is over a **spiked pit**, and the shrieker is between Caelen and it. One Repulse, and it's on the spikes. The banner reads **IMPALED**. The player now understands the entire level in one motion.

---

## 4. The setting — one wall, three districts

A single continuous battlement, but three distinct "heats":

1. **The Sable Gate (lower ward).** The breach point. Spikes, oil, a portcullis you can drop on a crowd. *Teaches* spike-kills and drop-gate-kills.
2. **The Weeping Foundry (the inner wall).** Vertical, fire-driven. Swing-chains, trip-hammers, forge vents. *Teaches* timing-kills and chained-kicks. Reuses and re-frames the Ch III machinery so it feels earned, not repeated.
3. **The Last Rampart (the crown of the wall).** Open, exposed, and mostly **drop-offs into the Hollow**. *Tests* everything at once — the final stand is one long kick-into-the-void puzzle against a wave.

---

## 5. Mechanics (new + reused)

**New to the game:**

- **Spike palisade** — a static hazard + a damage surface (kick target).
- **Drop-kill / falling damage to enemies** — landing on an enemy from height staggers/kills it (Dark Messiah's drop attack).
- **The Kick (Repulse re-tune)** — lower mana cost, shorter cooldown, stronger launch, *scaled by enemy distance to a hazard*.

**Reused, elevated:**

- **Grasp (G)** — hurl braziers, crates, and (new) *spiked barricade sections* as portable hazards.
- **Fire-patch / oil** — existing tech, now an environmental-kill surface.
- **Trip-hammer / chains** — existing Ch III machinery, now player-triggered kill devices.
- **Parry + counter-cleave** — the melee backbone, unchanged.
- **Arbalest** — gains a **rope/grapple bolt** in this chapter only, for wall traversal (Dark Messiah's rope bow). Optional, not required.

---

## 6. Enemies & encounters

- **New: the Tide-Crowd.** Low HP, *swarms*, and is designed to be kicked — it dies fast to hazards and nearly always to a kick. Mass is the threat, not the individual.
- **The Wall-Breakers.** Armored heavies who *can't* be kicked off ledges (they brace) — forcing you to use crush/fire kills or sword them. The counter to "just kick everything."
- **The Gate-Lord (boss-lite).** A warden-variant who you cannot kill directly; the only win is to drop the **Last Rampart's capstone** onto him. A pure environmental-kill boss — the chapter's thesis made final.
- **Reused:** stalkers (they hunt the crowd's noise — kick a shrieker into the crowd and watch the stalkers follow), acolytes on the high wall.

**Encounter rule:** never spawn a lone enemy in an empty room. Every enemy is placed *relative to a hazard*. A room with no hazard has no enemies.

---

## 7. Route (three beats)

1. **The Breach** — reach the Sable Gate, hold a chokepoint by dropping the portcullis, and learn spike-kicks. *(~8 min)*
2. **The Foundry Ascent** — climb the inner wall, swinging chains over the fire, turning the foundry's own machinery into kill devices. Ends with the tide-crowd rushing the forge vents. *(~10 min)*
3. **The Last Rampart** — the open wall-top. Survive the final wave by kicking the crowd into the Hollow, then bait the Gate-Lord under the capstone. *(~8 min)*

---

## 8. Checkpoints

- One at each district entry, plus **one immediately before the Gate-Lord** (the game's existing weakness is checkpoint deserts — this chapter must not repeat it; see REVIEW.md §H1).
- **No checkpoint inside a hazard arena** — dying to a mistimed kick should not cost progress.

---

## 9. What the player learns (story reveal)

The tide-crowd isn't mindless. Kicked into the Hollow, some **land on their feet and keep walking toward the city** — the Hollow isn't consuming them, it's *receiving* them. The chapter plants the next act's question: **the Gate didn't hold the Hollow back — it kept it *out*. And now the city invited it in.**

---

## 10. Balance & playtest plan

- **Verify the kick never feels necessary and always feels better.** Every environmental kill must also be survivable with the sword — but strictly worse.
- **Count environmental kills per arena** — target ≥50% of kills being environmental on a first blind run; if players ignore the kick, the arenas are too open.
- **Tune the Gate-Lord specifically** — the capstone drop must be legible (telegraph + banner), or it's a softlock. Test "player doesn't realize the capstone is there."
- **Watch the i-frame + crowd interaction** — this chapter is *crowd-overlap* by design (the game's #1 killer per the balance audit), so spawn pacing must be deliberate, not a pile-up (avoid repeating Ch VI's Press problem).

---

## 11. Distinctives vs. existing chapters

| Existing chapter | This chapter |
|---|---|
| Combat is the default answer | **The environment is the default answer** |
| Hazards are obstacles to avoid | **Hazards are the weapon** |
| Repulse is a utility knockback | **Repulse is the hero verb** |
| Bosses are HP checks (and trivialized by stun-lock) | **Boss is a pure environmental-kill puzzle** (no HP bar to stun-lock) |
| Enemies placed for combat | **Enemies placed *relative to hazards*** |
