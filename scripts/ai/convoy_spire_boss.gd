extends RefCounted

const COLUMN_WIDTH: float = 32.0
const SWEEP_DAMAGE: int = 28
const TRACK_LIFE := .62

static func step(foe: ScrapHostile, delta: float, distance: Vector2) -> void:
	var arena: ScrapBattle = foe.arena
	var deck: float = arena.room_floor(foe.room_index)
	var aerial: bool = foe.kind == "seraph"
	if aerial:
		var hover_y: float = deck - 82.0 + 12.0 * sin(foe.patrol_clock * 2.1)
		foe.velocity.y = clampf((hover_y - foe.position.y) * 5.0, -190, 165)
	else:
		step_live_track(foe, delta)
	match foe.state:
		"track":
			foe.rig.pose = "hover" if aerial else "idle"
			if absf(distance.x) > 6:
				foe.face = signf(distance.x)
			if absf(distance.x) > 200:
				foe.velocity.x = foe.face * (110.0 if aerial else 60.0)
			if foe.cooldown <= 0:
				begin_tell(foe, deck)
		"tell":
			foe.rig.pose = "warn"
			if aerial and foe.pattern == 0:
				foe.velocity = Vector2.ZERO
			if foe.timer <= 0:
				foe.state = "action"
				foe.action_clock = 0.0
				foe.shot = 0
				foe.charge_hit = false
		"action":
			foe.action_clock += delta
			if aerial:
				seraph_attack(foe, deck, delta)
			else:
				dreadnought_attack(foe, deck)
		"recover":
			foe.velocity = Vector2.ZERO
			foe.rig.pose = "land"
			foe.rig.phase = 1.0
			if foe.timer <= 0:
				foe.finish_flight_pattern()

static func begin_tell(foe: ScrapHostile, deck: float) -> void:
	var arena: ScrapBattle = foe.arena
	foe.pattern = (foe.pattern + 1) % 4
	foe.state = "tell"
	foe.pattern_time = [.90, 1.04, .88, .62][foe.pattern] if foe.kind == "dreadnought" else [.78, 1.05, .91, .69][foe.pattern]
	foe.timer = foe.pattern_time
	foe.lock_target()
	foe.pattern_marks.clear()
	var left: float = foe.patrol.x + 16
	var right: float = foe.patrol.y - 16
	if foe.kind == "seraph" and foe.pattern == 0:
		arena.effect(foe.position, "warp_flash", foe.face)
		arena.sound("warp")
		foe.position = Vector2(clampf(foe.target_x - foe.face * 76, left, right),
			clampf(arena.player.position.y - 8.0, deck - 180, deck - 8))
		foe.face = 1 if foe.target_x >= foe.position.x else -1
		foe.velocity = Vector2.ZERO
		arena.effect(foe.position, "warp_flash", foe.face)
	elif foe.pattern == 1:
		for i: int in range(4):
			var x: float
			if foe.kind == "seraph":
				# Four disjoint lanes, one tracking the pilot's locked-in column.
				var lane_width: float = (right - left) / 4.0
				var fraction: float = clampf(fposmod(foe.target_x - left, lane_width), 18, lane_width - 18)
				x = left + lane_width * i + fraction
			else:
				var spread_center: float = clampf(foe.target_x, left + 108, right - 108)
				x = spread_center + (i - 1.5) * 72.0
			foe.pattern_marks.append(x)
	elif foe.kind == "dreadnought" and foe.pattern == 2:
		foe.target_x = clampf(foe.target_x + foe.face * 90.0, left, right)
	arena.sound("tell", 1.16 if foe.kind == "seraph" else .68)

static func dreadnought_attack(foe: ScrapHostile, deck: float) -> void:
	var arena: ScrapBattle = foe.arena
	match foe.pattern:
		0:
			if foe.shot < 3 and foe.action_clock >= foe.shot * .22:
				foe.rig.pose = "rail_sweep"
				foe.rig.phase = foe.shot * .5
				var muzzle: Vector2 = foe.muzzle()
				var end_x: float = foe.patrol.y if foe.face > 0 else foe.patrol.x
				var ray: Rect2 = Rect2(minf(muzzle.x, end_x), muzzle.y - 6, absf(muzzle.x - end_x), 12)
				arena.effect(muzzle, "rail_flash", foe.face, Vector2(maxf(.1, ray.size.x / 80.0), 1.55))
				if ray.intersects(arena.player.hurtbox()):
					arena.player.damage(SWEEP_DAMAGE, muzzle.x)
				arena.shake(2.6)
				arena.sound("rail", .77)
				foe.shot += 1
			if foe.shot == 3 and foe.action_clock >= .62:
				foe.finish_flight_pattern()
		1:
			foe.rig.pose = "shoot"
			if foe.shot < foe.pattern_marks.size() and foe.action_clock >= foe.shot * .16:
				var muzzle: Vector2 = foe.muzzle()
				var flight: float = 1.04 + .12 * foe.shot
				var mark: Vector2 = Vector2(foe.pattern_marks[foe.shot], deck - 1)
				var launch: Vector2 = (mark - muzzle) / flight - Vector2.DOWN * ScrapHostile.SHELL_GRAVITY * flight * .5
				arena.fire_arc(muzzle, launch)
				arena.sound("cannon", .72)
				foe.shot += 1
			if foe.shot >= 4:
				foe.finish_flight_pattern()
		2:
			foe.rig.pose = "dash"
			foe.velocity.x = foe.face * 450.0
			if foe.action_clock >= .11 * foe.shot:
				var foot: Vector2 = Vector2(foe.position.x - 26 * foe.face, deck)
				foe.live_track.append({"at": foot, "life": TRACK_LIFE})
				if foe.shot == 0:
					arena.sound("arc", .83)
				foe.shot += 1
			if not foe.charge_hit:
				foe.charge_hit = arena.enemy_strike(foe.position, 66, 56, foe.face, 32, true)
			if (foe.target_x - foe.position.x) * foe.face <= 2 or foe.action_clock > 1.24:
				arena.effect(Vector2(foe.position.x, deck), "boss_slam", foe.face, Vector2(.42, .9))
				arena.shake(4)
				foe.finish_flight_pattern()
		3:
			foe.state = "recover"
			foe.timer = 1.70
			arena.effect(foe.center(), "boss_open", foe.face)
			arena.notice("boss_open")

