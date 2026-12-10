extends "res://scripts/game.gd"
## The demo selector uses a temporary profile, including the Dragon preview.

func _ready() -> void:
	if profile_path == "user://pilot.cfg":
		profile_path = "user://viaduct-test-%d.cfg" % OS.get_process_id()
	super._ready()
	show_operation()
