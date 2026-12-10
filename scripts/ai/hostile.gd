class_name ScrapHostile
extends CharacterBody2D

const LATE_BOSSES = preload("res://scripts/ai/convoy_spire_boss.gd")
const NATIVE_ART = preload("res://scripts/equipment/native_art.gd")

# Authored attack geometry in combat units. Texture grips and muzzle pixels
# belong to the native artwork and can be adjusted independently.
const MOUNTED_BARREL := {
	"dreadnought": Vector2(34, 8) - Vector2(7, 9),
	"seraph": Vector2(40, 8) - Vector2(6, 8),
}
const HEALTH := {
	"rivet": 65, "sentry": 76, "bulwark": 139, "kite": 54, "rogue_wreck": 220,
	"stalker": 64, "mortar": 108, "wasp": 40, "aegis_guard": 126,
	"warden": 600, "arch_warden": 740, "valkyrie": 760, "helios": 920, "dreadnought": 1040, "seraph": 1200,
}
const BODY_SCALE := {
	"rivet": .87, "sentry": .92, "bulwark": 1.18, "kite": .90, "rogue_wreck": 1.0,
	"stalker": .90, "mortar": 1.10, "wasp": .74, "aegis_guard": 1.14,
	"warden": 2.35, "arch_warden": 2.35, "valkyrie": 1.85, "helios": 2.15, "dreadnought": 2.15, "seraph": 1.82,
}
const BOSS_LABELS := {"warden": "boss", "arch_warden": "arch_boss", "valkyrie": "valkyrie_boss", "helios": "helios_boss",
	"dreadnought": "dreadnought_boss", "seraph": "seraph_boss"}
const ENGAGEMENT := {
	# horizontal reach, vertical reach, tell duration, ground/air speed
	"stalker": Vector4(145, 85, .40, 138), "mortar": Vector4(310, 190, .72, 54),
	"wasp": Vector4(215, 170, .44, 115), "aegis_guard": Vector4(115, 80, .58, 64),
}
const MORTAR_SLOPES := [-0.45, -0.18, 0.08]
const SHELL_GRAVITY := 460.0
const SHIELD_WAVE_OFFSET := Vector2(20, -24)

var arena
var rig: ScrapRig
var kind := "rivet"
var drop := ""
var hp := 65.0
var max_hp := 65.0
var room_index: int = 0
var is_elite: bool = false
var hp_scale := 1.0
var custom_chassis: ScrapChassis
var custom_weapon: ScrapWeapon
var rogue_dorsal := ""
var face := -1.0
var state := "track"
var timer := 0.0
var cooldown := 0.0
var dorsal_cd := 2.4
var stagger := 0.0
var dead := false
var pattern := -1
var pattern_time := 1.0
var target_x := 0.0
var aim_y := 0.0
var action_clock := 0.0
var death_clock := 0.0
var charge_hit := false
var shot := 0
var size := 1.0
var body_height := 52.0
var pattern_marks: PackedFloat32Array = PackedFloat32Array()
var live_track: Array[Dictionary] = []
var home := Vector2.ZERO
var patrol := Vector2(0, INF)
var patrol_clock := 0.0

