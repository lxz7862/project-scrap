extends SceneTree
## Plays the complete mission through the normal Input actions. The driver reads
## positions and telegraphs to make the combat and traversal checks repeatable.

var actions: Dictionary = {}
var patterns: Dictionary = {}
var recovery_windows: Dictionary = {}
var fitted: Dictionary = {}
var seen_fx: Dictionary = {}
var stages: Dictionary = {}
var skipped := 0
var airborne_dashes := 0
var was_dashing := false
var last_pilot_position := Vector2.ZERO

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.profile_path = "user://scrap-sortie-integration-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.show_hangar()
	game.show_operation()
	game.launch()
	var battle: ScrapBattle = game.battle
	var old_sector := -1
	var old_hostiles := 0
	for frame in range(18000):
		await process_frame
		if not is_instance_valid(battle) or game.battle == null:
			break
		last_pilot_position = battle.player.position
		if battle.active:
			stages[battle.sector] = true
		if battle.sector != old_sector:
			skipped += old_hostiles
			old_sector = battle.sector
			print("Sector %d / HP %d / %.2fs" % [old_sector + 1, battle.player.hp, battle.elapsed])
		old_hostiles = battle.live.size()
		if battle.player.dash_left > 0 and not was_dashing and not battle.player.is_on_floor():
			airborne_dashes += 1
		was_dashing = battle.player.dash_left > 0
		for puff in battle.effects:
			if not puff["clip"].is_empty():
				seen_fx[puff["kind"]] = true
		drive(battle, frame)
	for action in actions:
		Input.action_release(action)
	if game.screen == "report":
		print("Debrief: ", game.report)
	print("Location: %s / Patterns: %s / Open windows: %s / Fitted: %s" % [last_pilot_position, patterns, recovery_windows, fitted])
	print("Visited: %s / Skipped: %d / Air dashes: %d" % [stages.keys(), skipped, airborne_dashes])
	var passed: bool = game.screen == "report" and game.report["success"]
	if passed:
		passed = stages.size() == 5 and skipped > 0 and airborne_dashes >= 2
		passed = passed and patterns.size() == 3 and recovery_windows.size() == 3
		passed = passed and fitted.has("blade") and fitted.has("cannon")
		for kind in ["pulse_flash", "cannon_flash", "slash", "impact", "blast", "wreck", "collect"]:
			passed = passed and seen_fx.has(kind)
		game.show_hangar()
		var saved := ScrapProfile.new()
		saved.path = game.profile_path
		saved.load_profile()
		passed = passed and saved.unlocked.has("blade") and saved.unlocked.has("cannon")
		if passed:
			game.equip("cannon")
			game.launch()
			passed = game.battle.player.weapon.id == "cannon"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	print("SORTIE PASS: five districts, optional combat, air traversal, three Warden patterns, extraction and durable loadout" if passed else "SORTIE FAIL")
	quit(0 if passed else 1)

func apply(action: String, enabled: bool) -> void:
	if enabled == bool(actions.get(action, false)):
		return
	actions[action] = enabled
	if enabled:
		Input.action_press(action)
	else:
		Input.action_release(action)

func drive(battle: ScrapBattle, frame: int) -> void:
	var pilot := battle.player
	var x := pilot.position.x
	var aim := 1.0
	var fire := false
	var guard := false
	var jump := (523 < x and x < 660) or (1170 < x and x < 1302) or (4577 < x and x < 4730) or (6168 < x and x < 6288)
	var dash := false
	var use := battle.near_repair()
	var fit := false
	var stow := false
	var drop := battle.closest_drop()
	if pilot.weapon.id != "pulse":
		fitted[pilot.weapon.id] = true
	if battle.extraction_ready and x >= battle.extraction_x() - 40:
		aim = 0
		use = true
	elif battle.active and not battle.live.is_empty() and (battle.locked_gate() or battle.sector == 0):
		var foe := battle.live[0]
		for candidate in battle.live:
			if absf(candidate.position.x - x) < absf(foe.position.x - x):
				foe = candidate
		var dx := foe.position.x - x
		var desired_range := 48.0 if pilot.weapon.id == "blade" else 155.0
		var direction := signf(dx)
		if absf(dx) < 23 and pilot.weapon.id != "blade":
			aim = -direction
		else:
			aim = direction if absf(dx) > desired_range or direction != pilot.face else 0.0
		fire = direction == pilot.face and absf(dx) <= desired_range + 12
		if foe.kind == "warden":
			if foe.state == "tell":
				patterns[foe.pattern] = true
			if foe.state == "recover":
				recovery_windows[foe.pattern] = true
			fire = fire and recovery_windows.size() == 3
			if foe.state == "tell" and foe.pattern in [0, 2] and foe.timer < (.22 if foe.pattern == 2 else .27):
				jump = true
			if foe.state == "action" and foe.pattern == 2:
				jump = true
				dash = absf(dx) < 120 and not pilot.is_on_floor()
			if foe.state in ["action", "recover"] and foe.pattern == 1:
				guard = foe.state == "action" or foe.timer > .99
			if foe.state == "tell" and foe.pattern == 0 and pilot.weapon.id != "blade" and absf(dx) < 136:
				aim = -direction
		elif foe.state == "tell" and foe.kind == "rivet" and absf(dx) < 57 and foe.timer < .14:
			guard = true
	elif (5061 < x and x < 5261) or (5685 < x and x < 5901):
		jump = true
		dash = not pilot.is_on_floor() and pilot.velocity.y >= -74 and (
			5111 < x and x < 5200 or 5737 < x and x < 5840
		)
	for bullet in battle.bullets:
		if bullet["kind"] not in ["enemy", "warning"] or dash or jump:
			continue
		var p: Vector2 = bullet["p"]
		var v: Vector2 = bullet["v"]
		var intercept := p.y + (x - p.x) * v.y / (v.x if absf(v.x) > 1 else 1.0)
		if (x - p.x) * v.x > 0 and absf(x - p.x) < 62 and absf(intercept - pilot.hurtbox().get_center().y) < 31:
			if signf(p.x - x) == pilot.face:
				guard = true
			elif battle.sector != 2:
				jump = true
	if drop >= 0:
		var id: String = battle.drops[drop]["id"]
		if id in ["blade", "cannon"]:
			fit = not fitted.has(id) and id != pilot.weapon.id
			stow = not fit and not battle.recovered.has(id)
	if battle.sector == 0 and battle.active and battle.live.is_empty():
		for item in battle.drops:
			var id: String = item["id"]
			if id in ["blade", "cannon"] and (not fitted.has(id) or not battle.recovered.has(id)):
				var gap: Vector2 = item["position"] - pilot.position
				aim = signf(gap.x) if absf(gap.x) > 54 else 0.0
				break
	apply("walk_left", aim < 0)
	apply("walk_right", aim > 0)
	apply("attack", fire and not guard)
	apply("guard", guard)
	apply("jump", jump)
	apply("dash", dash)
	apply("fit", fit and frame % 4 == 0)
	apply("recover", stow and frame % 4 == 0)
	apply("interact", use and frame % 4 == 0)
