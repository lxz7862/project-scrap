extends "res://tests/sector_02.gd"
## Run through the real hangar deployment UI with -- upper, -- lower, or -- lower stow.

var stow_blade := false
var blade_action := ""
var saw_elevated_tell := false
var boss_patterns: Dictionary = {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	route = "lower" if args.has("lower") else "upper"
	stow_blade = args.has("stow")
	var case_name := route + ("-stow" if stow_blade else "")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		root.size = Vector2i(FRAME)
	game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://via-hangar-%s-%d.cfg" % [case_name, OS.get_process_id()]
	root.add_child(game)
	game.profile.record_sector_clear("SEC-01", 120.0)
	game.show_hangar()
	game.set_hangar_tab("sortie")
	game.ui.focus_targets["select_sector_SEC-02"].pressed.emit()
	await capture("00-hangar")
	game.ui.focus_targets["deploy_SEC-02"].pressed.emit()
	battle = game.battle
	pilot = battle.player
	check(battle.mission.code == "SEC-02" and battle.extraction_mode, "normal sector extraction entry")
	check(battle.mission.resource_path.ends_with("/sec02_viaduct.tres"), "hangar deploys the authored viaduct")
	battle.shake_enabled = false
	await ticks(10)
	await approach()
	if route == "upper":
		await take_upper()
	else:
		await take_lower()
	var merge_time := battle.elapsed
	await open_breaker_gate()
	await extract_from_boss()
	if failures.is_empty():
		check(game.screen == "report" and game.report["success"] and game.report["saved"],
			"F extraction leads to a saved success report")
		check(game.report["operation"] == "SEC-02 (D1)", "report records the sector and depth")
		var saved := ScrapProfile.new()
		saved.path = game.profile_path
		saved.load_profile()
		check(saved.sector_clears["SEC-02"] == 1 and saved.unlocked_sectors.has("SEC-03"),
			"return unlocks SEC-03 and records SEC-02")
		var returned_id := "cannon" if route == "upper" else "blade"
		check(saved.stash.any(func(item: Dictionary) -> bool: return item["base_id"] == returned_id),
			"%s is at home on return" % returned_id)
		await capture("10-report")
		if failures.is_empty():
			print("SECTOR 02 HANGAR %s PASS | merge %.2fs | total %.2fs | kills %d | Valkyrie tells %s | returned %s" %
				[case_name.to_upper(), merge_time, game.report["duration"], game.report["kills"], boss_patterns.keys(), returned_id])
	if not failures.is_empty():
		printerr("SECTOR 02 HANGAR ", case_name, " FAIL: ", failures)
	for action in actions:
		set_action(action, false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	game.audio.stop_audio()
	game.queue_free()
	await process_frame
	if DisplayServer.get_name() != "headless":
		var drain_until := Time.get_ticks_msec() + 300
		while Time.get_ticks_msec() < drain_until:
			await process_frame
	quit(0 if failures.is_empty() else 1)

func take_upper() -> void:
	await walk(1028)
	await leap(1172, 192)
	check(on_level(192) and battle.sector == 1, "upper gun deck is reachable")
	await walk(1195)
	var sentry := target("sentry", 1382)
	for tick_id in range(65):
		if sentry == null or sentry.state == "tell":
			break
		await tick()
	saw_elevated_tell = is_instance_valid(sentry) and sentry.state == "tell" and sentry.position.y < 200
	check(saw_elevated_tell, "the first sentry telegraphs from the high deck")
	await capture("04-upper-sightline")
	await engage(sentry)
	await walk(1484)
	await leap(1695, 168, 1521)
	check(on_level(168) and battle.fall_count == 0, "boost lands on the higher deck under fire")
	await capture("05-upper-landing")
	await engage(target("sentry", 1884))
	await walk(2052)
	await leap(2252, 192)
	await engage(target("sentry", 2370))
	await walk(2493)
	await field_pickup("cannon", false)
	check(pilot.slot_weapon_id("main_1") == "pulse", "stowing the upper salvage keeps pulse ready")
	await capture("06-upper-cargo")
	await walk(2720)
	await settle(FLOOR)

func take_lower() -> void:
	await walk(1100)
	await settle(FLOOR)
	check(on_level(FLOOR) and battle.sector == 1, "the deck lip leads to the ground service road")
	await walk(1246)
	check(not battle.clear_shot(Vector2(1248, 268), Vector2(1410, 268)), "container interrupts the lower firing line")
	await capture("04-lower-cover")
	await leap(1307, 261)
	await walk(1370)
	await settle(FLOOR)
	await engage(target("bulwark", 1538))
	await walk(1562)
	await leap(1627, 259)
	await walk(1710)
	await settle(FLOOR)
	await field_pickup("blade", not stow_blade)
	await capture("05-lower-salvage")
	if stow_blade:
		await walk(1820)
		await leap(1970, FLOOR)
	else:
		await engage(target("rivet", 1970), true)
		check(saw_blade_hit, "the field-fitted blade damages an enemy on the service road")
	await walk(2028)
	await leap(2105, 249)
	await leap(2194, 218)
	check(on_level(218), "crossover reaches the upper route landing")
	await capture("06-lower-crossover")
	await walk(2034)
	await settle(FLOOR)
	await walk(2311)
	await leap(2370, 263)
	await walk(2450)
	await settle(FLOOR)
	await walk(2670)

func field_pickup(id: String, equip: bool) -> void:
	if not failures.is_empty():
		return
	var drop := battle.closest_drop()
	check(drop >= 0 and battle.drops[drop]["id"] == id, "an accessible %s pickup is placed on this route" % id)
	if not failures.is_empty():
		return
	var action := "fit" if equip else "recover"
	set_action(action, true)
	await ticks(4)
	set_action(action, false)
	await ticks(4)
	if equip:
		if pilot.slot_weapon_id("main_1") == id:
			blade_action = "attack"
		elif pilot.slot_weapon_id("main_2") == id:
			blade_action = "attack_2"
		check(not blade_action.is_empty(), "E installs the blade into a working weapon slot")
	else:
		check(battle.cargo_items.any(func(item: Dictionary) -> bool: return item["base_id"] == id),
			"Q stows the salvage in the extraction cargo")

func open_breaker_gate() -> void:
	await repair_at(2710)
	await walk(2835)
	if not failures.is_empty():
		return
	var back := Vector2(3474, 264)
	var beyond := Vector2(3502, 264)
	await ticks(12)
	check(battle.sector == 2 and battle.locked_gate() and battle.terrain_devices.remaining_cores(2) == 1
		and not battle.clear_shot(back, beyond), "the ordered merge seals a real barrier while the breaker is powered")
	if blade_action.is_empty():
		await walk(2944)
		await leap(3074, FLOOR)
		await walk(3159)
	else:
		await engage(target("rivet", 3032), true)
		await walk(3202)
	if not failures.is_empty():
		return
	var attack := "attack" if blade_action.is_empty() else blade_action
	check(battle.locked_gate() and battle.terrain_devices.remaining_cores(2) == 1, "reaching the breaker does not unlock the gate")
	await capture("07-breaker-locked")
	set_action(attack, true)
	for tick_id in range(240):
		if not battle.locked_gate() or pilot.destroyed:
			break
		await tick()
	set_action(attack, false)
	check(not battle.locked_gate() and battle.terrain_devices.remaining_cores(2) == 0 and battle.clear_shot(back, beyond),
		"weapon damage to the breaker lifts the physical gate")
	if failures.is_empty():
		await walk(3428)
		await capture("08-breaker-open")

func extract_from_boss() -> void:
	await repair_at(3688)
	await walk(4110)
	if not failures.is_empty():
		return
	var valkyrie := battle.active_boss()
	check(is_instance_valid(valkyrie) and valkyrie.kind == "valkyrie", "the existing Valkyrie commands this sortie")
	await engage(valkyrie)
	check(battle.boss_defeated and boss_patterns.size() >= 2, "the sortie beats Valkyrie after real attack patterns")
	await ticks(24)
	if pilot.position.x < 4218:
		if pilot.position.x < 4158:
			await walk(4136)
			await leap(4185, 264)
		await walk(4240)
	if pilot.position.x < 4915:
		if pilot.position.x < 4855:
			await walk(4828)
			if pilot.position.y >= 260:
				await leap(4887, 260)
		await walk(4935)
	await walk(battle.extraction_x() - 12)
	if not failures.is_empty():
		return
	check(battle.extraction_ready, "boss victory enables the original extraction terminal")
	await capture("09-extraction")
	set_action("interact", true)
	await ticks(7)
	set_action("interact", false)

func engage(foe: ScrapHostile, use_blade := false) -> void:
	if not failures.is_empty():
		return
	if not is_instance_valid(foe):
		check(false, "expected live enemy at %s" % pilot.position)
		return
	var kind := foe.kind
	var last_hp := foe.hp
	var leap_ticks := 0
	for i in range(4800 if kind == "valkyrie" else 1200):
		if not is_instance_valid(foe) or foe.dead:
			if use_blade and is_instance_valid(foe) and foe.hp < last_hp:
				saw_blade_hit = true
			drive(0)
			set_action("attack_2", false)
			await ticks(8)
			return
		var dx := foe.position.x - pilot.position.x
		var side := signf(dx)
		var reach := 46.0 if use_blade else 175.0
		var can_fire := absf(dx) < reach + 20 and side == pilot.face
		var movement := side if absf(dx) > reach or side != pilot.face else 0.0
		var blocking := danger()
		if kind == "valkyrie":
			if foe.state == "tell" and not boss_patterns.has(foe.pattern):
				boss_patterns[foe.pattern] = true
				if boss_patterns.size() == 1:
					await capture("09-valkyrie-warning")
			if foe.state == "tell" and foe.pattern == 0 and foe.timer < .32 and absf(pilot.position.x - foe.target_x) < 82:
				movement = -side
				leap_ticks = 14
			if foe.state == "action" and foe.pattern == 2:
				movement = -side if absf(dx) < 135 else movement
			if not blocking and absf(dx) < 200 and foe.position.y < pilot.position.y - 65 and pilot.is_on_floor() and i % 28 == 0:
				leap_ticks = 15
		if not battle.clear_shot(pilot.hurtbox().get_center(), foe.hurtbox().get_center()):
			can_fire = false
			movement = side
		if movement != 0 and pilot.is_on_floor() and absf(pilot.velocity.x) < 6 and i % 20 == 0:
			leap_ticks = 21
		var airborne_evasion := leap_ticks > 0
		if airborne_evasion:
			blocking = false
			leap_ticks -= 1
		if use_blade and foe.hp < last_hp:
			saw_blade_hit = true
		drive(movement, can_fire and not blocking and (not use_blade or blade_action == "attack"),
			airborne_evasion, false, blocking)
		set_action("attack_2", can_fire and not blocking and use_blade and blade_action == "attack_2")
		last_hp = foe.hp
		await tick()
		if pilot.destroyed:
			break
	check(false, "%s survived; pilot %s / HP %.1f, enemy %s / HP %.1f" %
		[kind, pilot.position, pilot.hp, foe.position if is_instance_valid(foe) else Vector2.ZERO, last_hp])
