extends SceneTree
## End-to-end integration & visual capture suite for the 10-slot Procedural Mecha Extraction Roguelike systems.

const SECTOR_TRACKS := {
	"SEC-01": "sortie", "SEC-02": "sec02_viaduct", "SEC-03": "sec03_cryo",
	"SEC-04": "sec04_convoy", "SEC-05": "sec05_orbital",
}
const M2_FOES := ["rivet", "sentry", "bulwark", "kite", "stalker", "mortar", "wasp", "aegis_guard",
	"warden", "arch_warden", "valkyrie", "helios", "dreadnought", "seraph"]

var failures := 0
var capture_dir := OS.get_environment("SCRAP_CAPTURE_DIR")

func _initialize() -> void:
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
	call_deferred("run_all")

func check(cond: bool, desc: String) -> void:
	if not cond:
		failures += 1
		printerr("ROGUELIKE FAIL: ", desc)

func snap(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(capture_dir.path_join(name + ".png"))

func send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await process_frame
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await process_frame

func run_all() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://scrap-roguelike-e2e-%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	root.add_child(game)
	await process_frame

	check_audio_library(game.audio)
	check_preview_rig(game.ui.canvas, Vector2(2, 2), "title")
	game.set_hangar_tab("assembly")
	check_preview_rig(game.ui.canvas.get_node("Turntable"), Vector2.ONE, "hangar")

	# 1. Verify QA Bug Fixes: ESC modal stack & English button non-overlap
	game.show_hangar()
	await process_frame
	game.ui.controls_popup()
	await process_frame
	check(game.ui.has_modal(), "controls popup registers modal handler")
	await send_key(KEY_ESCAPE)
	check(game.screen == "hangar" and not game.ui.has_modal(), "ESC in Hangar Controls popup stays in Hangar")

	game.show_settings()
	await snap("new_01_settings_ko")
	game.ui.licenses_popup()
	await snap("new_02_licenses_popup")
	await send_key(KEY_ESCAPE)
	check(game.screen == "settings", "ESC in Licenses popup returns to Settings")

	game.toggle_language()
	game.show_operation()
	await process_frame
	var via_btn: Control = game.ui.focus_targets.get("viaduct")
	var back_x := 410.0
	check(via_btn != null and via_btn.position.x + via_btn.size.x <= back_x, "English Operation viaduct button does not overlap Back button")
	await snap("new_03_operation_en_fixed")
	game.profile.locale = "ko"
	check_old_profile()
	preload("res://tests/v2_assembly_checks.gd").run(game, check)
	check_generation()
	preload("res://tests/v2_graph_checks.gd").run(check)

	# 2. Verify 10-Slot Stash, Synthesis (Tier + Hybrid + Random Affixes), Shop & Facility Upgrades
	var p: ScrapProfile = game.profile
	p.scrap = 400
	var p1 := p.add_part_to_stash("pulse", 1)
	var p2 := p.add_part_to_stash("pulse", 1)
	var mk2 := p.synthesize_stash_items(p1["uid"], p2["uid"])
	check(not mk2.is_empty() and int(mk2["tier"]) == 2 and mk2["affixes"].size() == 1,
		"tier synthesis upgrades 2x Mk.I pulse into Mk.II with 1 random affix")

	var hp_a := p.add_part_to_stash("pulse", 1)
	var hp_b := p.add_part_to_stash("cannon", 1)
	var lance := p.synthesize_stash_items(hp_a["uid"], hp_b["uid"])
	check(not lance.is_empty() and lance["base_id"] == "plasma_lance" and p.discovered_recipes.has("rec_plasma_lance"),
		"cross-part synthesis creates Plasma Lance and records recipe permanently")

	var sb_a := p.add_part_to_stash("blade", 1)
	var sb_b := p.add_part_to_stash("rivet_arms", 1)
	var sblade := p.synthesize_stash_items(sb_a["uid"], sb_b["uid"])
	check(not sblade.is_empty() and sblade["base_id"] == "shock_blade", "cross-part synthesis creates Shockwave Blade")

	# Populate full 10-slot custom assembly
	var h_it := p.add_part_to_stash("kite_head", 1)
	var c_it := p.add_part_to_stash("bulwark_core", 1)
	var a_it := p.add_part_to_stash("dragon_arms", 1)
	var l_it := p.add_part_to_stash("dragon_legs", 1)
	var b_it := p.add_part_to_stash("kite_booster", 1)
	var d1_it := p.add_part_to_stash("micro_missile", 1)
	var d2_it := p.add_part_to_stash("back_rail", 1)
	check(p.equip_slot_uid("head", h_it["uid"]), "equip head")
	check(p.equip_slot_uid("core", c_it["uid"]), "equip core")
	check(p.equip_slot_uid("arms_l", a_it["uid"]), "equip left arm")
	var other_arm: Dictionary = p.add_part_to_stash("sentry_arms", 1)
	check(p.equip_slot_uid("arms_r", other_arm["uid"]), "equip right arm")
	check(p.equip_slot_uid("legs", l_it["uid"]), "equip legs")
	check(p.equip_slot_uid("booster", b_it["uid"]), "equip booster")
	check(p.equip_slot_uid("main_1", lance["uid"]), "equip main_1")
	check(p.equip_slot_uid("main_2", sblade["uid"]), "equip main_2")
	check(p.equip_slot_uid("dorsal_1", d1_it["uid"]), "equip dorsal_1")
	check(p.equip_slot_uid("dorsal_2", d2_it["uid"]), "equip dorsal_2")

	# Add extra pair so Synthesis tab visually displays available fusion options too
	p.add_part_to_stash("kite_booster", 1)
	p.add_part_to_stash("rook_booster", 1)
	check(p.buy_upgrade("stash_lv") and p.stash_limit() == 32, "facility upgrade expands stash to 32")
	check( not p.buy_shop_item(0).is_empty(), "rotating supply post purchase works")

	# Verify disk reload of 10-slot loadout, recipes, upgrades & affixes
	var disk_check := ScrapProfile.new()
	disk_check.path = game.profile_path
	disk_check.load_profile()
	check(disk_check.discovered_recipes.has("rec_plasma_lance") and disk_check.stash_limit() == 32 and disk_check.has_any_custom_equipped(),
		"10-slot loadout, recipes and upgrades persist cleanly on disk")

	game.set_hangar_tab("assembly")
	await snap("new_04_hangar_10slot_assembly")
	game.set_hangar_tab("synth")
	await snap("new_05_hangar_synthesis")
	game.set_hangar_tab("supply")
	await snap("new_06_hangar_supply_upgrades")
	game.set_hangar_tab("sortie")
	await snap("new_07_hangar_operations")
	await check_operations(game)

	# 3. Launch Procedural SEC-01: Test Pause+Popup ESC fix, Low-Energy Guard fix, 4-Weapon Independent Fire, Sensor Auto-Aim vs Kite!
	game.launch_procedural("SEC-01", 1, {}, 1.0, 4242)
	await physics_frame
	await physics_frame
	var battle: ScrapBattle = game.battle
	var pilot: ScrapPilot = battle.player
	check(battle.extraction_mode and battle.mission.is_procedural, "procedural extraction battle launched")
	check_minimap(game)
	check(pilot.cargo_limit >= 7 and pilot.max_air_dashes == 2, "Bulwark Core cargo=7 and Kite Booster air_dashes=2 applied")

	# Pause -> Controls Popup -> ESC stays paused!
	await send_key(KEY_ESCAPE)
	check(game.screen == "pause" and paused, "battle paused")
	game.ui.controls_popup()
	await process_frame
	await send_key(KEY_ESCAPE)
	check(game.screen == "pause" and paused, "ESC inside Pause Controls popup closes popup WITHOUT unpausing battle")
	game.resume()
	await physics_frame

	# Low-Energy Fake Guard Bug Fix Verification
	for f in battle.live:
		f.queue_free()
	battle.live.clear()
	battle.cleared_rooms[0] = true
	pilot.energy = 8.0
	Input.action_press("guard")
	await physics_frame
	await physics_frame
	check(pilot.guard == false and pilot.energy > 8.0, "low energy (< guard cost) no longer raises fake shield or freezes EN regen")
	Input.action_release("guard")
	pilot.energy = pilot.max_energy

	# Head Sensor Semi-Auto Aim vs Airborne Kite + 4-Weapon Simultaneous Fire!
	var sensor_test_floor: float = battle.mission.sectors[0]["floor_y"]
	pilot.position = Vector2(520, sensor_test_floor - 1)
	battle.view = pilot.position + Vector2(60, -75)
	battle.camera.position = battle.view
	var kite := ScrapHostile.new()
	kite.arena = battle
	kite.kind = "kite"
	kite.position = pilot.position + Vector2(130, -83)
	kite.home = kite.position
	kite.patrol = Vector2(450, 760)
	kite.cooldown = 99.0
	battle.live.append(kite)
	battle.add_child(kite)
	await physics_frame
	await physics_frame
	check(pilot.aim_angle < -0.15, "Head sensor auto-tilts aim upward toward hovering Kite (angle=%.2f)" % pilot.aim_angle)

	var kite_hp0 := kite.hp
	Input.action_press("attack")
	Input.action_press("dorsal_1")
	for i in range(26):
		await physics_frame
		if i == 8:
			game.ui.update_hud()
			await snap("new_08_4weapon_sensor_aim_combat")
	Input.action_release("attack")
	Input.action_release("dorsal_1")
	check(kite == null or not is_instance_valid(kite) or kite.hp < kite_hp0, "standing sensor-aimed shot + dorsal missiles hit airborne Kite")
	for f in battle.live:
		if is_instance_valid(f):
			f.queue_free()
	battle.live.clear()

	# Test Field Welder Cargo Compression + Mid-Run Emergency Airlock Extraction!
	battle.cargo_items.clear()
	battle.cargo_items.append(ScrapLoadoutDB.make_item("c_1", "rook_booster", 1, []))
	battle.cargo_items.append(ScrapLoadoutDB.make_item("c_2", "rook_booster", 1, []))
	battle.refresh_cargo_weight()
	pilot.position = battle.mission.welder_points[0] - Vector2(4, 1)
	await physics_frame
	check(battle.near_welder() == 0, "pilot stands at Zone 3 lower-route Field Welder")
	battle.use_field_welder(0)
	check(battle.cargo_items.size() == 1 and int(battle.cargo_items[0]["tier"]) == 2,
		"Field Welder fuses 2x cargo items into 1x Mk.II item freeing cargo space")

	pilot.position = battle.mission.emergency_exits[0] - Vector2(4, 1)
	var vault_before_exit := game.profile.scrap as int
	battle.scrap_earned = 10
	await physics_frame
	check(battle.try_terminal_interaction(), "Emergency Airlock triggers extraction for 25 Scrap")
	await process_frame
	await process_frame
	check(game.screen == "report" and game.report["success"], "Emergency Airlock reaches successful debrief")
	check(game.profile.scrap == vault_before_exit - 15, "emergency exit charges exactly 25 from field and vault scrap")
	check(game.profile.sector_clears["SEC-01"] == 0 and game.profile.sector_best["SEC-01"] == 0.0
		and not game.profile.unlocked_sectors.has("SEC-02"), "pre-boss emergency exit banks cargo without recording a boss clear")
	await snap("new_09_extraction_debrief")

	# 4. Soulslike Death -> Rogue Wreck Doppelganger -> Instant Field Re-board -> Post-Boss Deep Descent!
	game.show_hangar()
	check(game.profile.has_any_custom_equipped(), "custom 10-slot mech intact after emergency extraction")
	game.launch_procedural("SEC-01", 1, {}, 1.0, 7777)
	await physics_frame
	battle = game.battle
	pilot = battle.player
	check(game.audio.song == SECTOR_TRACKS["SEC-01"], "foundry sector music at launch")
	check_native_foes(battle)
	# Simulate dying in Zone 2 (index 2)
	pilot.position = battle.mission.sectors[2]["spawn"]
	battle.field.update_view(pilot.position, pilot.position.x, 0.016)
	pilot.die()
	for i in range(62):
		await physics_frame
	await process_frame
	check(game.screen == "report" and not game.report["success"], "death transitions to failure debrief")
	check(bool(game.profile.pending_wreck.get("active", false)) and int(game.profile.pending_wreck["zone"]) == 2,
		"death records 10-slot custom gear in pending_wreck at Zone 2")
	check(not game.profile.has_any_custom_equipped(), "equipped slots stripped to default free ROOK after death")

	# Force Rogue Wreck encounter on rescue run!
	game.profile.pending_wreck["force_rogue"] = true
	game.show_hangar()
	game.set_hangar_tab("sortie")
	await snap("new_10_hangar_wreck_alert")

	game.launch_procedural("SEC-01", 1, {}, 1.0, 7777)
	await physics_frame
	battle = game.battle
	pilot = battle.player
	check(not pilot.active_slots.get("main_1", {}).is_empty() == false, "deployed in free default ROOK for rescue")
	check(battle.player.rig.chassis.core.texture.resource_path.ends_with("/rook_hd_core.png"),
		"free rescue loadout uses the extraction ROOK core")
	battle.sector = 2
	battle.active = false
	pilot.position = battle.mission.sectors[2]["spawn"]
	for i in range(6):
		await physics_frame
	var rogue: ScrapHostile = null
	for f in battle.live:
		if f.kind == "rogue_wreck":
			rogue = f
	check(rogue != null, "Rogue Wreck doppelganger spawned wearing player's fallen custom mech")
	if rogue != null:
		check(rogue.rig.scale.is_equal_approx(Vector2.ONE), "recovered-loadout wreck renders at 1x")
		pilot.position = rogue.position - Vector2(95, 0)
		battle.view = rogue.position + Vector2(-30, -65)
		battle.camera.position = battle.view
		game.ui.update_hud()
		await snap("new_11_rogue_wreck_encounter")
		rogue.damage(9999, 0.5, pilot.position.x)
		await physics_frame
	check(bool(battle.wreck_site.get("active", false)), "defeating Rogue Wreck drops recoverable Wreck Beacon")
	pilot.position = battle.wreck_site["position"]
	battle.view = pilot.position + Vector2(0, -65)
	battle.camera.position = battle.view
	game.ui.update_hud()
	await snap("new_12_wreck_beacon_recovery")

	battle.claim_wreck(true)
	check(battle.wreck_recovered and pilot.slot_weapon_id("main_1") == "plasma_lance",
		"instant field re-board restores Plasma Lance & custom 10-slot assembly in the field")

	# Test Post-Boss Continuous Deep Descent (SEC-01 Depth 1 -> SEC-02 Depth 2)!
	clear_boss_for_extraction(battle)
	pilot.position = battle.descent_point() - Vector2(0, 1)
	await physics_frame
	check(battle.try_terminal_interaction(), "Deep Descent terminal activated")
	await process_frame
	await physics_frame
	battle = game.battle
	check(game.audio.song == SECTOR_TRACKS["SEC-02"], "viaduct sector music at launch")
	check(is_instance_valid(battle) and battle.mission.code == "SEC-02" and battle.mission.depth == 2 and is_equal_approx(battle.scrap_mult, 1.5),
		"Continuous Deep Descent transitions straight into SEC-02 Depth 2 with 1.5x Scrap multiplier")

	# Carry recovered gear to the orbital spire, including a repeated apex floor.
	for depth: int in [3, 4, 5, 6]:
		clear_boss_for_extraction(battle)
		battle.player.position = battle.descent_point()
		check(battle.try_terminal_interaction(), "Deep Descent at depth %d" % (depth - 1))
		await process_frame
		await physics_frame
		battle = game.battle
		var expected_code: String = "SEC-%02d" % mini(depth, 5)
		check(game.audio.song == SECTOR_TRACKS[expected_code], expected_code + " sector music at launch")
		check(battle.mission.code == expected_code and battle.mission.depth == depth
			and battle.player.slot_weapon_id("main_1") == "plasma_lance",
			"%s at depth %d retains the recovered loadout" % [expected_code, depth])
	check(game.profile.unlocked_sectors.size() == 5, "all five deployments unlock across descent")

	# Banking on the final floor restores the rescued wreck.
	clear_boss_for_extraction(battle)
	battle.player.position = battle.extraction_point() - Vector2(0, 1)
	check(battle.try_terminal_interaction(), "Safe extraction after repeated descent")
	await process_frame
	await process_frame
	check(game.screen == "report" and game.report["success"], "Deep extraction succeeded")
	check(not bool(game.profile.pending_wreck.get("active", false)) and game.profile.has_any_custom_equipped(),
		"wreck cleared and custom 10-slot mech restored to Hangar")
	check(game.profile.unlocked_sectors.has("SEC-02"), "SEC-02 permanently unlocked")

	# 5. Soulslike Double-Death Rule Test: 2 consecutive deaths permanently destroy previous wreck while preserving meta!
	var recipes_before: int = game.profile.discovered_recipes.size()
	var stash_lim_before: int = game.profile.stash_limit()
	game.profile.record_sortie_death("SEC-02", 3)
	check(bool(game.profile.pending_wreck.get("active", false)), "first death creates wreck")
	var second_death: Dictionary = game.profile.record_sortie_death("SEC-02", 1)
	check(bool(second_death["previous_lost"]) and not bool(game.profile.pending_wreck.get("active", false)),
		"second consecutive death permanently destroys unrecovered wreck")
	check(game.profile.discovered_recipes.size() == recipes_before and game.profile.stash_limit() == stash_lim_before,
		"permanent recipe compendium and hangar upgrades survive double-death")

	await preload("res://tests/v2_gimmick_checks.gd").run(self)
	check_part_summaries()
	await preload("res://tests/m1_event_checks.gd").run(self, game, check)
	await check_sortie_polish(game)
	await check_cryo_chamber(game)
	preload("res://tests/m1_combat_checks.gd").run(game.battle, check)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	game.audio.stop_audio()
	game.queue_free()
	if failures == 0:
		print("EXTRACTION ROGUELIKE PASS: two-view hangar, five sectors, field events, combat, equipment, extraction, rescue and progression")
	if DisplayServer.get_name() != "headless":
		# The audio mixer releases stopped playbacks on wall time even with --fixed-fps.
		var drain_until := Time.get_ticks_msec() + 200
		while Time.get_ticks_msec() < drain_until:
			await process_frame
	quit(0 if failures == 0 else 1)

func check_audio_library(audio: ScrapSound) -> void:
	var tracks := SECTOR_TRACKS.values() + ["hangar", "boss", "boss_apex"]
	var effects := ["step", "land", "metal", "boost", "pulse", "blade", "cannon", "explode",
		"swap", "hurt", "ui", "tell", "salvage", "success", "failure", "parry", "rail", "missile",
		"cryo", "arc", "warp", "jumppad", "laser", "core_break", "smuggle"]
	for key: String in tracks:
		var stream := audio.tracks.get(key) as AudioStreamWAV
		check(stream != null and stream.stereo and stream.get_length() > 0
			and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "stereo looping music stream " + key)
	for key: String in effects:
		var stream := audio.clips.get(key) as AudioStreamWAV
		check(stream != null and stream.get_length() > 0, "playable effect " + key)

func check_preview_rig(parent: Node, expected: Vector2, screen: String) -> void:
	for child in parent.get_children():
		if child is ScrapRig:
			check(child.scale.is_equal_approx(expected), screen + " rig pixel scale")
			check(child.chassis.core.texture.resource_path.begins_with("res://assets/variants/hd1x/"),
				screen + " shows refitted stock ROOK")
			return
	check(false, screen + " preview rig exists")

func check_native_foes(battle: ScrapBattle) -> void:
	check(battle.player.rig.scale.is_equal_approx(Vector2.ONE), "extraction pilot renders at 1x")
	var room: Dictionary = battle.mission.sectors[battle.sector]
	for kind: String in M2_FOES:
		var elite_flags := [false, true] if not ScrapHostile.BOSS_LABELS.has(kind) else [false]
		for elite: bool in elite_flags:
			battle.spawn_squad([[kind, room["spawn"], "", room["bounds"], elite]], room["bounds"])
			var foe: ScrapHostile = battle.live.back()
			check(is_equal_approx(foe.rig.scale.x, 1.0) and is_equal_approx(foe.rig.scale.y, 1.0),
				"%s (elite=%s) renders at one world pixel per texel" % [kind, elite])
			check(foe.rig.chassis.core.texture.resource_path.begins_with("res://assets/variants/hd1x/"),
				kind + " uses a native-size core")
			check((foe.rig.elite_crest != null) == elite, kind + " displays its elite crest only on elites")
			if kind in ["sentry", "kite", "bulwark", "mortar", "wasp", "aegis_guard",
					"warden", "arch_warden", "valkyrie", "helios"]:
				check_fixed_barrel(foe)
			battle.live.erase(foe)
			foe.free()

func check_fixed_barrel(foe: ScrapHostile) -> void:
	var rig := foe.rig
	rig.pose = "shoot"
	rig.phase = .72
	for direction: float in [-1.0, 1.0]:
		foe.face = direction
		rig.facing = direction
		var origin := foe.muzzle() - foe.position
		if foe.kind == "aegis_guard":
			origin = Vector2(direction * 20, -24) # The shield emits its wave from a separate socket.
		for angle: float in [-.62, 0.0, .48]:
			rig.aim_angle = angle
			var joint := rig.native_joint(rig.aimed_weapon_joint(direction))
			var art_tip := joint * (rig.weapon.muzzle - rig.weapon.grip)
			check(art_tip.distance_to(origin) < .5, foe.kind + " drawn barrel meets emitted shot")

func check_minimap(game) -> void:
	var battle: ScrapBattle = game.battle
	var map: Control = game.ui.hud.get("minimap")
	check(map != null and map.visible, "procedural HUD has a tactical room minimap")
	if map == null:
		return
	check(map.get_rect() == Rect2(246, 33, 148, 42), "minimap lies below the sector title")
	var origin: int = battle.mission.room_index_at(battle.player.position)
	for adjacent: int in battle.mission.sectors[origin]["neighbors"]:
		check(map.known_rooms.has(adjacent), "next room visible from the entry")
	check(map.known_rooms.size() < battle.mission.sectors.size() and map.current == origin,
		"entry chart hides distant rooms and marks the player")
	var next: int = battle.mission.sectors[origin]["neighbors"][0]
	var initial: Vector2 = battle.player.position
	battle.player.position = battle.mission.sectors[next]["spawn"]
	battle.step_encounter(0.016)
	game.ui.update_hud()
	check(map.current == next and map.visited.has(next) and map.visited.has(origin),
		"room entry updates exploration history and current highlight")
	battle.player.position = initial
	battle.step_encounter(0.016)
	game.ui.update_hud()

func check_part_summaries() -> void:
	for base_id in ["kite_head", "bulwark_core", "dragon_arms", "kite_legs", "kite_booster",
			"scatter", "micro_missile", "aegis_pack"]:
		var english := ScrapLoadoutDB.part_stat_summary(base_id, "en")
		var korean := ScrapLoadoutDB.part_stat_summary(base_id, "ko")
		check(not korean.is_empty() and not english.is_empty() and korean != english,
			"localized part summary for " + base_id)
	check(ScrapLoadoutDB.part_stat_summary("kite_head", "ko") == "센서 48°/350px · +14EN",
		"Mk.I head summary shows sensor angle, range and EN")
	var cannon := ScrapLoadoutDB.make_item("stat_cannon", "cannon", 2)
	check(ScrapLoadoutDB.part_stat_summary(cannon, "en") == "DMG 80 · MAG 4",
		"weapon tier scales damage and keeps magazine capacity")
	var core := ScrapLoadoutDB.make_item("stat_core", "bulwark_core", 3)
	check(ScrapLoadoutDB.part_stat_summary(core, "en") == "HP 225 · EN 115 · DEF 21% · BAG 8",
		"Mk.III core summary matches assembly's scaling and cargo bonus")
	check(ScrapLoadoutDB.part_stat_summary("scatter", "en").contains("11×4")
		and ScrapLoadoutDB.part_stat_summary("micro_missile", "en").contains("24×3")
		and ScrapLoadoutDB.part_stat_summary("aegis_pack", "en") == "EN +38 · SHD 1.4s · CD 6.5s",
		"weapon summaries distinguish pellets, salvo and Aegis support")
	check(ScrapLoadoutDB.part_stat_summary({}, "en").is_empty()
		and ScrapLoadoutDB.part_stat_summary("wreck_core", "ko").is_empty(),
		"empty and protected cargo have no equipment stats")

func check_sortie_polish(game) -> void:
	var previous := ScrapLoadoutDB.make_item("previous_head", "rook_head")
	var incoming := ScrapLoadoutDB.make_item("cargo_head", "dragon_head", 2, ["feather_20"])
	var dismantle := ScrapLoadoutDB.make_item("cargo_scrap", "cannon", 2)
	game.launch_procedural("SEC-02", 1, {"head": previous}, 1.0, 9494)
	var battle: ScrapBattle = game.battle
	var pilot := battle.player
	var ui: ScrapInterface = game.ui
	battle.cargo_items.assign([incoming, previous, previous, previous,
		{"base_id": "wreck_core"}, dismantle])
	battle.refresh_cargo_weight()
	var scrap_before := battle.scrap_earned
	var cargo_weight := pilot.cargo_weight
	check(battle.salvage_from_cargo(4) == 0 and not battle.equip_from_cargo(4)
		and battle.salvage_from_cargo(-1) == 0 and not battle.equip_from_cargo(6),
		"protected cargo and invalid indexes reject pause actions")
	game.pause()
	check(not ui.focus_targets.has("cargo_fit_4") and not ui.focus_targets.has("cargo_salvage_4"),
		"protected wreck row exposes no cargo actions")
	await snap("new_13_pause_cargo_ko")
	game.profile.locale = "en"
	ui.build("pause")
	await process_frame
	await snap("new_14_pause_cargo_en")
	var fit: Button = ui.focus_targets.get("cargo_fit_0")
	check(fit != null, "pause cargo displays a fit action")
	if fit != null:
		check(fit.position.y + fit.size.y <= 118, "fit button stays within its cargo row")
		fit.grab_focus()
		await send_key(KEY_ENTER)
	check(pilot.active_slots["head"] == incoming and battle.cargo_items[0] == previous
		and is_equal_approx(pilot.cargo_weight, cargo_weight - ScrapLoadoutDB.item_weight(incoming)
			+ ScrapLoadoutDB.item_weight(previous)),
		"pause fit swaps gear in place and refreshes cargo weight")
	var next_page: Button = ui.focus_targets.get("cargo_next")
	check(next_page != null, "pause cargo exposes a second page beyond five items")
	if next_page != null:
		check(next_page.position.y + next_page.size.y <= 308, "cargo pager stays inside the panel")
		next_page.pressed.emit()
	var salvage: Button = ui.focus_targets.get("cargo_salvage_5")
	check(salvage != null, "second page displays the correct item action")
	if salvage != null:
		salvage.pressed.emit()
	check(battle.scrap_earned == scrap_before + ScrapLoadoutDB.item_scrap_value(dismantle)
		and battle.cargo_items.size() == 5 and battle.cargo_items[4]["base_id"] == "wreck_core"
		and ui.focus_targets.has("cargo_fit_0") and not ui.focus_targets.has("cargo_next"),
		"pause salvage awards scrap, preserves the wreck and clamps the current page")
	check(battle.popups.size() == 1, "cargo salvage creates a scrap popup")
	game.resume()

	var valkyrie := enter_boss_room(battle)
	check(valkyrie != null and valkyrie.kind == "valkyrie" and valkyrie.hp == 760.0
		and battle.latest == "valkyrie_boss_in", "SEC-02 spawns Tempest Valkyrie")
	if valkyrie == null:
		return
	await check_flying_boss(game, valkyrie)
	valkyrie.damage(9999, 0, pilot.position.x)
	check(battle.boss_defeated, "defeating Valkyrie marks the boss cleared")

	# Keep the legacy Arch-Warden callable independently of procedural boss selection.
	var room: Dictionary = battle.mission.sectors[battle.boss_index()]
	battle.spawn_squad([["arch_warden", valkyrie.position, ""]], room["bounds"])
	var boss := battle.active_boss()
	check(boss != null and boss.hp == 740.0, "legacy Arch-Warden still spawns")
	if boss == null:
		return
	battle.bullets.clear()
	battle.boss_defeated = false
	ui.update_hud()
	check(ui.hud["boss_tag"].text == "ARCH-WARDEN", "Arch-Warden has its own HUD tag")

	battle.popups.clear()
	boss.damage(25, 0.2, pilot.position.x)
	check(battle.popups.size() == 1 and battle.popups[0]["text"] == "13"
		and is_equal_approx(boss.hp, boss.max_hp - 25.0 * 0.52) and boss.stagger == 0.0,
		"extraction damage popup reports mitigated damage and preserves boss armor and stagger")
	for i in range(32):
		battle.spawn_popup(Vector2.ZERO, str(i), Color.WHITE)
	check(battle.popups.size() == 32 and battle.popups[0]["text"] == "0",
		"popup cap keeps the newest combat feedback")
	battle._process(0.59)
	check(battle.popups.is_empty(), "expired popups are removed")

	boss.state = "track"
	boss.pattern = 2
	boss.cooldown = 0.0
	boss.boss_update(0.0, pilot.position - boss.position)
	check(boss.state == "tell" and boss.pattern == 3 and is_equal_approx(boss.timer, 0.82),
		"Arch-Warden telegraphs its fourth pattern for 0.82 seconds")
	boss.timer = 0.0
	boss.boss_update(0.0, pilot.position - boss.position)
	boss.boss_update(0.02, pilot.position - boss.position)
	check(boss.state == "recover" and battle.bullets.size() == 3,
		"Arch-Warden fires three shots and recovers")
	var angles := [-0.45, -0.18, 0.08]
	for i in range(mini(battle.bullets.size(), angles.size())):
		var shot_data: Dictionary = battle.bullets[i]
		var velocity: Vector2 = shot_data["v"]
		check(shot_data["kind"] == "warning" and shot_data["damage"] == 24
			and velocity.is_equal_approx(Vector2(boss.face, angles[i]).normalized() * 275.0),
			"mortar shot uses the telegraphed direction and warning projectile stats")
	scrap_before = battle.scrap_earned
	var drops_before := battle.drops.size()
	boss.damage(9999, 0.0, pilot.position.x)
	check(battle.boss_defeated and battle.scrap_earned == scrap_before + 42
		and battle.popups.back()["text"] == "+42", "Arch-Warden defeat awards scrap and marks the boss cleared")
	var drop: Dictionary = battle.drops.back()
	check(battle.drops.size() == drops_before + 1 and drop["id"] in [
		"back_rail", "micro_missile", "dragon_head", "bulwark_core", "cannon"],
		"Arch-Warden drops a high-value part from its own loot table")
	battle.step_encounter(1.0)
	check(battle.extraction_ready, "defeating Arch-Warden opens the extraction routes")

func check_old_profile() -> void:
	var p := ScrapProfile.new()
	p.path = "user://expansion-legacy-%d.cfg" % OS.get_process_id()
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "sector_clears", {"SEC-01": 2, "SEC-02": 1})
	legacy.set_value("meta", "sector_best", {"SEC-01": 85.5, "SEC-02": 149.0})
	legacy.set_value("meta", "unlocked_sectors", ["SEC-01", "SEC-02"])
	check(legacy.save(p.path) == OK, "create two-sector pilot fixture")
	p.load_profile()
	check(p.sector_clears == {"SEC-01": 2, "SEC-02": 1, "SEC-03": 0, "SEC-04": 0, "SEC-05": 0}
		and p.sector_best == {"SEC-01": 85.5, "SEC-02": 149.0, "SEC-03": 0.0, "SEC-04": 0.0, "SEC-05": 0.0}
		and p.unlocked_sectors.has("SEC-03"), "existing SEC-02 clear carries forward into SEC-03")
	legacy.set_value("meta", "sector_clears", {"SEC-01": 0, "SEC-02": 1})
	legacy.set_value("meta", "unlocked_sectors", ["SEC-01"])
	legacy.save(p.path)
	p.load_profile()
	check(p.unlocked_sectors == ["SEC-01", "SEC-02", "SEC-03"], "legacy descent clear also unlocks the middle sector")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))
	p = ScrapProfile.new()
	p.path = "user://expansion-progression-%d.cfg" % OS.get_process_id()
	p.extract_sortie([], 0, "SEC-01", 100.0, false)
	check(p.unlocked_sectors == ["SEC-01", "SEC-02"], "first extraction unlocks Viaduct")
	p.extract_sortie([], 0, "SEC-02", 112.0, false)
	check(p.unlocked_sectors == ["SEC-01", "SEC-02", "SEC-03"], "second extraction unlocks Cryo-Reactor")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))

