extends SceneTree
## Input-driven demo run. Use -- upper or -- lower; optional SCRAP_CAPTURE_DIR.

const ENTRY := preload("res://tests/scenes/sector_02_test.tscn")
const FRAME := Vector2(640, 360)
const FLOOR := 296.0

var route := "upper"
var capture_dir := OS.get_environment("SCRAP_CAPTURE_DIR")
var game
var battle: ScrapBattle
var pilot: ScrapPilot
var actions := {}
var failures: Array[String] = []
var tells := {}
var openings := {}
var evaded := {}
var boost_crossed := false
var countered := false
var saw_blade_hit := false
var seen_repairs := []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	route = "lower" if OS.get_cmdline_user_args().has("lower") else "upper"
	game = ENTRY.instantiate()
	game.profile_path = "user://via-route-%s-%d.cfg" % [route, OS.get_process_id()]
	root.add_child(game)
	await capture("00-deploy")
	game.ui.focus_targets["viaduct_dragon" if route == "lower" else "viaduct"].pressed.emit()
	battle = game.battle
	pilot = battle.player
	check(battle.mission.code == "VIA-02", "selector started the Viaduct")
	check((pilot.visual_chassis != null) == (route == "lower"), "correct pilot selected")
	await ticks(10)
	await capture("01-entry")
	await approach()
	if failures.is_empty():
		if route == "upper":
			await upper_route()
		else:
			await lower_route()
	if failures.is_empty():
		print("%s route merged after %.1fs, armor %.0f" % [route, battle.elapsed, pilot.hp])
		await common_route()
	if failures.is_empty():
		check(game.screen == "report" and game.report["success"], "reached successful debrief")
	if failures.is_empty():
		check(game.report["newly"] == ["cannon"], "Q cannon unlocks on extraction; E blade remains temporary")
		check(game.report["operation"] == "VIA-02", "the report names the demo mission")
		check(game.report["duration"] >= 300.0 and game.report["duration"] <= 480.0, "the exercised route fits in 5–8 minutes")
		var saved := ScrapProfile.new()
		saved.path = game.profile_path
		saved.load_profile()
		check(saved.unlocked == ["pulse", "cannon"] and saved.clears == 0 and saved.best == 0.0,
			"Q unlock persists with the Foundry record preserved")
		await capture("10-debrief")
	if failures.is_empty():
		print("SECTOR 02 %s PASS | time %.2fs | kills %d | blueprints %s | Warden tells %s | recoveries %s | evaded %s" %
			[route.to_upper(), game.report["duration"], game.report["kills"], game.report["newly"], tells.keys(), openings.keys(), evaded.keys()])
	else:
		printerr("SECTOR 02 ", route, " FAIL: ", failures)
	for action in actions:
		set_action(action, false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	game.audio.stop_audio()
	await create_timer(.16).timeout
	quit(0 if failures.is_empty() else 1)

func approach() -> void:
	await walk(209)
	await leap(264, 270)
	await walk(300)
	await leap(382, 232)
	await walk(430)
	await leap(548, 192)
	await walk(647)
	check(on_level(192), "stood on the shared launch deck")
	var center := battle.camera.get_screen_center_position()
	var landing := Vector2(840, 192) - center + FRAME / 2
	check(landing.x > 80 and landing.x < 635 and landing.y > 48 and landing.y < 304,
		"destination lip lies in the playable part of the 640×360 frame")
	await capture("02-boost-lip")
	var before := pilot.air_left
	await leap(867, 192, 691)
	check(boost_crossed and before == 1 and battle.fall_count == 0, "one air boost clears the collapsed span")
	await capture("03-landing")

func upper_route() -> void:
	await walk(1028)
	await leap(1172, 192)
	check(on_level(192) and pilot.position.x > 1136, "entered upper route")
	await fight(target("sentry", 1340))
	await capture("04-upper-gun-deck")
	await walk(1493)
	await leap(1610, 178)
	await walk(1820)
	await fight(target("sentry", 1910))
	await walk(1981)
	await leap(2130, 159)
	await walk(2460)
	await leap(2600, 174)
	await fight(target("sentry", 2768))
	await walk(2951)
	await leap(3107, 199)
	await fight(target("sentry", 3296))
	await walk(3360)
	await take("cannon", false)
	check(pilot.weapon.id == "pulse", "Q did not replace the upper route's rifle")
	await capture("05-upper-cargo")
	await walk(3560)
	await walk(3778)
	await settle(FLOOR)
	check(on_level(FLOOR), "upper route descends and rejoins the same ground exit")
	await repair_at(3739)

func lower_route() -> void:
	await walk(1100)
	await settle(FLOOR)
	check(on_level(FLOOR), "stepping off the shared high deck enters the lower route")
	await repair_at(1163)
	await walk(1270)
	await leap(1325, 261)
	await walk(1400)
	await settle(FLOOR)
	check(not battle.clear_shot(Vector2(1280, 262), Vector2(1374, 284)),
		"lower container blocks the ground firing line")
	await capture("04-lower-cover")
	await fight(target("bulwark", 1530))
	await approach_drop("cannon")
	await take("cannon", false)
	await walk(1635)
	await fight(target("rivet", 1744))
	await approach_drop("blade")
	await take("blade", true)
	check(pilot.weapon.id == "blade" and not battle.recovered.has("blade"), "E fits blade without adding a blueprint")
	await capture("05-lower-fitted")
	await walk(1795)
	await leap(1880, 267)
	await walk(1980)
	await settle(FLOOR)
	await fight(target("rivet", 2110))
	check(saw_blade_hit, "recovered blade damaged the next foe")
	await walk(2152)
	await leap(2205, 261)
	await walk(2264)
	await settle(FLOOR)
	await fight(target("bulwark", 2342))
	await walk(2399)
	await leap(2456, 246)
	await leap(2540, 212)
	await leap(2632, 174)
	check(on_level(174), "crossover stairs connect the service road to the gun deck")
	await capture("05b-crossover")
	await walk(2505)
	await walk(2380)
	await settle(FLOOR)
	await walk(2555)
	await fight(target("rivet", 2674))
	await walk(2847)
	await leap(2911, 248)
	await walk(2985)
	await settle(FLOOR)
	await fight(target("sentry", 3030))
	await walk(3125)
	await leap(3174, 263)
	await walk(3250)
	await settle(FLOOR)
	await fight(target("bulwark", 3482))
	await repair_at(3739)

func common_route() -> void:
	await walk(3910)
	await relay(2, [4010, 4538])
	if not failures.is_empty():
		return
	await repair_at(4827)
	if pilot.weapon.id == "blade":
		await walk(4860)
		await take("pulse", true)
	await capture("06-service-exit")
	await walk(4988)
	await leap(5058, 264)
	await walk(5083)
	await leap(5174, 219)
	await walk(5292)
	await capture("06b-transfer-deck")
	await leap(5416, 250)
	await fight(target("kite", 5368))
	await walk(5520)
	await settle(FLOOR)
	await relay(3, [5320, 5624])
	await repair_at(5740)
	await repair_at(5827)
	if failures.is_empty():
		print("Warden approach, armor %.0f at %.1fs" % [pilot.hp, battle.elapsed])
	await walk(5955)
	await fight(target("warden", 6428))
	if not failures.is_empty():
		return
	check(tells.size() == 3 and openings.size() == 3 and evaded.has(0) and evaded.has(2) and countered,
		"saw each Warden tell and recovery, avoided shockwave and charge, and damaged exposed armor")
	check(battle.extraction_ready or battle.boss_defeated, "Warden victory enables extraction")
	if not failures.is_empty():
		return
	await ticks(70)
	await walk(battle.extraction_x() - 12)
	await capture("09-extraction")
	set_action("interact", true)
	await ticks(5)
	set_action("interact", false)

func relay(room: int, repairs: Array) -> void:
	if not failures.is_empty():
		return
	var seen := []
	var notice_key := "tunnel" if room == 2 else "transfer"
	var deadline := battle.elapsed + 172.0
	while failures.is_empty() and battle.sector == room and battle.elapsed < deadline and not pilot.destroyed:
		if battle.active and not seen.has(battle.squad):
			seen.append(battle.squad)
			print("%s wave %d, armor %.0f at %.1fs" % [notice_key, battle.squad, pilot.hp, battle.elapsed])
			if battle.squad == 1:
				await capture("06a-" + notice_key + "-relay")
		if battle.live.is_empty():
			var choice := -1.0
			for available in repairs:
				if not seen_repairs.has(available) and (choice < 0 or absf(pilot.position.x - available) < absf(pilot.position.x - choice)):
					choice = available
			if pilot.hp < 74 and choice >= 0:
				seen_repairs.append(choice)
				await repair_at(choice)
			else:
				await ticks(15)
			continue
		await fight(nearest_ground(), room == 2)
	check(battle.sector == room + 1, "%s relay required all incursions before opening" % notice_key)
	if failures.is_empty():
		print("%s relay opened at %.1fs, armor %.0f" % [notice_key, battle.elapsed, pilot.hp])

func walk(x: float) -> void:
	if not failures.is_empty():
		return
	var limit := int(180 + absf(x - pilot.position.x) * 0.65)
	for i in range(limit):
		var gap := x - pilot.position.x
		if absf(gap) <= 7:
			drive(0)
			await ticks(5)
			return
		drive(signf(gap), false, false, false, danger())
		await tick()
		if pilot.destroyed:
			break
	check(false, "failed to walk to %d from %s (HP %.1f)" % [x, pilot.position, pilot.hp])

func leap(x: float, y: float, boost_at := INF) -> void:
	if not failures.is_empty():
		return
	var launch_position := pilot.position
	var apex := pilot.position.y
	var used := false
	for i in range(106):
		var gap := x - pilot.position.x
		var do_boost := not used and pilot.position.x >= boost_at and not pilot.is_on_floor()
		drive(signf(gap) if absf(gap) > 4 else 0.0, false, true, do_boost)
		await tick()
		apex = minf(apex, pilot.position.y)
		if do_boost:
			used = true
			boost_crossed = pilot.air_left == 0
			await capture("02b-air-boost")
		if i > 5 and on_level(y) and absf(gap) < 24:
			drive(0)
			await ticks(7)
			return
		if pilot.destroyed or (boost_at != INF and battle.fall_count > 0):
			break
	drive(0)
	check(false, "jump from %s to (%d, %d), apex %.1f, landed at %s / boost %s / falls %d" %
		[launch_position, x, y, apex, pilot.position, used, battle.fall_count])

func settle(y: float) -> void:
	if not failures.is_empty():
		return
	drive(0)
	for i in range(45):
		await tick()
		if on_level(y):
			return
	check(false, "settle at y=%d, got %s" % [y, pilot.position])

func repair_at(x: float) -> void:
	await walk(x)
	if failures.is_empty() and battle.near_repair():
		set_action("interact", true)
		await ticks(3)
		set_action("interact", false)

func approach_drop(id: String) -> void:
	if not failures.is_empty():
		return
	for item in battle.drops:
		if item["id"] == id and absf(item["position"].x - pilot.position.x) < 260:
			await walk(item["position"].x)
			return
	check(false, "nearby %s drop is missing" % id)

func take(id: String, equip: bool) -> void:
	if not failures.is_empty():
		return
	var drop := battle.closest_drop()
	if drop == -1 or battle.drops[drop]["id"] != id:
		check(false, "expected accessible %s drop at %s; items: %s" % [id, pilot.position, battle.drops])
		return
	var action := "fit" if equip else "recover"
	set_action(action, true)
	await ticks(5)
	set_action(action, false)
	check(pilot.weapon.id == id if equip else battle.recovered.has(id), "picked up %s through %s" % [id, action])

func target(kind: String, near_x: float) -> ScrapHostile:
	var best: ScrapHostile
	var distance := INF
	if not failures.is_empty():
		return null
	for foe in battle.live:
		if foe.kind == kind and absf(foe.home.x - near_x) < distance:
			best = foe
			distance = absf(foe.home.x - near_x)
	return best

func nearest_ground() -> ScrapHostile:
	var best: ScrapHostile
	var distance := INF
	for foe in battle.live:
		var gap := absf(foe.position.x - pilot.position.x)
		if gap < distance:
			best = foe
			distance = gap
	return best

func fight(foe: ScrapHostile, tunnel := false) -> void:
	if not failures.is_empty():
		return
	if foe == null:
		check(false, "expected fighter is missing near %s" % pilot.position)
		return
	var enemy_home := foe.home
	var enemy_kind := foe.kind
	var leap_frames := 0
	var last_hp := foe.hp
	var armor := pilot.hp
	var attack_armor := pilot.hp
	var attempted_evade := false
	var prior_state := ""
	for i in range(8600 if enemy_kind == "warden" else 1800):
		if not is_instance_valid(foe) or foe.dead:
			drive(0)
			await ticks(8)
			return
		var dx := foe.position.x - pilot.position.x
		var side := signf(dx)
		var blade := pilot.weapon.id == "blade"
		var distance := absf(dx)
		var preferred := 45.0 if blade else (230.0 if enemy_kind == "warden" else 205.0)
		var aim := side if distance > preferred or side != pilot.face else 0.0
		var fire := distance <= preferred + 14 and side == pilot.face
		var jump := false
		var dash := false
		var guard := danger()
		if enemy_kind == "warden":
			if foe.state == "tell" and prior_state != "tell":
				attack_armor = pilot.hp
				attempted_evade = false
			if foe.state == "recover" and prior_state == "action" and attempted_evade and is_equal_approx(pilot.hp, attack_armor):
				evaded[foe.pattern] = true
			prior_state = foe.state
			if pilot.hp < armor:
				print("Warden hit, pattern %d (%s), armor %.0f, boss %.0f at %.1fs" %
					[foe.pattern, foe.state, pilot.hp, foe.hp, battle.elapsed])
			armor = pilot.hp
			if foe.state == "tell" and not tells.has(foe.pattern):
				tells[foe.pattern] = true
				if tells.size() == 1:
					await capture("07-warden-warning")
			if foe.state == "recover" and not openings.has(foe.pattern):
				openings[foe.pattern] = true
				if openings.size() == 1:
					await capture("08-warden-counter")
			fire = foe.state == "recover" and side == pilot.face and distance < 340
			if not fire and distance < 154 and foe.state == "track":
				aim = -side
			if foe.state == "tell" and foe.pattern in [0, 2] and foe.timer < (.23 if foe.pattern == 2 else .28):
				jump = true
				aim = -side if foe.pattern == 0 and distance < 125 else aim
			if foe.state == "action" and foe.pattern == 2:
				jump = true
				dash = distance < 112 and not pilot.is_on_floor()
			if foe.state == "action" and foe.pattern == 1 and side == pilot.face:
				guard = true
			attempted_evade = attempted_evade or jump or dash
			if foe.hp < last_hp and foe.state == "recover":
				countered = true
		else:
			if foe.kind == "kite":
				var shot_y := pilot.position.y - 42.0
				var box := foe.hurtbox()
				if pilot.is_on_floor() and shot_y > box.end.y - 2 and not guard and leap_frames <= 0:
					leap_frames = 19 if shot_y > box.end.y + 17 else 7
				fire = fire and shot_y >= box.position.y and shot_y <= box.end.y
			var blocked := not battle.clear_shot(pilot.hurtbox().get_center(), foe.hurtbox().get_center())
			if blocked:
				fire = false
				aim = side
				if pilot.is_on_floor() and absf(pilot.velocity.x) < 8 and i % 22 == 0:
					leap_frames = 25
			if absf(foe.position.y - pilot.position.y) > 36 and blade:
				aim = side
			if distance < 55 and foe.kind == "rivet" and foe.state == "tell" and foe.timer < .14:
				guard = true
			if blade and foe.hp < last_hp:
				saw_blade_hit = true
		if leap_frames > 0:
			jump = true
			leap_frames -= 1
		drive(aim, fire and not guard, jump, dash, guard and not jump)
		last_hp = foe.hp
		await tick()
		if pilot.destroyed:
			break
	check(false, "%s %s survived at %s, pilot %s / HP %.1f / tunnel %s" %
		[enemy_kind, enemy_home, foe.position if is_instance_valid(foe) else "gone", pilot.position, pilot.hp, tunnel])

func on_level(y: float) -> bool:
	return pilot.is_on_floor() and absf(pilot.position.y - y) < 2

func danger() -> bool:
	var center_y := pilot.hurtbox().get_center().y
	for shot in battle.bullets:
		var p: Vector2 = shot["p"]
		var v: Vector2 = shot["v"]
		var dx := pilot.position.x - p.x
		if shot["kind"] not in ["enemy", "warning"] or dx * v.x <= 0.0 or absf(dx) > 63 or signf(-dx) != pilot.face:
			continue
		if absf(p.y + dx * v.y / v.x - center_y) < 28:
			return true
	return false

func drive(aim: float, fire := false, jump := false, dash := false, guard := false) -> void:
	set_action("walk_right", aim > 0)
	set_action("walk_left", aim < 0)
	set_action("attack", fire)
	set_action("jump", jump)
	set_action("dash", dash)
	set_action("guard", guard)

func set_action(key: String, down: bool) -> void:
	if down == actions.get(key, false):
		return
	actions[key] = down
	if down:
		Input.action_press(key)
	else:
		Input.action_release(key)

func tick() -> void:
	await process_frame

func ticks(count: int) -> void:
	for i in range(count):
		await tick()

func capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.get_size() == Vector2i(FRAME) and frame.save_png(capture_dir.path_join(name + ".png")) == OK,
		"native capture " + name)

func check(condition: bool, description: String) -> void:
	if not condition and not failures.has(description):
		failures.append(description)
