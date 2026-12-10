extends ScrapPilot
## Visual-only rig for the inherited test pilot, using standard combat and input.

const DRAGON_RIG = preload("res://tests/scenes/dragon_visual_rig.gd")

func _ready() -> void:
	super._ready()
	var previous := rig
	rig = DRAGON_RIG.new()
	rig.name = "DragonVisualRig"
	rig.chassis = previous.chassis
	rig.weapon = previous.weapon
	remove_child(previous)
	previous.queue_free()
	add_child(rig)
