extends SceneTree
## Capture the live hangar, generated terrain and boss encounters at the game's native resolution.
const OUTPUT: String = "res://art_work/expansion/v003_m1/previews"
const FRAME_NAMES: Array[String] = ["sec01_conveyor_pixelfx", "sec02_opensky_updraft",
	"sec03_ice_lasergate", "sec04_convoy_dreadnought", "sec05_orbital_seraph"]

var game: Node
var saved: int = 0

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("M1 previews require a rendering display.")
		quit(1)
		return
	root.size = Vector2i(640, 360)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://m1-previews-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.profile.locale = "ko"
	var slots: Dictionary = {"arms_l": "dreadnought_arms", "arms_r": "sentry_arms", "main_1": "rail_repeater",
		"main_2": "blade", "dorsal_1": "orbital_funnel", "dorsal_2": "micro_missile", "booster": "seraph_wings"}
	for slot: String in slots:
		var item: Dictionary = game.profile.add_part_to_stash(slots[slot])
		game.profile.equip_slot_uid(slot, item["uid"])
	game.set_hangar_tab("assembly")
	game.select_equip_slot("arms_l")
	await snap("hangar_2dir_right_ko")
	game.rotate_hangar_view(1)
	await snap("hangar_2dir_left_ko")
	for i: int in range(1, 5):
		game.profile.record_sector_clear("SEC-%02d" % i, i * 112.0)
	game.profile.pending_wreck = {"active": true, "sector": "SEC-05", "zone": 3}
	game.set_hangar_tab("sortie")
	game.select_operation("SEC-05")
	await snap("hangar_5sectors_ko")
	game.profile.pending_wreck.clear()
	for index: int in range(5):
		game.launch_procedural("SEC-%02d" % (index + 1), 1, {}, 1.0, 211)
		var arena: ScrapBattle = game.battle
		arena.set_physics_process(false)
		arena.player.set_physics_process(false)
		arena.shake_enabled = false
		await physics_frame
		await physics_frame
		stage(arena, index)
		await snap(FRAME_NAMES[index])
		game.remove_child(arena)
		game.battle = null
		arena.queue_free()
		await process_frame
	game.audio.stop_audio()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	game.queue_free()
	await process_frame
	var drain_until: int = Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < drain_until:
		await process_frame
	print("M1 PREVIEWS ", saved, "/8")
	quit(0 if saved == 8 else 1)

func stage(arena: ScrapBattle, index: int) -> void:
	var zone: int = arena.boss_index()
	var focus: Vector2
	var pilot: Vector2
	arena.elapsed = 18.0
	arena.visual_time = 1.36
	match index:
		0:
			var vent: Dictionary = arena.mission.hazards.front()
			zone = vent["zone"]
			var at: Vector2 = vent["at"]
			var strip: Rect2 = arena.mission.conveyors.front()["rect"]
			pilot = Vector2(clampf(strip.get_center().x, at.x + 80, at.x + 240), at.y - 1)
			focus = (at + pilot) * 0.5
			arena.elapsed = 4 * float(vent["period"]) + fposmod(float(vent["period"]) - .62 - float(vent["phase"]), vent["period"])
		1:
			var gap: Dictionary = arena.mission.chasms.front()
			zone = gap["zone"]
			var rect: Rect2 = gap["rect"]
			focus = Vector2(rect.get_center().x, rect.position.y)
			pilot = focus + Vector2(4, -64)
			arena.visual_time = 0.4
		2:
			var barrier: Dictionary = arena.mission.laser_barriers.front()
			zone = barrier["zone"]
			focus = barrier["at"]
			pilot = focus - Vector2(80, 1)
			arena.elapsed = 12.21
		_:
			var room: Dictionary = arena.mission.sectors[zone]
			focus = Vector2(Rect2(room["rect"]).get_center().x - 74, room["floor_y"])
			pilot = focus - Vector2(120, 0)
	var current: Dictionary = arena.mission.sectors[zone]
	arena.player.position = current["spawn"]
	arena.step_encounter(0)
	arena.player.position = pilot
	arena.player.face = -1.0 if index == 0 else 1.0
	arena.player.velocity = Vector2(0, -150 if index == 1 else 0)
	arena.player.update_rig()
	if index >= 3:
		arena._process(0.75)
	for foe: ScrapHostile in arena.live.duplicate():
		foe.set_physics_process(false)
		if foe.is_boss():
			foe.face = -1
			foe.rig.facing = -1
			foe.pattern = 0 if index == 3 else 2
			foe.state = "action"
			foe.action_clock = 0
			foe.shot = 0
			foe.boss_update(0.03, pilot - foe.position)
			if index == 4:
				for tick: int in range(14):
					arena.step_projectiles(1.0 / 60.0)
				for escort: ScrapHostile in arena.live:
					escort.set_physics_process(false)
	arena.latest_time = 0
	arena.view = arena.graph_camera_target(focus - Vector2(0, 107)).round()
	arena.camera.position = arena.view
	arena.field.update_view(arena.view, pilot.x, 1, pilot)
	arena.set_process(false)
	for puff: Dictionary in arena.effects:
		puff["time"] = float(puff["life"]) * 0.30
	arena.queue_redraw()
	arena.foreground.queue_redraw()
	game.ui.update_hud()

func snap(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	if picture.get_size() == Vector2i(640, 360) and picture.save_png(OUTPUT.path_join(label + ".png")) == OK:
		saved += 1
	else:
		printerr("Invalid capture ", label, " ", picture.get_size())
