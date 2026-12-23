extends RefCounted

## Later chapters answer earlier choices here. Each module is optional ground:
## it never sets an objective, blocks a route or changes a chapter's own state.
##
## Module contract (all static):
##   build(game, root: Node3D, st: Dictionary) -> void
##   step(game, st: Dictionary, delta: float) -> void
##   interact(game, use: bool) -> String    "" unless the player is in reach

const MODULES := {
	"ch5_orchard": [preload("res://scripts/echoes/thread_orchard.gd")],
	"ch9_glass": [preload("res://scripts/echoes/brand_market.gd")],
	"ch10_breach": [preload("res://scripts/echoes/brannoc_wall.gd")],
	"ch11_cathedral": [preload("res://scripts/echoes/thread_merrow.gd")],
	"ch13_iron": [preload("res://scripts/echoes/relay_bunks.gd")],
	"ch15_watch": [preload("res://scripts/echoes/brand_docket.gd")],
	"ch16_expedition": [preload("res://scripts/echoes/merrow_bell.gd"), preload("res://scripts/echoes/relay_muster.gd")],
	"ch17_briars": [preload("res://scripts/echoes/thread_shelter.gd")],
}


static func build(game) -> void:
	for module in MODULES.get(game.chapter_id, []):
		module.build(game, game.level_root, game._state())


static func step(game, delta: float) -> void:
	for module in MODULES.get(game.chapter_id, []):
		module.step(game, game._state(), delta)


static func interact(game, use := false) -> String:
	for module in MODULES.get(game.chapter_id, []):
		var hint: String = module.interact(game, use)
		if not hint.is_empty():
			return hint
	return ""