func check_generation() -> void:
	var first := ScrapProcedural.generate("SEC-01", 1, 1111)
	var second := ScrapProcedural.generate("SEC-01", 1, 8888)
	var again := ScrapProcedural.generate("SEC-01", 1, 1111)
	check(first.length != second.length or first.terrain != second.terrain, "distinct seeds vary map geometry")
	check(enemy_kinds(first) != enemy_kinds(second), "distinct seeds change squad composition")
	check(first.terrain == again.terrain and first.sectors == again.sectors and first.hazards == again.hazards,
		"same seed reproduces terrain, squads, and hazard phases")
	for index: int in range(5):
		var code := "SEC-%02d" % (index + 1)
		for depth in [1, 2]:
			var m := ScrapProcedural.generate(code, depth, 1111)
			check(m.biome == ["foundry", "viaduct", "cryo", "convoy", "orbital"][index] and m.sectors.size() in range(9, 12),
				code + " has a 6–8 room route plus three branches and its biome")
			check(m.sectors.back()["squads"][0][1][0][0] == ["warden", "valkyrie", "helios", "dreadnought", "seraph"][index],
				code + " has a dedicated boss")
			check(m.hazards.size() >= 2, code + " populates biome hazards")
			var roster: Array[String] = enemy_kinds(m)
			check(roster.size() > 2, "biome squads include support troops")
			for room: Dictionary in m.sectors:
				if room["kind"] == "BOSS":
					continue
				for wave: Array in room["squads"]:
					for foe: Array in wave[1]:
						if foe[0] in ["kite", "wasp"]:
							continue
						var at: Vector2 = foe[1]
						var footing: bool = false
						for surface: Dictionary in m.terrain:
							var rect: Rect2 = surface["rect"]
							if at.x >= rect.position.x + 14 and at.x <= rect.end.x - 14 and absf(at.y - rect.position.y) <= 2:
								footing = true
								break
						check(footing, "%s stands on a platform at %s" % [foe[0], at])
	check(ScrapLoadoutDB.HYBRID_RECIPES.size() == 12, "twelve hybrid recipes")
	for recipe in ScrapLoadoutDB.HYBRID_RECIPES.slice(8):
		var result := ScrapLoadoutDB.find_synthesis_match(
			ScrapLoadoutDB.make_item("a", recipe["a"]), ScrapLoadoutDB.make_item("b", recipe["b"]))
		check(result.get("out_base") == recipe["out"] and result.get("scrap_cost") == recipe["scrap"],
			"craftable " + str(recipe["out"]))