func _ready() -> void:
	size = float(BODY_SCALE.get(kind, 1.0)) * (1.28 if is_elite else 1.0)
	max_hp = roundf(float(HEALTH.get(kind, 75)) * hp_scale * (2.1 if is_elite else 1.0))
	hp = max_hp
	collision_layer = 0
	collision_mask = ScrapField.TERRAIN
	if kind in ["valkyrie", "helios", "seraph"]:
		# Their flight paths cross one-way side perches. The main deck bounds their descent.
		collision_mask = 0
	body_height = (42.0 if kind in ["kite", "wasp"] else (58.0 if kind == "rogue_wreck" else 54.0)) * size
	var box := RectangleShape2D.new()
	box.size = Vector2(28 * size, body_height - 4)
	var shape := CollisionShape2D.new()
	shape.shape = box
	shape.position = Vector2(0, -box.size.y / 2)
	add_child(shape)
	rig = ScrapRig.new()
	if kind == "rogue_wreck" and custom_chassis != null:
		rig.chassis = custom_chassis
		rig.weapon = custom_weapon if custom_weapon != null else ScrapCatalog.weapon("pulse")
	else:
		var frame := "warden" if kind == "arch_warden" else kind
		if not BODY_SCALE.has(kind) or kind == "rogue_wreck":
			frame = "rivet"
		rig.chassis = NATIVE_ART.chassis(frame)
		var weapon_id := "pulse" if kind in ["sentry", "kite", "wasp"] else ("blade" if kind in ["rivet", "stalker"] else "cannon")
		rig.weapon = ScrapCatalog.weapon(weapon_id).duplicate() as ScrapWeapon
		rig.weapon.sprite = NATIVE_ART.texture(frame, &"weapon")
		rig.weapon.grip = NATIVE_ART.point(NATIVE_ART.layout(frame)["grip"])
		rig.weapon.muzzle = NATIVE_ART.point(NATIVE_ART.layout(frame)["muzzle"])
	if MOUNTED_BARREL.has(kind):
		rig.weapon_mount_scale = size
	elif not rig.dual_rig and rig.weapon.mode != ScrapWeapon.Mode.BLADE:
		rig.fixed_muzzle = SHIELD_WAVE_OFFSET if kind == "aegis_guard" else fixed_muzzle_offset(1)
	if kind == "arch_warden":
		rig.modulate = Color(0.80, 0.93, 1.12)
	if is_elite:
		rig.elite_crest = NATIVE_ART.texture("elite", &"crest")
	if kind in ["kite", "wasp", "valkyrie", "helios", "seraph"]:
		rig.pose = "hover"
	rig.scale = Vector2.ONE
	rig.facing = face
	add_child(rig)
	cooldown = 1.55 if is_boss() else 0.48

func is_boss() -> bool:
	return BOSS_LABELS.has(kind)

func boss_label() -> String:
	return BOSS_LABELS.get(kind, "boss")

func center() -> Vector2:
	return hurtbox().get_center()

func hurtbox() -> Rect2:
	var width := (34.0 if is_boss() or kind == "bulwark" else 30.0) * size
	return Rect2(position + Vector2(-width / 2, -body_height), Vector2(width, body_height - 3))

func muzzle() -> Vector2:
	if kind in ["dreadnought", "seraph"]:
		return mounted_tip(rig.pose_frame(), rig.pose)
	if kind == "rogue_wreck" and rig.dual_rig:
		var side: String = "l" if rig.chassis.weapon_l != null else "r"
		return position + rig.side_tip(side, face) * size
	return position + fixed_muzzle_offset(face)

func fixed_muzzle_offset(direction: float) -> Vector2:
	var barrel := 36.0 if kind == "sentry" else (30.0 if is_boss() else 25.0)
	return Vector2(barrel * direction, -32) * size

func aim_weapon(direction: Vector2) -> Vector2:
	rig.aim_angle = atan2(direction.y, direction.x * face)
	return direction

func telegraph_direction() -> Vector2:
	match kind:
		"mortar":
			return mortar_velocity()
		"aegis_guard":
			return Vector2.RIGHT * face
		"helios":
			if pattern == 2:
				return muzzle().direction_to(arena.player.hurtbox().get_center())
		"valkyrie":
			if pattern == 2:
				return Vector2(face * .42, 1)
		"arch_warden":
			if pattern == 3:
				return mortar_direction(1)
	return shot_direction(0)

func mounted_tip(frame: Dictionary, action: String) -> Vector2:
	var arm := rig.mounted_arm(face, frame["dist"], frame["height"], frame["tilt"], frame["arms"], frame["spread"])
	var mount: Transform2D = rig.weapon_transform(arm, frame["arms"], Vector2(0, 15), action)
	return position + (mount * Vector2(MOUNTED_BARREL[kind])) * size

func shot_direction(round_id := 1) -> Vector2:
	var origin := muzzle()
	var slope := (aim_y - origin.y) / maxf(absf(target_x - origin.x), 82)
	if is_boss():
		slope += [-.24, -.07, .15, .34][round_id]
	return Vector2(face, clampf(slope, -.92, 1.25)).normalized()

