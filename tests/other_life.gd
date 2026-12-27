extends "res://tests/one_life.gd"

## The same road, with every choice made the other way.


func pick(offered: Array) -> String:
	return offered.back()
