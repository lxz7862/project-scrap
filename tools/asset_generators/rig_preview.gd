extends Node2D
## Run this scene with F6 in the editor to audition shared animation poses.

const POSES := ["idle", "walk", "jump", "fall", "land", "dash", "shoot", "slash", "hurt", "break", "swap", "guard", "hover"]
const WEAPONS := ["pulse", "blade", "cannon"]
const FRAMES := [
	preload("res://resources/equipment/rook.tres"),
	preload("res://resources/equipment/rivet.tres"),
	preload("res://resources/equipment/sentry.tres"),
	preload("res://resources/equipment/bulwark.tres"),
	preload("res://resources/equipment/kite.tres"),
	preload("res://resources/equipment/warden.tres"),
]

var rig := ScrapRig.new()
var pose := 0
var weapon := 0
var model := 0
var clock := 0.0

func _ready() -> void:
	rig.position = Vector2(320, 277)
	rig.scale = Vector2(3, 3)
	add_child(rig)
	update_selection()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		pose = posmod(pose - 1, POSES.size())
	elif event.is_action_pressed("ui_right"):
		pose = posmod(pose + 1, POSES.size())
	elif event.is_action_pressed("ui_up"):
		model = posmod(model + 1, FRAMES.size())
	elif event.is_action_pressed("ui_down"):
		weapon = posmod(weapon + 1, WEAPONS.size())
	elif event.is_action_pressed("ui_accept"):
		rig.facing *= -1
	else:
		return
	update_selection()

func update_selection() -> void:
	clock = 0.0
	rig.chassis = FRAMES[model]
	rig.pose = POSES[pose]
	rig.weapon = ScrapCatalog.weapon(WEAPONS[weapon])
	rig.motion = 175.0 if rig.pose == "walk" else 0
	queue_redraw()

func _process(delta: float) -> void:
	clock += delta
	rig.phase = fposmod(clock, 0.8) / 0.8

func _draw() -> void:
	var face := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 640, 360), Color("#15232d"))
	for x in range(0, 640, 16):
		draw_line(Vector2(x, 100), Vector2(x, 292), Color("#233843"))
	for y in range(100, 293, 16):
		draw_line(Vector2(0, y), Vector2(640, y), Color("#233843"))
	draw_line(Vector2(0, 278), Vector2(640, 278), Color("#76949b"))
	draw_string(face, Vector2(24, 39), "PROJECT SCRAP / RIG PREVIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f0ac70"))
	draw_string(face, Vector2(24, 73), "%s  /  %s  /  %s" % [FRAMES[model].resource_path.get_file().get_basename(), WEAPONS[weapon], POSES[pose]], HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	draw_string(face, Vector2(24, 329), "Left / Right: pose    Up: chassis    Down: weapon    Enter: flip", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