func enemy_kinds(m: ScrapMission) -> Array[String]:
	var result: Array[String] = []
	for room: Dictionary in m.sectors:
		for squad: Array in room["squads"]:
			for member in squad[1]:
				result.append(member[0])
	return result

func check_operations(game) -> void:
	var ui: ScrapInterface = game.ui
	for locale in ["ko", "en"]:
		game.profile.locale = locale
		game.set_hangar_tab("sortie")
		await process_frame
		await snap("expansion_operations_" + locale)
		var previous: Rect2 = Rect2()
		var card: Rect2 = Rect2(306, 76, 318, 178)
		for index: int in range(5):
			var code: String = "SEC-%02d" % (index + 1)
			var selector: Button = ui.focus_targets.get("select_sector_" + code)
			check(selector != null, "selector exists for " + code)
			if selector == null:
				continue
			check(not previous.intersects(selector.get_rect()) and not card.intersects(selector.get_rect()),
				locale + " sector selectors clear each other and the detail card")
			previous = selector.get_rect()
			selector.pressed.emit()
			var deploy: Button = ui.focus_targets.get("deploy_" + code)
			check(is_instance_valid(deploy) and card.encloses(deploy.get_rect())
				and deploy.disabled == (not game.profile.unlocked_sectors.has(code)), "%s %s deployment state" % [locale, code])
			var bottom: float = card.position.y
			for child: Node in ui.canvas.get_children():
				if child is Label and card.has_point(child.position):
					check(card.encloses(child.get_rect()) and child.position.y >= bottom
						and child.get_rect().end.y <= deploy.position.y, locale + " sector copy fits inside " + code)
					bottom = child.get_rect().end.y
		game.set_hangar_tab("synth")
		game.set_recipe_page(0)
		for page: int in range(2):
			await process_frame
			var rows: int = 0
			for child: Node in ui.canvas.get_children():
				if child is Label and child.position.x == 406 and child.position.y >= 99:
					rows += 1
					check(child.get_rect().end.y < 289, "recipe stays above page controls")
			check(rows == 6 and game.recipe_page == page, "six visible recipes per page in " + locale)
			if page == 0:
				ui.focus_targets["recipes_next"].pressed.emit()
		ui.focus_targets["recipes_prev"].pressed.emit()
		check(game.recipe_page == 0, "recipe back navigation")
	game.profile.locale = "ko"
	game.set_hangar_tab("sortie")

