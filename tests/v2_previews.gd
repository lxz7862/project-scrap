extends SceneTree
## Capture the shipping hangar and battle HUD at their native resolution.

const OUTPUT: String = "res://art_work/expansion/v002/previews/"
const PARTS: Dictionary = {
	"arms_l": "rivet_arms", "arms_r": "sentry_arms", "main_1": "blade",
	"main_2": "cannon", "dorsal_1": "micro_missile", "dorsal_2": "back_rail",
	"legs": "bulwark_legs",
}

var game: Node
var failures: int = 0
var captured: int = 0
var hangar_silhouettes: Array[PackedByteArray] = []
var locale: String = "en"
var destination: String

func _initialize() -> void:
	call_deferred("capture_all")

func capture_all() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A rendering display is required for native screenshots.")
		quit(1)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() >= 1:
		locale = args[0]
	destination = args[1] if args.size() >= 2 else ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(640, 360)
	game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://v2-visual-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.profile.locale = locale
	for slot: String in PARTS:
		var part: Dictionary = game.profile.add_part_to_stash(PARTS[slot])
		if not game.profile.equip_slot_uid(slot, part["uid"]):
			failures += 1
	game.set_hangar_tab("assembly")
	game.select_equip_slot("arms_l")
	for direction: String in ["right", "left"]:
		await snap("hangar_2dir_" + direction)
		game.rotate_hangar_view(1)
	game.launch_procedural("SEC-01", 1, {}, 1.0, 211)
	var battle: ScrapBattle = game.battle
	var pilot: ScrapPilot = battle.player
	var room: Dictionary = battle.mission.sectors[0]
	battle.step_encounter(0)
	var best_x: float = 160
	var clearance: float = -1.0
	for x: int in range(300, 650, 4):
		var distance: float = INF
		for signboard: Dictionary in battle.mission.signs:
			distance = minf(distance, absf(x - Vector2(signboard["at"]).x))
		for foe: ScrapHostile in battle.live:
			distance = minf(distance, absf(x - foe.position.x))
		if distance > clearance:
			best_x = x
			clearance = distance
	pilot.position = Vector2(best_x, float(room["floor_y"]) - 1)
	# Hold a stable pose on the entry deck so the pair differs only by facing.
	for i: int in range(6):
		await physics_frame
	battle.set_process(false)
	battle.set_physics_process(false)
	pilot.set_physics_process(false)
	pilot.rig.set_process(false)
	pilot.rig.clock = 0.0
	battle.elapsed = 13.0
	for face: float in [1.0, -1.0]:
		pilot.face = face
		pilot.update_rig()
		pilot.rig.queue_redraw()
		battle.view = Vector2(clampf(pilot.position.x, Rect2(room["rect"]).position.x + 320, Rect2(room["rect"]).end.x - 320), pilot.position.y - 111)
		battle.camera.position = battle.view
		battle.field.update_view(battle.view, pilot.position.x, 1.0, pilot.position)
		game.ui.update_hud()
		await snap("combat_lr_facing_" + ("right" if face > 0 else "left"))
	await close_sortie()
	game.launch_procedural("SEC-02", 1, {}, 1.0, 3)
	battle = game.battle
	var pad: Dictionary = battle.mission.jump_pads[0]
	var shaft_room: Dictionary = battle.mission.sectors[pad["zone"]]
	# Revisit the lift after clearing the shaft and its upper landing so the
	# minimap records the route and the physical pad stays visible.
	battle.player.position = shaft_room["spawn"]
	battle.step_encounter(0)
	clear_room(battle)
	for neighbor: int in shaft_room["neighbors"]:
		var landing: Dictionary = battle.mission.sectors[neighbor]
		if Vector2i(landing["grid"]).y < Vector2i(shaft_room["grid"]).y:
			battle.player.position = landing["spawn"]
			battle.step_encounter(0)
			clear_room(battle)
			break
	battle.player.position = shaft_room["spawn"]
	battle.step_encounter(0)
	for tick: int in range(60):
		await physics_frame
	var pad_at: Vector2 = pad["at"]
	var shaft_pos: Vector2 = pad_at + Vector2(-61, -2)
	await stage(battle, shaft_room, shaft_pos, pad_at + Vector2(0, -111))
	await snap("map_vertical_shaft_sec02")
	await close_sortie()
	game.launch_procedural("SEC-03", 1, {}, 1.0, 8888)
	battle = game.battle
	for device: Dictionary in battle.mission.destructibles:
		if device["kind"] == "power_core":
			var core_room: Dictionary = battle.mission.sectors[device["zone"]]
			var core: Rect2 = device["rect"]
			if core.get_center().x - Rect2(core_room["rect"]).position.x < 240:
				continue
			var at: Vector2 = Vector2(core.get_center().x - 112, float(core_room["floor_y"]) - 1)
			await stage(battle, core_room, at, at + Vector2(105, -100))
			await snap("map_sabotage_cryo_sec03")
			break
	game.audio.stop_audio()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	game.queue_free()
	await process_frame
	# The audio server releases playback objects on its mixer thread.
	var drain_until: int = Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < drain_until:
		await process_frame
	if captured != 6:
		printerr("Expected 6 saved frames, got ", captured)
		failures += 1
	if failures == 0:
		print("V2 CAPTURE PASS ", locale, " ", destination)
	quit(1 if failures > 0 else 0)