func mortar_direction(round_id: int) -> Vector2:
	return Vector2(face, MORTAR_SLOPES[round_id]).normalized()

func mortar_flight_time() -> float:
	return clampf(absf(target_x - muzzle().x) / 170.0, 1.10, 1.78)

func mortar_velocity() -> Vector2:
	var flight := mortar_flight_time()
	return (Vector2(target_x, aim_y) - muzzle()) / flight - Vector2.DOWN * SHELL_GRAVITY * flight * 0.5

func lock_target() -> void:
	target_x = arena.player.position.x
	aim_y = arena.player.hurtbox().get_center().y

func _physics_process(delta: float) -> void:
	if dead:
		death_clock += delta
		rig.phase = clampf(death_clock / .32, 0, 1)
		if death_clock >= 0.34:
			queue_free()
		return
	if arena.frozen or arena.finished or arena.player.destroyed:
		return
	if arena.mission.is_room_graph and room_index != arena.sector:
		return
	var distance: Vector2 = arena.player.position - position
	timer -= delta
	cooldown = maxf(0, cooldown - delta)
	dorsal_cd = maxf(0, dorsal_cd - delta)
	stagger = maxf(0, stagger - delta)
	velocity.x = 0
	if kind == "kite":
		patrol_clock += delta
		var target_y := clampf(arena.player.position.y - 36, home.y - 47, minf(arena.room_floor(room_index) - 25, home.y + 49))
		target_y += sin(patrol_clock * 4.4) * 7
		velocity.y = clampf((target_y - position.y) * 4, -100, 94)
	elif kind == "wasp":
		patrol_clock += delta
		var target_y: float = minf(arena.player.position.y, arena.room_floor(room_index)) - 65 + sin(patrol_clock * 6.5) * 17
		velocity.y = clampf((target_y - position.y) * 9, -170, 170)
	elif kind in ["valkyrie", "helios", "seraph"]:
		patrol_clock += delta
		velocity.y = 0.0
	else:
		var torso: Vector2 = position - Vector2(0, 18)
		if not is_on_floor() and arena.mission.contains_field(arena.mission.wind_zones, torso):
			velocity.y = move_toward(velocity.y, -260.0, delta * 780.0)
		else:
			velocity.y = minf(416.0, velocity.y + delta * 980.0 * arena.mission.gravity_scale_at(torso))
	if is_boss():
		boss_update(delta, distance)
	elif kind == "rogue_wreck":
		rogue_update(delta, distance)
	else:
		regular_update(distance, delta)
	move_and_slide()
	position.x = clampf(position.x, maxf(patrol.x, arena.left_bound + 18), minf(patrol.y, arena.right_bound - 18))
	if position.y > arena.fall_limit(room_index):
		position = home
		velocity = Vector2.ZERO
	rig.facing = face
	rig.motion = velocity.x
	if absf(velocity.x) > 15 and state == "track" and kind not in ["kite", "wasp", "valkyrie", "helios", "seraph", "aegis_guard"]:
		rig.pose = "walk"
	if rig.fixed_muzzle != Vector2.ZERO:
		if state == "tell":
			aim_weapon(telegraph_direction())
	elif state in ["tell", "action", "recover"] and (not is_boss() or pattern in [1, 3]):
		var direction := shot_direction(shot % 4)
		rig.aim_angle = atan2(direction.y, absf(direction.x))
	if stagger > 0:
		rig.pose = "hurt"
		rig.phase = clampf(stagger * 4, 0, 1)

