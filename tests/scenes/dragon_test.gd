extends "res://scripts/game.gd"
## Local showcase. A full sortie is available through the inherited game logic.

func _ready() -> void:
	profile_path = "user://dragon-preview-%d.cfg" % OS.get_process_id()
	super._ready()
	launch()
	battle.spawn_drop("blade", Vector2(132, battle.mission.deck_y))
	battle.spawn_drop("pulse", Vector2(192, battle.mission.deck_y))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F2 and event.pressed and not event.echo:
		close_game()
		get_viewport().set_input_as_handled()
		return
	super._input(event)