func clear_boss_for_extraction(battle: ScrapBattle) -> void:
	if battle.locked_gate():
		for obj in battle.terrain_devices.objects.duplicate():
			if obj.zone == battle.sector and obj.kind == "power_core":
				battle.terrain_devices.damage_object(obj, obj.hp)
		for wave: int in range(battle.mission.sectors[battle.sector]["squads"].size() + 1):
			for guard: ScrapHostile in battle.live.duplicate():
				if guard.room_index == battle.sector:
					guard.damage(9999, 0, guard.position.x, true)
			battle.step_encounter(0.0)
	battle.player.position = battle.mission.sectors.back()["spawn"]
	battle.step_encounter(0.0)
	var boss: ScrapHostile = battle.active_boss()
	var theme := "boss_apex" if battle.mission.code in ["SEC-04", "SEC-05"] else "boss"
	check(battle.audio.song == theme, battle.mission.code + " chamber switches music to " + theme)
	check(boss != null, "boss spawns before extraction")
	if boss != null:
		boss.damage(99999, 0, boss.position.x, true)
	battle.step_encounter(0.0)
	check(battle.extraction_ready and not battle.locked_gate(), "normal boss clearance powers both terminals")

func enter_boss_room(battle: ScrapBattle) -> ScrapHostile:
	battle.set_physics_process(false)
	battle.player.set_physics_process(false)
	battle.sector = battle.boss_index()
	battle.active = false
	var room: Dictionary = battle.mission.sectors[battle.sector]
	battle.player.position = room["spawn"]
	battle.step_encounter(0.0)
	return battle.active_boss()

