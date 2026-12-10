extends SceneTree
## Exercise the dev scene with the same input actions as the shipped game.

const PREVIEW = preload("res://tests/scenes/dragon_test.tscn")
const DEFAULT_PILOT = preload("res://scenes/player/pilot.tscn")
const DRAGON_VARIANT := "res://assets/variants/dragon/v001/"
const PALETTE_PATH := DRAGON_VARIANT + "refit/"

var failures := 0
var capture_dir := OS.get_environment("SCRAP_CAPTURE_DIR")
var captures := 0
var game
var battle: ScrapBattle
var pilot: ScrapPilot

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("DRAGON FAIL: ", description)

func run() -> void:
	var standard := DEFAULT_PILOT.instantiate() as ScrapPilot
	check(standard.visual_chassis == null, "default player scene keeps the ROOK appearance")
	check(not ScrapPilot.CHASSIS.head.texture.resource_path.begins_with(DRAGON_VARIANT), "original head texture remains bound")
	check(not ScrapCatalog.weapon("pulse").sprite.resource_path.begins_with(DRAGON_VARIANT), "base weapon keeps its sprite")
	standard.free()
	game = PREVIEW.instantiate()
	root.add_child(game)
	battle = game.battle
	pilot = battle.player
	await ticks(8)
	check(pilot is ScrapPilot and pilot.is_on_floor(), "inherited player uses normal script and collider")
	check(pilot.rig.chassis.head.texture.resource_path == PALETTE_PATH + "head.png", "dragon head comes from the versioned art")
	check(pilot.rig.chassis.dorsal != null and pilot.rig.chassis.dorsal.texture.resource_path == PALETTE_PATH + "dorsal.png", "dorsal cannon is a separate mounted slot")
	check(pilot.rig.chassis.leg.texture.resource_path == PALETTE_PATH + "leg.png", "articulated thigh was applied")
	check(pilot.rig.chassis.shin.resource_path == PALETTE_PATH + "shin.png", "articulated shin was applied")
	check(pilot.rig.chassis.core.texture.resource_path == PALETTE_PATH + "core.png", "core was applied")
	check(pilot.rig.chassis.shoulder.texture.resource_path == PALETTE_PATH + "shoulder.png", "dragon shoulder replaces the ROOK art")
	check(pilot.max_hp == ScrapPilot.CHASSIS.core.health and pilot.weapon == ScrapCatalog.weapon("pulse"), "damage and health stay on existing resources")
	check(pilot.hurtbox().size.y == ScrapPilot.BODY_HEIGHT - 5, "hurtbox stays at the normal dimensions")
	check(pilot.visual_weapon().sprite.resource_path == PALETTE_PATH + "pulse.png", "only the preview rifle appearance is overridden")
	check(pilot.rig.pose == "idle", "idle pose")
	var rest := joints()
	check(rest["front_sole"].y == 0 and rest["rear_sole"].y == 0, "both idle boots meet the floor anchor")
	check(rest["front_knee"].x - rest["rear_knee"].x == 28, "idle knees keep the reference spacing")
	check(rest["dorsal"].y < rest["neck"].y and rest["neck"].x > rest["shoulder"].x, "cannon, neck and shoulder have separate mounts")
	await capture("01-idle")

	var start := pilot.position.x
	Input.action_press("walk_right")
	for i in range(3):
		await ticks(4)
		check_planted("walking sample %d" % (i + 1))
		if i < 2:
			await capture("02-walk-phase-%d" % (i + 1))
	check(pilot.position.x > start + 18 and pilot.rig.pose == "walk", "normal movement and walk pose")
	await capture("02-walk")
	Input.action_release("walk_right")
	await ticks(9)
	await verify_shot(1, "03-pulse-right")

	Input.action_press("dash")
	await ticks(4)
	check(pilot.rig.pose == "dash" and pilot.dash_left > 0, "normal boost action and dash pose")
	check_planted("grounded boost")
	await capture("04-boost")
	Input.action_release("dash")
	await ticks(14)

	Input.action_press("walk_left")
	await ticks(15)
	Input.action_release("walk_left")
	await ticks(8)
	check(pilot.face < 0 and pilot.rig.facing < 0, "left input mirrors the full rig")
	var turned := joints()
	check(turned["grip"].is_equal_approx(rest["grip"] * Vector2(-1, 1)), "grip is mirrored with the wrist")
	await capture("05-facing-left")
	await verify_shot(-1, "06-pulse-left")

	Input.action_press("fit")
	await ticks(2)
	Input.action_release("fit")
	check(pilot.weapon == ScrapCatalog.weapon("blade") and pilot.rig.weapon == pilot.weapon, "the field swap equips the existing blade")
	check(pilot.rig.chassis.dorsal.texture.resource_path == PALETTE_PATH + "dorsal.png", "dorsal art remains mounted during hand-weapon swap")
	await capture("07-field-swap")
	Input.action_press("attack")
	await ticks(15)
	Input.action_release("attack")
	check(has_effect("slash", -1), "swapped weapon uses the normal melee attack")
	await capture("08-blade-left")
	await ticks(25)

	Input.action_press("fit")
	await ticks(2)
	Input.action_release("fit")
	check(pilot.weapon == ScrapCatalog.weapon("pulse") and pilot.visual_weapon().sprite.resource_path == PALETTE_PATH + "pulse.png",
		"fitting pulse again restores its scenario skin")
	await capture("09-pulse-refitted")

	if failures == 0:
		print("DRAGON PASS: base ROOK, joint anchors, planted stride/boost, inherited movement, mirrored grip/barrel, pulse shots, swap and refit%s" %
			(" and %d native captures" % captures if captures else ""))
	game.audio.stop_audio()
	await create_timer(.16).timeout
	quit(failures)