func rogue_update(_delta: float, distance: Vector2) -> void:
	if stagger > 0:
		return
	var melee_mode := rig.weapon != null and rig.weapon.mode == ScrapWeapon.Mode.BLADE
	if state == "tell":
		rig.pose = "warn"
		if timer <= 0:
			state = "recover"
			timer = 0.42
			cooldown = 0.78 if melee_mode else 1.05
			if melee_mode:
				rig.pose = "slash"
				rig.phase = 0.72
				arena.enemy_strike(position, 64.0, 40.0, face, 24, false)
				arena.effect(position + Vector2(0, -30), "alloy_cleave", face, Vector2(.52, .8))
				arena.sound("blade", 0.85)
			else:
				rig.pose = "shoot"
				rig.phase = 0.72
				var dmg := 26 if (rig.weapon != null and rig.weapon.mode == ScrapWeapon.Mode.CANNON) else 16
				var art := "hostile_shell" if dmg > 20 else "hostile_tracer"
				if rig.weapon != null:
					match rig.weapon.id:
						"cryo_lance": art = "hostile_frost"
						"plasma_lance": art = "plasma_round"
						"rail_repeater": art = "hostile_tracer"
						"scatter": art = "scatter_round"
				arena.fire_hostile(muzzle(), shot_direction(), 255.0, dmg, 1.6, "enemy", art)
				var cue := "cannon" if dmg > 20 else "pulse"
				if rig.weapon != null:
					cue = ScrapSound.weapon_effect(rig.weapon.id, cue)
				arena.sound(cue, 0.82)
		return
	if state == "recover":
		if timer <= 0:
			state = "track"
		return
	rig.pose = "idle"
	if absf(distance.x) > 6:
		face = signf(distance.x)
	if not rogue_dorsal.is_empty() and dorsal_cd <= 0.0 and absf(distance.x) < 280.0:
		dorsal_cd = 3.8
		lock_target()
		var origin: Vector2 = position + Vector2(10 * face, -50)
		if rig.dual_rig:
			var side: String = "l" if rig.chassis.dorsal_l != null else "r"
			origin = position + rig.dorsal_origin(side, face) * size
		var art := "hostile_shell"
		match ScrapLoadoutDB.part_def(rogue_dorsal).get("kind"):
			"missile": art = "plasma_round" if rogue_dorsal == "orbital_funnel" else "hostile_missile"
			"rail", "drake_siege": art = "hostile_tracer"
		arena.fire_hostile(origin, (shot_direction() + Vector2(0, -0.18)).normalized(), 240.0, 18, 1.7, "warning", art)
		arena.sound(ScrapSound.weapon_effect(rogue_dorsal, "tell"), 1.1)
	var pref_x := 58.0 if melee_mode else 195.0
	if absf(distance.x) < pref_x and absf(distance.y) < 120.0 and cooldown <= 0:
		if melee_mode or arena.clear_shot(muzzle(), arena.player.hurtbox().get_center()):
			state = "tell"
			lock_target()
			pattern_time = 0.44 if melee_mode else 0.56
			timer = pattern_time
			arena.sound("tell", 0.92)
			return
	if absf(distance.x) > pref_x * 0.8:
		velocity.x = face * (132.0 if melee_mode else 96.0)
	elif not melee_mode and absf(distance.x) < 88.0:
		velocity.x = -face * 84.0

func regular_update(distance: Vector2, delta := 1.0 / 60.0) -> void:
	if stagger > 0:
		return
	if ENGAGEMENT.has(kind):
		update_specialist(distance, delta)
		return
	if state == "tell":
		rig.pose = "warn"
		if timer <= 0:
			regular_attack()
		return
	if state == "recover":
		if timer <= 0:
			state = "track"
		return
	rig.pose = "hover" if kind == "kite" else "idle"
	if absf(distance.x) > 6:
		face = signf(distance.x)
	var ranged := kind in ["sentry", "kite"]
	var range_x := 53.0 if kind == "rivet" else (236.0 if ranged else 133.0)
	var range_y := 37.0 if kind == "rivet" else (166.0 if ranged else 88.0)
	if absf(distance.x) < range_x and absf(distance.y) < range_y and cooldown == 0:
		if kind == "rivet" or arena.clear_shot(muzzle(), arena.player.hurtbox().get_center()):
			state = "tell"
			lock_target()
			pattern_time = 0.43 if kind == "rivet" else (0.62 if ranged else .73)
			timer = pattern_time
			arena.sound("tell", .86)
			return
	if absf(distance.x) > range_x * .72:
		velocity.x = face * (104.0 if kind == "rivet" else (78.0 if ranged else 56.0))
	elif ranged and absf(distance.x) < 89:
		velocity.x = -face * 75.0