func check_flying_boss(game, boss: ScrapHostile) -> void:
	var battle: ScrapBattle = game.battle
	var pilot := battle.player
	var deck: float = battle.mission.sectors[battle.boss_index()]["floor_y"]
	var is_valkyrie := boss.kind == "valkyrie"
	for locale in ["ko", "en"]:
		game.profile.locale = locale
		game.ui.update_hud()
		var label: Label = game.ui.hud["boss_tag"]
		check(not game.ui.hud["minimap"].visible and label.visible and game.ui.hud["boss"].visible,
			"active boss replaces the minimap with its own HUD")
		check(label.text == ScrapWords.word("valkyrie_boss" if is_valkyrie else "helios_boss", locale),
			"localized boss HUD for " + boss.kind)
	boss.cooldown = 3.0
	for i in range(45):
		await physics_frame
	check(boss.position.y >= deck - (106 if is_valkyrie else 60)
		and boss.position.y <= deck - (70 if is_valkyrie else 36), boss.kind + " hovers above the deck")
	var midpoint := (battle.left_bound + battle.right_bound) * 0.5
	pilot.position = Vector2(midpoint, deck)
	for pattern in range(4):
		battle.bullets.clear()
		var before_hp := pilot.hp
		pilot.immunity = 0
		boss.cooldown = 0
		await physics_frame
		check(boss.state == "tell" and boss.pattern == pattern, "%s pattern %d telegraph" % [boss.kind, pattern])
		if not capture_dir.is_empty() and pattern == 0:
			battle.view = boss.position + Vector2(0, -65)
			battle.camera.position = battle.view
			await snap("expansion_" + boss.kind + "_tell")
		# Keep the shots in the array to count each complete volley as the actor advances on real physics ticks.
		for i in range(210):
			if boss.state in ["track", "recover"]:
				break
			await physics_frame
		var shots: int = [2, 6, 3, 2][pattern] if is_valkyrie else [0, 15, 2, 2][pattern]
		check(battle.bullets.size() == shots, "%s pattern %d produced %d shots (expected %d)" % [
			boss.kind, pattern, battle.bullets.size(), shots])
		if pattern == 0:
			check(pilot.hp < before_hp, boss.kind + " damages a pilot on the floor")
		if not is_valkyrie and pattern == 2:
			check(battle.live.size() == 2 and battle.live[1].kind == "wasp", "Helios deploys a live escort")
			for shot in battle.bullets:
				check(shot["damage"] == 26 and is_equal_approx(Vector2(shot["v"]).length(), 320.0),
					"Helios fires targeted cryo rails")
			for foe in battle.live:
				if foe.kind == "wasp":
					foe.set_physics_process(false)
		if pattern == 3:
			check(boss.state == "recover" and absf(boss.position.y - deck) < 1.0
				and is_equal_approx(boss.timer, 1.65 if is_valkyrie else 1.75)
				and battle.latest == "boss_open", boss.kind + " lands and exposes armor")
			var armor_before := boss.hp
			boss.damage(10, 1.0, pilot.position.x)
			check(is_equal_approx(armor_before - boss.hp, 14.5), "open core takes 1.45x damage")
		else:
			check(boss.state == "track", boss.kind + " completes airborne pattern")

