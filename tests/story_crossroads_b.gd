extends "res://tests/story_crossroads.gd"

## Second half of the cross-feature integration suite (combinations 7..13).
## Keeps each suite well under 60 s while sharing the exact pairwise matrix
## and REQUIRE_ALL toggle defined in tests/story_crossroads.gd.
##
## Run via:
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/story_crossroads_b.gd


func _suite_spec() -> Dictionary:
	return {"name": "STORY CROSSROADS B", "start": 7, "end": COMBINATIONS.size(), "verify_pairs": false, "old_saves": false}