func regular_attack() -> void:
	state = "recover"
	timer = 0.39 if kind == "rivet" else 0.63
	cooldown = 0.84 if kind == "rivet" else 1.35
	rig.pose = "slash" if kind == "rivet" else "shoot"
	rig.phase = 0.72
	if kind == "rivet":
		arena.enemy_strike(position, 55.0, 37.0, face, 19, false)
		arena.effect(position + Vector2(0, -25), "alloy_cleave", face, Vector2(.45, .74))
		arena.sound("blade", 0.79)
	else:
		var ranged := kind in ["sentry", "kite"]
		var damage := 14 if kind == "kite" else (17 if ranged else 26)
		arena.fire_hostile(muzzle(), aim_weapon(shot_direction()), 228.0 if ranged else 193.0, damage, 1.65, "enemy",
			"hostile_tracer" if ranged else "hostile_shell")
		arena.sound("pulse" if ranged else "cannon", .67)

func update_specialist(distance: Vector2, delta: float) -> void:
	var tactics: Vector4 = ENGAGEMENT[kind]
	match state:
		"track":
			rig.pose = "guard" if kind == "aegis_guard" else ("hover" if kind == "wasp" else "idle")
			if absf(distance.x) > 4:
				face = signf(distance.x)
			var retreat: bool = (kind == "mortar" and absf(distance.x) < 95) or (kind == "wasp" and absf(distance.x) < 76)
			var in_range := absf(distance.x) <= tactics.x and absf(distance.y) <= tactics.y
			if in_range and cooldown <= 0 and (kind != "mortar" or not retreat):
				if kind != "wasp" or arena.clear_shot(muzzle(), arena.player.hurtbox().get_center()):
					state = "tell"
					pattern_time = tactics.z
					timer = pattern_time
					lock_target()
					arena.sound("tell", .91)
					return
			if retreat:
				velocity.x = -face * tactics.w
			elif absf(distance.x) > tactics.x * .60:
				velocity.x = face * tactics.w
		"tell":
			rig.pose = "land" if kind == "stalker" else "warn"
			rig.phase = clampf(1.0 - timer / pattern_time, 0, 1)
			if timer <= 0:
				state = "action"
				action_clock = 0.0
				shot = 0
				charge_hit = false
				if kind == "stalker":
					velocity = Vector2(face * 330, -175)
				specialist_attack(0.0)
		"action":
			specialist_attack(delta)
		"recover":
			if timer <= 0:
				state = "track"

func specialist_attack(delta: float) -> void:
	action_clock += delta
	rig.pose = "shoot"
	rig.phase = .72
	match kind:
		"stalker":
			velocity.x = face * 330
			rig.pose = "dash"
			if not charge_hit:
				var contact: bool = arena.in_strike_range(position, 42, 46, face, false)
				if contact or action_clock >= .28:
					charge_hit = true
					if contact:
						arena.player.damage(20, position.x)
					arena.effect(position + Vector2(0, -24), "alloy_cleave", face, Vector2(.35, .8))
					arena.sound("blade", 1.08)
			if charge_hit:
				rig.pose = "slash"
			if action_clock >= .28:
				finish_specialist_attack(.40, .90)
		"mortar":
			arena.fire_arc(muzzle(), aim_weapon(mortar_velocity()))
			arena.sound("cannon", .72)
			finish_specialist_attack(.58, 1.65)
		"wasp":
			if shot == 0 or action_clock >= .13:
				arena.fire_hostile(muzzle(), aim_weapon(shot_direction()), 265, 11, 1.20, "enemy", "hostile_tracer")
				arena.sound("pulse", 1.35)
				shot += 1
			if shot >= 2:
				finish_specialist_attack(.28, 1.05)
		"aegis_guard":
			arena.enemy_strike(position, 68, 52, face, 23, false)
			arena.fire_hostile(position + SHIELD_WAVE_OFFSET * Vector2(face, 1), aim_weapon(Vector2.RIGHT * face), 220, 15, .47, "warning", "hostile_wave")
			arena.sound("cannon", .83)
			finish_specialist_attack(.58, 1.25)

