class_name Resolve
extends RefCounted

## Diminishing returns for repeated player frost/shock control on stock enemies.
##
## Pure, static, transient-metadata bookkeeping. Each enemy carries a small
## per-channel counter in its own meta so that:
##   - the first control always lands at full strength,
##   - every repeat is weaker than the last,
##   - a channel can never be reduced to nothing (no immunity), and
##   - a channel fully recovers once enough time passes without touching it.
##
## Frost and shock are independent channels: progress in one never feeds the
## other, so switching elements sidesteps the falloff and is always rewarded.
##
## The parent (main.gd) owns policy. It only asks for a duration on eligible
## ordinary non-boss enemies, feeds the result into
## `ElementalComponent.apply_frost` or `CombatSystems._stagger`, and surfaces a
## cue when the returned duration is below `base`. This layer changes no bosses,
## scripted controls, parry, Repulse or puzzle objects — it refuses to touch
## ineligible enemies and only reads/writes the enemy's own transient meta.

const META_KEY := "resolve"

## Channels the module understands. Each is independent of the others.
const KINDS := ["frost", "shock"]

## Seconds a channel must sit untouched before its counter fully recovers and
## the next control is treated as the first again.
const RESET_AFTER := 8.0

## Each repeat multiplies the prior duration by this (0.5 -> 100%, 50%, 25%, ...).
const DECAY_PER_STACK := 0.5

## The strongest possible falloff, as a fraction of `base`. A floor rather than
## zero guarantees the control never fades away entirely: no immunity.
const FLOOR_FRACTION := 0.25


## Advance per-enemy reset timers. Safe to call every frame for every enemy:
## it no-ops on ineligible enemies and only grows the untouched-time counters.
static func step(enemy: CharacterBody3D, delta: float) -> void:
	if not _eligible(enemy) or not is_finite(delta) or delta <= 0.0:
		return
	var state := _state(enemy, false)
	if state.is_empty():
		return
	for kind: String in KINDS:
		if not state.has(kind):
			continue
		var channel: Dictionary = state[kind]
		var since := float(channel.get("since", 0.0)) + delta
		if since >= RESET_AFTER:
			channel["stacks"] = 0
			channel["since"] = RESET_AFTER
		else:
			channel["since"] = since
		state[kind] = channel


## Return the effective control duration for `kind` (a KINDS entry) given a
## `base` duration. Recording the application: the next call for the same
## channel returns a weaker duration until RESET_AFTER passes untouched. The
## first control always returns `base`. Ineligible enemies, unknown kinds and
## non-positive bases return `base` unchanged and leave no state behind.
static func duration(enemy: CharacterBody3D, kind: String, base: float) -> float:
	if not _eligible(enemy) or not KINDS.has(kind):
		return base
	if not is_finite(base) or base <= 0.0:
		return base
	var state := _state(enemy, true)
	var channel: Dictionary = state.get(kind, {})
	var stacks := _stacks(channel)
	var result := base * _multiplier(stacks)
	channel["stacks"] = stacks + 1
	channel["since"] = 0.0
	state[kind] = channel
	return result


## Ordinary non-boss, non-environment enemies only. Bosses, scripted objects and
## anything queued for deletion are left entirely alone.
static func _eligible(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	if enemy.get_meta("boss", false):
		return false
	if enemy.get_meta("env_only", false):
		return false
	return true


## Number of prior applications still in effect. A channel that has sat
## untouched for at least RESET_AFTER (or has never been applied) counts as zero.
static func _stacks(channel: Dictionary) -> int:
	if channel.is_empty():
		return 0
	if float(channel.get("since", RESET_AFTER)) >= RESET_AFTER:
		return 0
	return int(channel.get("stacks", 0))


## 1.0 for the first application, then DECAY_PER_STACK per repeat, floored at
## FLOOR_FRACTION so the control never vanishes.
static func _multiplier(stacks: int) -> float:
	if stacks <= 0:
		return 1.0
	return maxf(FLOOR_FRACTION, pow(DECAY_PER_STACK, stacks))


## Read (and, when `create`, attach) the per-enemy resolve state dictionary.
static func _state(enemy: CharacterBody3D, create: bool) -> Dictionary:
	if enemy.has_meta(META_KEY):
		var existing: Variant = enemy.get_meta(META_KEY)
		if existing is Dictionary:
			return existing
	var fresh := {}
	if create:
		enemy.set_meta(META_KEY, fresh)
	return fresh