func check_cryo_chamber(game) -> void:
	var prior: ScrapBattle = game.battle
	prior.player.position = prior.extraction_point()
	check(prior.try_terminal_interaction(), "extract from cleared boss chamber")
	await process_frame
	await process_frame
	game.launch_procedural("SEC-03", 1, {}, 1.0, 8888)
	var battle: ScrapBattle = game.battle
	await physics_frame
	check_hazard(battle)
	await check_regular_enemies(battle)
	var boss := enter_boss_room(battle)
	check(boss != null and boss.kind == "helios" and boss.hp == 920.0
		and battle.latest == "helios_boss_in", "SEC-03 spawns Helios Core")
	if boss == null:
		return
	var boss_room: Dictionary = battle.mission.sectors[battle.boss_index()]
	var refuge_y: float = float(boss_room["floor_y"]) - 68
	var perches: Array[Rect2] = []
	for entry in battle.mission.terrain:
		var rect: Rect2 = entry["rect"]
		if Rect2(boss_room["rect"]).encloses(rect) and entry["style"] == "grate" and rect.position.y == refuge_y:
			check(is_equal_approx(rect.size.x, 156.0), "cryo refuge width")
			perches.append(rect)
	check(perches.size() == 2, "cryo chamber has two elevated refuges")
	await check_flying_boss(game, boss)
	if not perches.is_empty():
		var pilot := battle.player
		pilot.position = Vector2(perches[0].get_center().x, refuge_y)
		pilot.immunity = 0
		var hp := pilot.hp
		boss.state = "action"
		boss.pattern = 0
		boss.action_clock = 0
		boss.shot = 0
		boss.boss_update(0.016, pilot.position - boss.position)
		check(pilot.hp == hp, "elevated grate avoids the floor surge")
	# Two subsequent deploy attempts should bring the escort to the cap and hold it there.
	for attempt in range(2):
		boss.state = "action"
		boss.pattern = 2
		boss.action_clock = 0
		boss.shot = 0
		boss.boss_update(0.016, battle.player.position - boss.position)
		check(battle.live.size() == 3, "Helios keeps at most two escorts")