func finish_specialist_attack(recovery: float, delay: float) -> void:
	state = "recover"
	timer = recovery
	cooldown = delay

func boss_update(delta: float, distance: Vector2) -> void:
	if kind in ["dreadnought", "seraph"]:
		LATE_BOSSES.step(self, delta, distance)
		return
	if kind in ["valkyrie", "helios"]:
		flying_boss_update(delta, distance)
		return
	match state:
		"track":
			rig.pose = "idle"
			if absf(distance.x) > 7:
				face = signf(distance.x)
			if absf(distance.x) > 186:
				velocity.x = face * 78.0
			if cooldown <= 0:
				pattern = (pattern + 1) % (4 if kind == "arch_warden" else 3)
				state = "tell"
				pattern_time = [0.94, 0.77, 1.02, 0.82][pattern]
				timer = pattern_time
				lock_target()
				if pattern == 2:
					target_x = clampf(position.x + face * minf(absf(distance.x) + 60, 245), arena.left_bound + 36, arena.right_bound - 36)
				arena.sound("tell", 0.65)
		"tell":
			rig.pose = "warn"
			if timer <= 0:
				state = "action"
				action_clock = 0.0
				shot = 0
				charge_hit = false
				arena.sound("cannon", 0.79)
		"action":
			action_clock += delta
			match pattern:
				0:
					rig.pose = "land"
					rig.phase = 1 - action_clock
					if shot == 0:
						shot = 1
						arena.enemy_strike(position, 131.0, 28.0, face, 31, true)
						arena.effect(position, "boss_slam", face)
						arena.fire_hostile(position + Vector2(20, -9), Vector2.RIGHT, 265, 23, 1.25, "warning", "hostile_wave")
						arena.fire_hostile(position + Vector2(-20, -9), Vector2.LEFT, 265, 23, 1.25, "warning", "hostile_wave")
						arena.shake(6.0)
					if action_clock > 0.23:
						recover_boss()
				1:
					rig.pose = "shoot"
					if shot < 4 and action_clock >= shot * 0.18:
						arena.fire_hostile(muzzle(), aim_weapon(shot_direction(shot)), 288.0, 24, 1.6, "enemy", "hostile_tracer")
						arena.sound("pulse", 0.82)
						shot += 1
					if action_clock > 0.69:
						recover_boss()
				2:
					rig.pose = "dash"
					velocity.x = face * 468
					arena.effect(position + Vector2(-face * 25, -19), "dust", face)
					if not charge_hit:
						charge_hit = arena.enemy_strike(position, 62.0, 36.0, face, 31, true)
					if (target_x - position.x) * face < 3 or action_clock > 0.59:
						arena.shake(4.0)
						recover_boss()
				3:
					rig.pose = "shoot"
					rig.phase = 0.72
					aim_weapon(mortar_direction(1))
					for i in range(MORTAR_SLOPES.size()):
						arena.fire_hostile(muzzle(), mortar_direction(i), 275.0, 24, 1.6, "warning", "hostile_shell")
					recover_boss()
		"recover":
			rig.pose = "guard"
			if timer <= 0:
				state = "track"
				cooldown = 0.62 if hp < max_hp * .5 else 0.94

func recover_boss() -> void:
	state = "recover"
	timer = 1.42 if hp < max_hp * .5 else 1.72
	arena.effect(center(), "boss_open", face)

