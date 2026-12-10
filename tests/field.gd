extends SceneTree

var failures := 0
var battle: ScrapBattle
var pilot: ScrapPilot

func _initialize() -> void:
	call_deferred("run")

func check(result: bool, note: String) -> void:
	if not result:
		failures += 1
		printerr("FAIL: ", note)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://scrap-field-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.launch()
	battle = game.battle
	pilot = battle.player
	check(battle.mission.sectors.size() == 5, "mission has five distinct district records")
	check(pilot.rig.chassis.shin != null and pilot.rig.chassis.pelvis != null, "ROOK has separate knee and pelvis plates")

	# Test the physical route in isolation. The sortie test exercises combat and progression.
	place(Vector2(1638, 295), battle.mission.sectors.size())
	await ticks(8)
	var lower_camera := battle.camera.position.y
	Input.action_press("walk_right")
	await ticks(35)
	Input.action_release("walk_right")
	check(pilot.position.x > 1730 and pilot.position.y > 290, "the underpass is passable below the first platform")

	place(Vector2(1650, 295), battle.mission.sectors.size())
	await ticks(4)
	await jump_to(1733)
	check(absf(pilot.position.y - 252) < 2, "jump reaches first one-way gantry")
	await walk_to(1761)
	await jump_to(1858)
	check(absf(pilot.position.y - 208) < 2, "jump reaches next tier")
	await walk_to(1908)
	await jump_to(2002)
	await ticks(22)
	check(absf(pilot.position.y - 164) < 2, "upper viaduct is reachable by the stepped route")
	check(lower_camera - battle.camera.position.y > 78, "vertical camera follows upper route")
	check(battle.camera.position == battle.camera.position.round(), "camera lands on integer pixels")
	check(battle.mission.deck_y - battle.camera.position.y < 180, "viaduct camera keeps the lower service route in view")
	check(battle.field.drop_surface(Vector2(2050, 112)).y == 164, "airborne loot settles on its platform")
	await walk_to(2158)
	await jump_to(2267)
	check(absf(pilot.position.y - 142) < 2, "the viaduct's middle span can be cleared from above")
	await walk_to(2426)
	await jump_to(2536)
	check(absf(pilot.position.y - 153) < 2, "the upper route continues to the far firing position")
	await physics_frame
	check(battle.clear_shot(Vector2(1730, 244), Vector2(1730, 272)), "shot passes through grated one-way terrain")
	check(not battle.clear_shot(Vector2(3300, 204), Vector2(3300, 244)), "thick tunnel roof intercepts projectiles")

	place(Vector2(3310, 295), 2)
	await ticks(6)
	check(battle.locked_gate() and battle.live.size() == 3, "factory corridor locks while its guards are alive")
	pilot.position.x = battle.right_bound + 20
	await ticks(5)
	check(pilot.position.x <= battle.right_bound and battle.sector == 2, "factory gate prevents an exit before the fight is cleared")

	place(Vector2(5070, 295), battle.mission.sectors.size())
	await ticks(6)
	var checkpoint := battle.safe_position
	var hp := pilot.hp
	pilot.position = Vector2(5132, ScrapField.FALL_LIMIT + 8)
	await ticks(6)
	check(battle.fall_count == 1 and pilot.position.distance_to(checkpoint) < 10, "shaft fall recovers at the last safe landing")
	check(pilot.hp < hp and not pilot.destroyed, "shaft fall chips armor and permits a retry")

	place(Vector2(4690, 295), 3)
	await ticks(8)
	var scout: ScrapHostile
	for foe in battle.live:
		if foe.kind == "kite":
			scout = foe
	check(is_instance_valid(scout), "collapsed works activates the airborne scout")
	if is_instance_valid(scout):
		var initial := scout.position
		await ticks(26)
		check(scout.position.y < 277 and absf(scout.position.y - initial.y) > 8, "Kite changes flight height around the pilot")
		var fired := false
		for step in range(160):
			await process_frame
			for bullet in battle.bullets:
				if bullet["kind"] == "enemy":
					fired = true
					break
			if fired:
				break
		check(fired, "Kite telegraphs and fires an airborne projectile")

	if failures == 0:
		print("FIELD PASS: both routes, vertical camera, solids, gate, shaft recovery, air scout")
	quit(failures)

func ticks(count: int) -> void:
	for frame in count:
		await process_frame

func place(point: Vector2, sector: int) -> void:
	for foe in battle.live:
		foe.queue_free()
	battle.live.clear()
	battle.bullets.clear()
	battle.active = false
	battle.left_bound = 12
	battle.right_bound = battle.mission.length - 12
	battle.sector = sector
	pilot.position = point
	pilot.velocity = Vector2.ZERO
	pilot.hurt_left = 0.0
	pilot.immunity = 0.0

func walk_to(stop_x: float) -> void:
	Input.action_press("walk_right")
	for frame in 75:
		await process_frame
		if pilot.position.x >= stop_x:
			break
	Input.action_release("walk_right")
	await ticks(8)

func jump_to(stop_x: float) -> void:
	Input.action_press("jump")
	Input.action_press("walk_right")
	for frame in 66:
		await process_frame
		if pilot.position.x >= stop_x:
			Input.action_release("walk_right")
	await ticks(3)
	Input.action_release("jump")
	await ticks(2)
