class_name Squad
extends RefCounted

## Slice 2 — stock non-boss enemy coordination helpers.
##
## Pure static helpers shared by EnemyAI. No state lives here: eligibility, role
## and faction are all derived from an enemy's transient meta, so nothing leaks
## between games, into save state or across chapter restarts. EnemyAI owns the
## per-frame coordination (sensed memory, alerts, attack slots, retreat) and
## calls into these helpers for the shared decisions.

## Stock enemy kinds that take part in local coordination. Everything else is a
## boss, a scripted specialist or chapter-driven and must keep its own AI.
const COORDINATED_KINDS := ["shrieker", "executioner", "acolyte", "stalker", "ash_sentinel"]


## Public: true when `enemy` is a stock non-boss enemy that should join local
## coordination. Excludes bosses, dormant/emerging enemies, scripted duelists,
## chapter-driven autonomous patrols, environment-gated encounters and every
## specialist kind — those all own their behaviour elsewhere.
static func eligible(enemy: CharacterBody3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	if bool(enemy.get_meta("boss", false)):
		return false
	if bool(enemy.get_meta("dormant", false)) or float(enemy.get_meta("emerge_timer", 0.0)) > 0.0:
		return false
	if bool(enemy.get_meta("briar_duelist", false)):
		return false
	if bool(enemy.get_meta("hollow_autonomous", false)):
		return false
	if bool(enemy.get_meta("env_only", false)):
		return false
	return COORDINATED_KINDS.has(str(enemy.get_meta("kind", "shrieker")))


## Role for a coordinated enemy: the parent-assigned meta "role" wins, otherwise
## fall back to the enemy kind. Mirrored onto the transient "role" meta by
## EnemyAI so downstream systems see one canonical value.
static func role(enemy: CharacterBody3D) -> String:
	var explicit := str(enemy.get_meta("role", ""))
	if not explicit.is_empty():
		return explicit
	return str(enemy.get_meta("kind", "shrieker"))


## Faction key used to scope alerts and attack slots. Stock enemies without an
## explicit faction share the reserved "stock" faction so they coordinate as one
## side without colliding with chapter-driven rival factions.
static func faction(enemy: CharacterBody3D) -> String:
	var explicit := str(enemy.get_meta("faction", ""))
	return explicit if not explicit.is_empty() else "stock"