func flying_boss_update(delta: float, distance: Vector2) -> void:
	var deck: float = arena.room_floor(room_index)
	var valkyrie := kind == "valkyrie"
	var hover_y := deck - 89.0 + 16.0 * sin(patrol_clock * 2.1) if valkyrie else deck - 48.0 + 10.0 * sin(patrol_clock * 1.7)
	velocity.y = clampf((hover_y - position.y) * 6.0, -205, 172)
	match state:
		"track":
			rig.pose = "hover"
			if absf(distance.x) > 4.0:
				face = signf(distance.x)
			if absf(distance.x) > (160 if valkyrie else 240):
				velocity.x = face * (135.0 if valkyrie else 68.0)
			if cooldown <= 0:
				pattern = (pattern + 1) % 4
				state = "tell"
				pattern_time = [.82, .74, .66, .78][pattern] if valkyrie else [1.00, .76, .84, .88][pattern]
				timer = pattern_time
				lock_target()
				if valkyrie and pattern == 0:
					target_x = clampf(target_x, maxf(arena.left_bound + 18, patrol.x), minf(arena.right_bound - 18, patrol.y))
				arena.sound("tell", 1.10 if valkyrie else .68)
		"tell":
			rig.pose = "warn"
			if valkyrie and pattern == 2:
				velocity.y = (deck - 46.0 - position.y) * 7.0
			if timer <= 0:
				state = "action"
				action_clock = 0.0
				shot = 0
				charge_hit = false
		"action":
			action_clock += delta
			if valkyrie:
				valkyrie_attack(delta, deck)
			else:
				helios_attack(delta, deck)
		"recover":
			velocity = Vector2.ZERO
			rig.pose = "land"
			rig.phase = 1.0
			if timer <= 0:
				finish_flight_pattern()

func valkyrie_attack(delta: float, deck: float) -> void:
	match pattern:
		0:
			rig.pose = "dash"
			var destination := Vector2(target_x, deck)
			var offset := destination - position
			velocity = offset.normalized() * 660.0
			if not charge_hit:
				charge_hit = arena.enemy_strike(position, 49, 40, face, 28, true)
			if offset.length() <= maxf(2.0, 660.0 * delta):
				position = destination
				if not charge_hit:
					arena.enemy_strike(position, 52, 43, face, 28, true)
				outward_pulse(250, 18)
				arena.effect(position, "boss_slam", face, Vector2(.4, .9))
				arena.shake(4.0)
				finish_flight_pattern()
		1:
			rig.pose = "shoot"
			if shot < 4 and action_clock >= shot * .15:
				arena.fire_hostile(muzzle(), aim_weapon(shot_direction(shot)), 295, 20, 1.75, "enemy", "hostile_missile")
				arena.sound("missile", 1.16)
				shot += 1
			if shot == 4 and action_clock >= .63:
				aim_weapon(Vector2(face, .68))
				for slope in [.42, .94]:
					arena.fire_hostile(muzzle(), Vector2(face, slope).normalized(), 245, 19, 1.6, "warning", "hostile_missile")
				arena.sound("missile", .94)
				finish_flight_pattern()
		2:
			rig.pose = "dash_fire"
			aim_weapon(Vector2(face * .42, 1))
			velocity = Vector2(face * 420, (deck - 46 - position.y) * 7)
			if shot < 3 and action_clock >= shot * .24:
				arena.fire_hostile(muzzle(), Vector2(face * .42, 1).normalized(), 245, 18, 1.3, "enemy", "hostile_tracer")
				shot += 1
			if action_clock >= .72:
				finish_flight_pattern()
		3:
			if shot == 0:
				aim_weapon((shot_direction(1) + shot_direction(2)).normalized())
				for i in [1, 2]:
					arena.fire_hostile(muzzle(), shot_direction(i), 260, 17, 1.40, "enemy", "hostile_tracer")
				shot = 2
			vent_on_deck(delta, deck, 1.65)
			rig.pose = "land_fire"

