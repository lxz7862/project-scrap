extends "res://scripts/game.gd"
## Stock extraction ROOK for the native-pixel art pipeline's idle comparison.

func _ready() -> void:
	profile_path = "user://m2-native-capture-%d.cfg" % OS.get_process_id()
	super._ready()
	profile.locale = "en"
	launch_procedural("SEC-05", 1, {}, 1.0, 211)

func _exit_tree() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