func verify_shot(direction: float, name: String) -> void:
	var right := pilot.rig.firing_tip(1, .5)
	var left := pilot.rig.firing_tip(-1, .5)
	check(is_equal_approx(right.x, -left.x) and is_equal_approx(right.y, left.y) and right.x > 32,
		"muzzle transform mirrors about pilot origin")
	Input.action_press("attack")
	for tick in range(20):
		await process_frame
		if has_effect("pulse_flash", direction):
			break
	Input.action_release("attack")
	var has_tracer := false
	for dot in battle.bullets:
		var velocity: Vector2 = dot["v"]
		var offset: Vector2 = dot["visual_offset"]
		if velocity.x * direction > 0 and offset.x * direction > 10 and absf(offset.y) < 21:
			has_tracer = true
	check(has_effect("pulse_flash", direction) and has_tracer and pilot.rig.pose == "shoot",
		"pulse flash, visible tracer and pose match direction %s" % direction)
	for puff in battle.effects:
		if puff["kind"] == "pulse_flash" and puff["face"] == direction:
			var marker: Vector2 = pilot.position + joints()["muzzle"]
			check(marker.distance_to(puff["p"]) < 2.0, "flash meets current muzzle in direction %s" % direction)
	await capture(name)

func joints() -> Dictionary:
	return pilot.rig.call("landmarks")

func check_planted(label: String) -> void:
	var points := joints()
	var low_sole := maxf(points["front_sole"].y, points["rear_sole"].y)
	check(absf(low_sole) < 1.05, "%s keeps a sole on the floor within one rendered pixel (%.2f px)" % [label, low_sole])

func has_effect(kind: String, direction: float) -> bool:
	for puff in battle.effects:
		if puff["kind"] == kind and puff["face"] == direction:
			return true
	return false

func ticks(count: int) -> void:
	for tick in count:
		await process_frame

func capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := capture_dir.path_join(name + ".png")
	var frame := root.get_texture().get_image()
	var saved := frame.save_png(path) == OK
	check(saved and frame.get_size() == Vector2i(640, 360), "native-size viewport saved to " + path)
	if saved:
		captures += 1