static func step_live_track(foe: ScrapHostile, delta: float) -> void:
	var arena: ScrapBattle = foe.arena
	for i: int in range(foe.live_track.size() - 1, -1, -1):
		var track: Dictionary = foe.live_track[i]
		track["life"] -= delta
		if track["life"] <= 0:
			foe.live_track.remove_at(i)
			continue
		var at: Vector2 = track["at"]
		if track_bounds(at).intersects(arena.player.hurtbox()):
			arena.player.damage(17, at.x)

static func track_bounds(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(20, 27), Vector2(40, 27))

static func cleave_bounds(foe: ScrapHostile) -> Rect2:
	var left: float = foe.position.x if foe.face > 0 else foe.position.x - 134
	return Rect2(left, foe.center().y - 33, 134, 66)

static func seraph_attack(foe: ScrapHostile, deck: float, delta: float) -> void:
	var arena: ScrapBattle = foe.arena
	match foe.pattern:
		0:
			foe.rig.pose = "slash"
			foe.velocity = Vector2.ZERO
			if foe.shot < 2 and foe.action_clock >= foe.shot * .19:
				var slash_at: Vector2 = foe.center() + Vector2(14 * foe.face, -8 + foe.shot * 20)
				arena.effect(Vector2(foe.position.x, slash_at.y), "alloy_cleave", foe.face, Vector2(1.06, 1.15))
				if cleave_bounds(foe).intersects(arena.player.hurtbox()):
					arena.player.damage(29, foe.position.x)
				arena.fire_hostile(slash_at, Vector2(foe.face, .12 if foe.shot == 0 else -.12).normalized(),
					305, 20, 1.4, "warning", "hostile_wave")
				arena.sound("blade", 1.08)
				foe.shot += 1
			if foe.shot == 2 and foe.action_clock >= .41:
				foe.finish_flight_pattern()
		1:
			foe.rig.pose = "shoot"
			var room: Rect2 = arena.mission.sectors[foe.room_index]["rect"]
			var height: float = deck - room.position.y
			for x: float in foe.pattern_marks:
				var area: Rect2 = Rect2(x - COLUMN_WIDTH * .5, deck - height, COLUMN_WIDTH, height)
				arena.effect(Vector2(x, deck), "orbital_strike", 1, Vector2(COLUMN_WIDTH / 64.0, height / 96.0))
				arena.effect(Vector2(x, deck - 4), "laser_sweep_hit", 1, Vector2(.65, .65))
				if area.intersects(arena.player.hurtbox()):
					arena.player.damage(30, x)
			arena.sound("laser", .86)
			arena.shake(4.5)
			foe.finish_flight_pattern()
		2:
			foe.rig.pose = "shoot"
			if foe.shot == 0:
				for i: int in range(8):
					arena.fire_hostile(foe.center(), Vector2.from_angle(TAU * i / 8), 207, 17, 2.15,
						"enemy", "hostile_tracer", false)
				for i: int in range(foe.active_escorts(), 2):
					var x: float = clampf(foe.position.x + (i * 2 - 1) * 74, foe.patrol.x, foe.patrol.y)
					arena.spawn_squad([["wasp", Vector2(x, deck - 93), ""]], foe.patrol)
			if foe.shot < 2 and foe.action_clock >= .22 * foe.shot:
				var aim: Vector2 = foe.center().direction_to(arena.player.hurtbox().get_center())
				aim = aim.rotated(.4 if foe.shot == 0 else -.4)
				arena.fire_homing(foe.center(), aim, 240, 21, 1.9, "warning", 0.0, "hostile_missile")
				var side := -1.0 if aim.x < 0 else 1.0
				arena.effect(foe.center(), "missile_launch", side, Vector2(.65, .65), atan2(aim.y, absf(aim.x)) * side)
				arena.sound("pulse", 1.18)
				foe.shot += 1
			if foe.shot == 2:
				foe.finish_flight_pattern()
		3:
			foe.vent_on_deck(delta, deck, 1.75)
