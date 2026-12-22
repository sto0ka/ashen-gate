extends RefCounted

## Depth-layer signal bus. The game wires a single instance as `game.depth_bus`
## and every depth actor (patrols, puzzles, NPCs) fans out through it. This is a
## pure signal declaration — no methods, no state — so emitters and listeners
## stay decoupled from who else is subscribed.

signal noise_emitted(pos: Vector3, radius: float, strength: float)
signal enemy_alerted(id: String, pos: Vector3)
signal world_changed(key: String, value: Variant)
signal npc_remembered(id: String, key: String)
signal puzzle_solved(id: String)
signal bell_tolled(mode: String, pos: Vector3)