func clear_room(battle: ScrapBattle) -> void:
	for obj in battle.terrain_devices.objects.duplicate():
		if obj.zone == battle.sector and obj.kind == "power_core":
			battle.terrain_devices.damage_object(obj, obj.hp)
	var room: Dictionary = battle.mission.sectors[battle.sector]
	for wave: int in range(room["squads"].size() + 1):
		for foe: ScrapHostile in battle.live.duplicate():
			if foe.room_index == battle.sector:
				foe.damage(9999, 0, foe.position.x, true)
		battle.step_encounter(0)

func close_sortie() -> void:
	var battle: ScrapBattle = game.battle
	game.remove_child(battle)
	game.battle = null
	battle.queue_free()
	await process_frame

func stage(battle: ScrapBattle, room: Dictionary, pilot_at: Vector2, camera_at: Vector2) -> void:
	battle.player.position = room["spawn"]
	battle.step_encounter(0.016)
	battle.player.position = pilot_at
	battle.player.velocity = Vector2.ZERO
	battle.player.face = 1.0
	battle.player.immunity = 2.0
	battle.elapsed = 16.0
	for i: int in range(12):
		await physics_frame
	battle.set_process(false)
	battle.set_physics_process(false)
	battle.player.set_physics_process(false)
	var bounds: Rect2 = room["rect"]
	battle.view = camera_at.clamp(bounds.position + Vector2(320, 180), bounds.end - Vector2(320, 180)).round()
	battle.camera.position = battle.view
	battle.field.update_view(battle.view, battle.player.position.x, 1.0, battle.player.position)
	battle.queue_redraw()
	game.ui.update_hud()

func snap(filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	if filename.begins_with("hangar_2dir"):
		var crop: Image = frame.get_region(Rect2i(450, 97, 172, 102))
		var background: Color = crop.get_pixel(0, 0)
		var ink: int = 0
		for y: int in range(crop.get_height()):
			for x: int in range(crop.get_width()):
				if crop.get_pixel(x, y) != background:
					ink += 1
		var pixels: PackedByteArray = crop.get_data()
		if ink < 500 or hangar_silhouettes.has(pixels):
			printerr("Missing or repeated turntable image in ", filename)
			failures += 1
		hangar_silhouettes.append(pixels)
	if frame.get_size() != Vector2i(640, 360) or frame.save_png(destination.path_join(filename + ".png")) != OK:
		failures += 1
		printerr("Invalid capture ", filename)
	else:
		captured += 1
