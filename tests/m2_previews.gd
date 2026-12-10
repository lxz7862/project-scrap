extends SceneTree
## Capture the same rigs that the extraction spawner creates, at one texel per world pixel.

const OUTPUT := "res://art_work/expansion/v003_m2/previews"
const BOSSES := ["rook", "warden", "valkyrie", "helios", "dreadnought", "seraph"]
const ENEMIES := ["rivet", "sentry", "bulwark", "kite", "stalker", "mortar", "wasp", "aegis_guard"]
const RESOLUTION := Vector2i(640, 360)

class Plate extends Node2D:
	var units: Array
	var title: String
	var columns: int

	func anchor(index: int) -> Vector2:
		var width := 624.0 / columns
		return Vector2(roundf(8 + (index % columns + .5) * width), 162 if index < columns else 321)

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(0, 0, 640, 360), Color("#344550"))
		draw_rect(Rect2(0, 0, 640, 31), Color("#131c24"))
		draw_string(font, Vector2(12, 21), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f4f3e9"))
		draw_string(font, Vector2(412, 20), "1× WORLD PIXELS   /   16 PX TICKS", HORIZONTAL_ALIGNMENT_RIGHT, 214, 10, Color("#a1b1bc"))
		for i: int in range(units.size()):
			var p := anchor(i)
			var width := 624.0 / columns
			var line_color := Color("#637b85")
			draw_rect(Rect2(p.x - width * .5 + 4, p.y, width - 8, 1), line_color)
			var half_ticks := floori((width * .5 - 4) / 16)
			for tick in range(-half_ticks, half_ticks + 1):
				draw_rect(Rect2(p.x + 16 * tick, p.y, 1, 3), line_color)
			draw_string(font, Vector2(p.x - width * .5, p.y + 18), String(units[i]).replace("_", " ").to_upper(),
				HORIZONTAL_ALIGNMENT_CENTER, width, 11, Color("#c7e5ef"))

var game: Node
var arena: ScrapBattle
var saved := 0

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("M2 previews require a rendering display.")
		quit(1)
		return
	root.size = RESOLUTION
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	game = preload("res://tests/scenes/m2_stock_rook.tscn").instantiate()
	root.add_child(game)
	arena = game.battle
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena.shake_enabled = false
	await lineup(BOSSES, "Sector bosses", "m2_1x_boss_lineup", 3)
	await lineup(ENEMIES, "Regular hostiles", "m2_1x_enemies_lineup", 4)
	await combat()
	game.audio.stop_audio()
	game.queue_free()
	# Mixer shutdown follows wall time even when --fixed-fps accelerates the capture.
	var drain_until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < drain_until:
		await process_frame
	print("M2 PREVIEWS ", saved, "/3")
	quit(0 if saved == 3 else 1)

func lineup(units: Array, title: String, filename: String, columns: int) -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 50
	root.add_child(overlay)
	var plate := Plate.new()
	plate.units = units
	plate.columns = columns
	plate.title = title
	overlay.add_child(plate)
	var room: Dictionary = arena.mission.sectors[arena.sector]
	for i: int in range(units.size()):
		var rig: ScrapRig
		if units[i] == "rook":
			rig = arena.player.rig
		else:
			arena.spawn_squad([[units[i], room["spawn"], ""]], room["bounds"])
			var foe: ScrapHostile = arena.live.back()
			rig = foe.rig
			arena.live.erase(foe)
			foe.set_physics_process(false)
			foe.queue_free()
		rig.reparent(plate, false)
		rig.pose = "idle"
		rig.clock = 0
		rig.facing = 1
		rig.position = plate.anchor(i)
		rig.set_process(false)
	await snap(filename)
	if units.has("rook"):
		arena.player.rig.reparent(arena.player, false)
		arena.player.rig.position = Vector2.ZERO
		arena.player.rig.set_process(true)
	overlay.free()

func combat() -> void:
	var room: Dictionary = arena.mission.sectors.back()
	var floor_y: float = room["floor_y"]
	arena.player.position = room["spawn"]
	arena.step_encounter(0)
	var boss := arena.active_boss()
	if boss == null:
		printerr("SEC-05 boss did not spawn")
		return
	var center: float = Rect2(room["rect"]).get_center().x
	arena.player.position = Vector2(center - 130, floor_y - 1)
	arena.player.face = 1
	arena.player.update_rig()
	boss.set_physics_process(false)
	boss.position = Vector2(center + 122, floor_y - 52)
	boss.rig.facing = -1
	boss.face = -1
	arena.effects.clear()
	boss.pattern = 2
	boss.state = "action"
	boss.action_clock = 0
	boss.shot = 0
	boss.boss_update(1.0 / 60, arena.player.position - boss.position)
	for foe: ScrapHostile in arena.live:
		foe.set_physics_process(false)
	for tick in range(13):
		arena.step_projectiles(1.0 / 60)
	arena.player.rig.pose = "shoot"
	arena.player.rig.phase = .6
	arena.player.rig.pose_l = "shoot"
	arena.player.rig.phase_l = .6
	arena.player_attack(arena.player, arena.player.visual_weapon(), 0)
	arena.set_process(false)
	arena.latest_time = 0
	arena.visual_time = 1.5
	arena.view = arena.graph_camera_target(Vector2(center, floor_y - 111)).round()
	arena.camera.position = arena.view
	arena.field.update_view(arena.view, arena.player.position.x, 1, arena.player.position)
	for fx: Dictionary in arena.effects:
		fx["time"] = fx["life"] * .32
	arena.queue_redraw()
	arena.foreground.queue_redraw()
	game.ui.update_hud()
	await snap("m2_combat_action_1x")

func snap(filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_size() == RESOLUTION and frame.save_png(OUTPUT.path_join(filename + ".png")) == OK:
		saved += 1
	else:
		printerr("Could not save native capture ", filename, " size ", frame.get_size())