func helios_attack(delta: float, deck: float) -> void:
	match pattern:
		0:
			rig.pose = "land"
			if shot == 0:
				shot = 1
				if arena.player.position.y > deck - 26 and arena.player.position.x >= arena.left_bound and arena.player.position.x <= arena.right_bound:
					arena.player.damage(28, position.x)
				for column_x: int in range(ceili(arena.left_bound), ceili(arena.right_bound), 79):
					var width := minf(79, arena.right_bound - column_x)
					arena.effect(Vector2(column_x + width * .5, deck), "cryo_floor_burst", face, Vector2(width / 64, 26.0 / 96))
				if arena.player.position.y > deck - 26:
					arena.effect(arena.player.hurtbox().get_center(), "cryo_impact", face)
				arena.shake(6.0)
				arena.sound("cryo", .68)
			if action_clock >= .32:
				finish_flight_pattern()
		1:
			rig.pose = "shoot"
			if shot < 3 and action_clock >= shot * .25:
				for i in range(5):
					var angle := TAU * i / 5.0 + shot * .27
					arena.fire_hostile(center(), Vector2.from_angle(angle), 205, 19, 2.2,
						"warning" if shot == 1 else "enemy", "hostile_tracer", false)
				arena.sound("pulse", .86 + shot * .11)
				shot += 1
			if shot == 3:
				finish_flight_pattern()
		2:
			rig.pose = "shoot"
			if shot == 0:
				if active_escorts() < 2:
					var spawn_at := Vector2(clampf(position.x - face * 66, arena.left_bound + 32, arena.right_bound - 32), deck - 89)
					arena.spawn_squad([["wasp", spawn_at, ""]], Vector2(arena.left_bound, arena.right_bound))
			if shot < 2 and action_clock >= shot * .30:
				var aim := aim_weapon(muzzle().direction_to(arena.player.hurtbox().get_center()))
				arena.fire_hostile(muzzle(), aim, 320, 26, 2.2, "warning", "hostile_frost", true, "cryo_impact")
				arena.sound("cryo", .95)
				shot += 1
			if shot == 2:
				finish_flight_pattern()
		3:
			if shot == 0:
				outward_pulse(245, 18)
				shot = 2
			vent_on_deck(delta, deck, 1.75)

func active_escorts() -> int:
	var count: int = 0
	for foe: ScrapHostile in arena.live:
		if foe.kind == "wasp" and not foe.dead and foe.room_index == room_index:
			count += 1
	return count

func outward_pulse(speed: float, amount: int) -> void:
	for direction in [-1.0, 1.0]:
		var offset := Vector2(float(direction) * 18, -12)
		arena.fire_hostile(position + offset, Vector2(float(direction), 0), speed, amount, 1.45, "warning", "hostile_wave")

func vent_on_deck(delta: float, deck: float, duration: float) -> void:
	rig.pose = "land"
	rig.phase = 1.0
	velocity = Vector2.DOWN * 195.0
	if deck - position.y <= maxf(1.0, velocity.y * delta):
		position.y = deck
		velocity = Vector2.ZERO
		state = "recover"
		timer = duration
		arena.effect(center(), "boss_open", face)
		arena.notice("boss_open")

func finish_flight_pattern() -> void:
	state = "track"
	velocity = Vector2.ZERO
	cooldown = .65 if hp < max_hp * .5 else 1.0

func damage(amount: int, stagger_seconds: float, origin_x: float, bypass_shield := false) -> void:
	if dead:
		return
	var multiplier := 1.0
	if is_boss():
		multiplier = 1.45 if state == "recover" else 0.52
	elif kind == "aegis_guard" and state == "track" and not bypass_shield and (origin_x - position.x) * face > 0:
		multiplier = .28
		arena.effect(center() + Vector2(face * 5, 0), "shield_hit", face)
	elif kind == "bulwark" and (origin_x - position.x) * face > 0 and state != "recover":
		multiplier = 0.67
	hp -= amount * multiplier
	if arena != null and arena.get("extraction_mode") == true and arena.has_method("spawn_popup"):
		var dealt: int = maxi(1, roundi(float(amount) * multiplier))
		var col := Color("#edf3e8")
		if multiplier > 1.1:
			col = Color("#ffcf70")
		elif multiplier < 0.8:
			col = Color("#90a4ae")
		arena.spawn_popup(center() + Vector2(0, -12), str(dealt), col)
	rig.flash = 0.09
	arena.effect(center(), "impact", signf(position.x - origin_x))
	if hp <= 0:
		dead = true
		rig.pose = "break"
		arena.hostile_destroyed(self)
	elif not is_boss():
		stagger = maxf(stagger, stagger_seconds * (0.4 if kind in ["bulwark", "rogue_wreck"] else 1.0))
		if stagger > 0.11 and state == "tell":
			state = "recover"
			timer = 0.24
			cooldown = 0.68
