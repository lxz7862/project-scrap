extends SceneTree
## Development capture for a test scene exposing battle.player as ScrapPilot.
## Each panel shares the same ground line and uses a single screen pixel per texture pixel.

const SIZE := Vector2i(640, 360)
const FLOOR_Y := 254
const REFERENCE_X := 105
const ASSEMBLY_X := 320
const WITH_BASELINE_X := 535
const PANEL_WIDTH := 192

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var reference := OS.get_environment("SCRAP_COMPARE_REFERENCE")
	var preview := OS.get_environment("SCRAP_COMPARE_SCENE")
	var output := OS.get_environment("SCRAP_COMPARE_OUTPUT")
	var baseline := OS.get_environment("SCRAP_COMPARE_BASELINE")
	var x_anchor := OS.get_environment("SCRAP_COMPARE_ANCHOR_X")
	if DisplayServer.get_name() == "headless" or reference.is_empty() or preview.is_empty() or output.is_empty() or not x_anchor.is_valid_int():
		printerr("SPRITE COMPARE FAIL: provide an image, pilot test scene, output PNG and reference origin X; run with a renderer.")
		quit(1)
		return
	var design := Image.load_from_file(reference)
	var scene := load(preview) as PackedScene
	if design == null or scene == null:
		quit(1)
		return
	var visible_box := design.get_used_rect()
	if visible_box.size == Vector2i.ZERO or visible_box.size.y > FLOOR_Y or visible_box.position.x - int(x_anchor) < -PANEL_WIDTH / 2 or visible_box.end.x - int(x_anchor) > PANEL_WIDTH / 2:
		printerr("SPRITE COMPARE FAIL: reference silhouette does not fit its 1x panel.")
		quit(1)
		return
	var before := Image.load_from_file(baseline) if not baseline.is_empty() else null
	if not baseline.is_empty() and (before == null or before.get_size() != SIZE):
		printerr("SPRITE COMPARE FAIL: baseline must be a 640x360 capture from this stage.")
		quit(1)
		return

	var game = scene.instantiate()
	root.add_child(game)
	var rig: ScrapRig = game.battle.player.rig
	var stage := Node2D.new()
	root.add_child(stage)
	rig.reparent(stage, false)
	game.audio.stop_audio()
	game.queue_free()
	var background := ColorRect.new()
	background.size = SIZE
	background.color = Color("#182632")
	background.z_index = -2
	stage.add_child(background)
	var floor_line := Line2D.new()
	floor_line.z_index = -1
	floor_line.width = 1
	floor_line.default_color = Color("#6d898f")
	floor_line.points = PackedVector2Array([Vector2(0, FLOOR_Y), Vector2(SIZE.x, FLOOR_Y)])
	stage.add_child(floor_line)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(design)
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(REFERENCE_X - int(x_anchor), FLOOR_Y - visible_box.end.y)
	stage.add_child(sprite)

	rig.position = Vector2(ASSEMBLY_X if before == null else WITH_BASELINE_X, FLOOR_Y)
	rig.set_process(false)
	rig.clock = 0
	rig.gait = 0
	rig.phase = 0
	rig.facing = 1
	rig.pose = "idle"
	if rig.has_method("apply_pose"):
		rig.call("apply_pose", "idle", 0.0, 1.0)
	rig.queue_redraw()

	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_size() != SIZE:
		printerr("SPRITE COMPARE FAIL: renderer produced ", frame.get_size())
		quit(1)
		return
	if before != null:
		before.convert(frame.get_format())
		var panel := _panel(ASSEMBLY_X)
		frame.blit_rect(before, panel, panel.position)
	if frame.save_png(output) != OK:
		printerr("SPRITE COMPARE FAIL: cannot write ", output)
		quit(1)
		return
	if rig.has_method("landmarks"):
		var landmarks: Dictionary = rig.call("landmarks")
		var points := {}
		for key in landmarks:
			var point: Vector2 = landmarks[key]
			points[key] = [point.x, point.y]
		var log_file := FileAccess.open(output.get_basename() + "-joints.json", FileAccess.WRITE)
		if log_file == null:
			quit(1)
			return
		log_file.store_string(JSON.stringify(points, "\t") + "\n")
	if OS.get_environment("SCRAP_COMPARE_EXACT") == "1":
		var reference_panel := frame.get_region(_panel(REFERENCE_X))
		var actual_panel := frame.get_region(_panel(int(rig.position.x)))
		if reference_panel.get_data() != actual_panel.get_data():
			printerr("SPRITE COMPARE FAIL: the idle assembly differs from the reference at 1x. Capture saved to ", output)
			quit(1)
			return
	print("SPRITE COMPARE PASS: 640x360, one pixel per texture pixel, floor y=", FLOOR_Y, " -> ", output)
	await create_timer(.2).timeout
	quit()

func _panel(center: int) -> Rect2i:
	return Rect2i(center - (PANEL_WIDTH >> 1), 0, PANEL_WIDTH, SIZE.y)