func check_hazard(battle: ScrapBattle) -> void:
	var pilot := battle.player
	var h: Dictionary = battle.mission.hazards[0]
	pilot.position = h["at"]
	pilot.immunity = 0
	pilot.hp = pilot.max_hp
	pilot.energy = pilot.max_energy
	for moment in [0.2, 2.2, 3.0]:
		battle.elapsed = fposmod(moment - float(h["phase"]), float(h["period"]))
		battle.step_hazards()
		if moment < 3.0:
			check(pilot.hp == pilot.max_hp, "hazard idle and warning phases are safe")
	check(is_equal_approx(pilot.max_hp - pilot.hp, 15.0 * (1.0 - pilot.armor_mitigation))
		and is_equal_approx(pilot.energy, pilot.max_energy - 12), "active cryo jet damages HP and drains EN")
	var hp := pilot.hp
	var en := pilot.energy
	battle.step_hazards()
	check(pilot.hp == hp and pilot.energy == en, "cryo jet respects immunity")
	pilot.hp = pilot.max_hp

func check_regular_enemies(battle: ScrapBattle) -> void:
	var pilot := battle.player
	battle.set_physics_process(false)
	pilot.set_physics_process(false)
	# Use the open center of the reactor floor, apart from other squads and hazards.
	var room: Dictionary = battle.mission.sectors[battle.boss_index()]
	var bounds: Vector2 = room["bounds"]
	var center := (bounds.x + bounds.y) * 0.5
	for kind in ["stalker", "mortar", "wasp", "aegis_guard"]:
		var airborne: bool = kind == "wasp"
		var at := Vector2(center, float(room["floor_y"]) - (65 if airborne else 1))
		battle.spawn_squad([[kind, at, ""]], bounds)
		var foe: ScrapHostile = battle.live.back()
		foe.set_physics_process(false)
		var expected_hp: int = {"stalker": 64, "mortar": 108, "wasp": 40, "aegis_guard": 126}[kind]
		check(foe.hp == expected_hp, "spawn HP for " + str(kind))
		pilot.position = Vector2(center + (180 if kind == "mortar" else 90), room["floor_y"])
		pilot.immunity = 0
		if kind == "aegis_guard":
			foe.face = 1
			foe.damage(10, 0, center + 25)
			foe.damage(10, 0, center - 25)
			check(is_equal_approx(foe.hp, expected_hp - 12.8), "Aegis shield distinguishes front and flank")
			pilot.face = -1
			var lance := ScrapLoadoutDB.make_item("field_lance", "cryo_lance")
			battle.player_weapon_fire(pilot, ScrapLoadoutDB.build_scrap_weapon(lance), "cryo_lance", lance, 0, 0)
			for tick in range(10):
				battle.step_projectiles(1.0 / 60)
			check(is_equal_approx(foe.hp, expected_hp - 12.8 - 52), "a frontal Cryo Lance shot penetrates the shield")
			foe.stagger = 0
		foe.cooldown = 0
		foe.regular_update(pilot.position - foe.position)
		check(foe.state == "tell", str(kind) + " telegraphs an attack")
		battle.bullets.clear()
		foe.timer = 0
		foe.regular_update(pilot.position - foe.position)
		match kind:
			"stalker":
				check(foe.state == "action" and foe.velocity == Vector2(330, -175), "Stalker launches its pounce")
				pilot.position.x = center + 20
				var hp := pilot.hp
				foe.regular_update(pilot.position - foe.position, 0.28)
				check(pilot.hp < hp, "Stalker slash connects")
			"mortar":
				check(battle.bullets.size() in [1, 2] and battle.bullets[0].get("gravity") == 460.0
					and battle.bullets[0].get("aoe") == 44.0 and battle.bullets[0]["visual_clip"] == "hostile_shell",
					"Mortar fires a ballistic shell with shell art")
				var hp := pilot.hp
				for i in range(150):
					battle.step_projectiles(1.0 / 60)
				check(pilot.hp < hp and battle.bullets.is_empty(), "Mortar shell explodes at its target")
			"wasp":
				foe.regular_update(pilot.position - foe.position, 0.18)
				check(battle.bullets.size() == 2 and battle.bullets[1]["damage"] == 11
					and battle.bullets[1]["visual_clip"] == "hostile_tracer",
					"Wasp fires a staggered two-shot burst")
			"aegis_guard":
				check(battle.bullets.size() == 1 and battle.bullets[0]["kind"] == "warning"
					and battle.bullets[0]["visual_clip"] == "hostile_wave",
					"Aegis fires a shockwave while its shield is down")
		check(foe.state == "recover", str(kind) + " completes its attack")
		battle.live.erase(foe)
		foe.queue_free()
		battle.bullets.clear()
		pilot.hp = pilot.max_hp
	await physics_frame
