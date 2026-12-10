class_name ScrapPilot
extends CharacterBody2D

const CHASSIS = preload("res://resources/equipment/rook.tres")
const DASH_TIME := 0.155
const GUARD_COST := 13.0
const BODY_HEIGHT := 58.0

@export var visual_chassis: ScrapChassis
@export var weapon_visuals: Dictionary = {}

var arena
var rig: ScrapRig
var weapon: ScrapWeapon
var hp := 120.0
var max_hp := 120.0
var energy := 100.0
var max_energy := 100.0
var face := 1.0
var dash_left := 0.0
var air_left := 1
var in_updraft := false
var guard := false
var hurt_left := 0.0
var immunity := 0.0
var destroyed := false

# 10-slot assembly, weight, cargo, sensor & 4-weapon state
var active_slots: Dictionary = {}
var rook_upgrade_lv := 0
var stats: Dictionary = {}
var cargo_limit := 5
var weight_limit := 72.0
var equipped_weight := 58.0
var cargo_weight := 0.0
var overweight := false
var move_speed := 189.0
var jump_power := 341.0
var dash_speed := 504.0
var dash_en_cost := 25.0
var max_air_dashes := 1
var armor_mitigation := 0.06
var en_regen_rate := 34.0
var sensor_range := 280.0
var sensor_angle_deg := 28.0
var reload_mult := 1.0
var melee_mult := 1.0
var damage_mult := 1.0
var parry_window := 0.16
var actual_guard_cost := 13.0
var parry_dorsal_cd := 1.0
var aegis_left := 0.0
var parry_buff_left := 0.0
var aim_angle := 0.0
var gun_states: Dictionary = {}
var starter_weapon_id: String = "pulse"

var cooldown := 0.0
var windup := 0.0
var queued_weapon: ScrapWeapon
var queued_slot := "main_1"
var queued_item: Dictionary = {}
var combo := 0
var combo_time := 0.0
var regen_delay := 0.0
var guard_time := 0.0
var attack_visual := 0.0
var attack_duration := 0.3
var jump_buffer := 0.0
var dash_buffer := 0.0
var attack_buffer := 0.0
var attack2_buffer := 0.0
var coyote := 0.0
var landing := 0.0
var switch_fx := 0.0
var gait := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = ScrapField.TERRAIN
	floor_snap_length = 3
	var box := RectangleShape2D.new()
	box.size = Vector2(27, BODY_HEIGHT)
	var collider := CollisionShape2D.new()
	collider.position = Vector2(0, -BODY_HEIGHT / 2)
	collider.shape = box
	add_child(collider)
	if weapon == null:
		weapon = ScrapCatalog.weapon("pulse")
	starter_weapon_id = weapon.id
	rig = ScrapRig.new()
	rig.chassis = stock_visual_chassis()
	rig.weapon = visual_weapon()
	add_child(rig)
	apply_assembly_stats(true)

func stock_visual_chassis() -> ScrapChassis:
	if visual_chassis != null:
		return visual_chassis
	if is_instance_valid(arena) and arena.get("extraction_mode") == true:
		return ScrapLoadoutDB.NATIVE_ART.chassis("rook_hd")
	return CHASSIS

func configure_loadout(slots: Dictionary, rook_lv := 0) -> void:
	active_slots = slots.duplicate(true)
	rook_upgrade_lv = rook_lv
	if is_inside_tree():
		cancel_main_actions()
		apply_assembly_stats(true)

func apply_assembly_stats(reset_vitals := false) -> void:
	if active_slots.is_empty() and rook_upgrade_lv == 0:
		stats.clear()
		max_hp = CHASSIS.core.health
		max_energy = CHASSIS.core.energy + CHASSIS.head.energy
		armor_mitigation = CHASSIS.core.armor
		en_regen_rate = 34.0
		cargo_limit = 5
		move_speed = CHASSIS.leg.speed
		jump_power = CHASSIS.leg.jump_speed
		weight_limit = 72.0
		equipped_weight = 58.0
		dash_speed = CHASSIS.booster.dash_speed
		max_air_dashes = CHASSIS.booster.air_dashes
		dash_en_cost = 25.0
		sensor_range = 280.0
		sensor_angle_deg = 28.0
		reload_mult = 1.0
		melee_mult = 1.0
		damage_mult = 1.0
		parry_window = 0.16
		actual_guard_cost = GUARD_COST
		parry_dorsal_cd = 1.0
		if is_instance_valid(rig):
			rig.chassis = stock_visual_chassis()
	else:
		stats = ScrapLoadoutDB.compute_assembly(active_slots, rook_upgrade_lv, starter_weapon_id)
		max_hp = float(stats["max_hp"])
		max_energy = float(stats["max_energy"])
		armor_mitigation = float(stats["armor"])
		en_regen_rate = float(stats["en_regen"])
		cargo_limit = int(stats["cargo_slots"])
		move_speed = float(stats["speed"])
		jump_power = float(stats["jump_speed"])
		weight_limit = float(stats["weight_limit"])
		equipped_weight = float(stats["equipped_weight"])
		dash_speed = float(stats["dash_speed"])
		max_air_dashes = int(stats["air_dashes"])
		dash_en_cost = float(stats["dash_cost"])
		sensor_range = float(stats["sensor_range"])
		sensor_angle_deg = float(stats["sensor_angle"])
		reload_mult = maxf(0.5, float(stats["reload_mult"]))
		melee_mult = float(stats["melee_mult"])
		damage_mult = float(stats["damage_mult"])
		parry_window = float(stats["parry_window"])
		actual_guard_cost = GUARD_COST * float(stats["guard_cost_mult"])
		parry_dorsal_cd = float(stats["parry_dorsal_cd"])
		if is_instance_valid(rig) and not active_slots.is_empty():
			rig.chassis = ScrapLoadoutDB.build_visual_chassis(active_slots, starter_weapon_id)

	# Sync primary weapon visual & ScrapWeapon
	var m1: Dictionary = active_slots.get("main_1", {})
	var m2: Dictionary = active_slots.get("main_2", {})
	if not m1.is_empty():
		weapon = ScrapLoadoutDB.build_scrap_weapon(m1, "pulse")
	elif not m2.is_empty():
		weapon = ScrapLoadoutDB.build_scrap_weapon(m2, "pulse")
	elif not active_slots.is_empty():
		weapon = ScrapCatalog.weapon(starter_weapon_id)
	if is_instance_valid(rig):
		rig.weapon = visual_weapon()

	rebuild_gun_states()
	update_weight_state()
	if reset_vitals:
		hp = max_hp
		energy = max_energy
		air_left = max_air_dashes
	else:
		hp = minf(hp, max_hp)
		energy = minf(energy, max_energy)

func rebuild_gun_states() -> void:
	if is_instance_valid(rig):
		rig.pose_l = "idle"
		rig.pose_r = "idle"
	for w_slot in ["main_1", "main_2", "dorsal_1", "dorsal_2"]:
		var base_id := slot_weapon_id(w_slot)
		if base_id.is_empty():
			gun_states[w_slot] = {"id": "", "ammo": 0, "max_ammo": 0, "reload_left": 0.0, "fire_cd": 0.0, "idle": 0.0, "combo": 0}
			continue
		var def := ScrapLoadoutDB.part_def(base_id)
		var max_ammo := maxi(1, int(def.get("ammo_max", 10)))
		var prev: Dictionary = gun_states.get(w_slot, {})
		if prev.get("id", "") == base_id:
			prev["max_ammo"] = max_ammo
			prev["ammo"] = clampi(int(prev.get("ammo", max_ammo)), 0, max_ammo)
			gun_states[w_slot] = prev
		else:
			gun_states[w_slot] = {
				"id": base_id,
				"ammo": max_ammo,
				"max_ammo": max_ammo,
				"reload_left": 0.0,
				"fire_cd": 0.0,
				"idle": 0.0,
				"combo": 0,
			}

func slot_weapon_id(w_slot: String) -> String:
	var item: Dictionary = active_slots.get(w_slot, {})
	if not item.is_empty():
		return str(item.get("base_id", ""))
	if w_slot == "main_1" and active_slots.get("main_2", {}).is_empty():
		return weapon.id if weapon != null else "pulse"
	return ""

func total_weight() -> float:
	return equipped_weight + cargo_weight

func update_weight_state() -> void:
	overweight = total_weight() > weight_limit + 0.01

func overweight_speed_factor() -> float:
	if not overweight:
		return 1.0
	var excess := (total_weight() - weight_limit) / maxf(20.0, weight_limit)
	return clampf(1.0 - excess * 0.65, 0.72, 0.95)

func visual_weapon() -> ScrapWeapon:
	return weapon_visuals.get(weapon.id, weapon) as ScrapWeapon

func shot_flash_position(slot: String = "main_1") -> Vector2:
	if rig.dual_rig:
		return position + rig.side_tip("r" if slot == "main_2" else "l", face)
	var recoil := attack_visual / maxf(0.05, attack_duration)
	return position + rig.firing_tip(face, recoil)

func hurtbox() -> Rect2:
	return Rect2(position + Vector2(-13, -BODY_HEIGHT), Vector2(26, BODY_HEIGHT - 5))

func equip(item: ScrapWeapon) -> void:
	weapon = item
	if not active_slots.is_empty() and active_slots.get("main_1", {}).is_empty() and active_slots.get("main_2", {}).is_empty():
		starter_weapon_id = item.id
		apply_assembly_stats(false)
	rig.weapon = visual_weapon()
	switch_fx = 0.34
	cooldown = 0.19
	queued_weapon = null
	cancel_main_actions()
	windup = 0
	attack_visual = 0
	combo = 0
	combo_time = 0.0
	rebuild_gun_states()

func field_equip_item(new_item: Dictionary) -> Dictionary:
	var base_id := str(new_item.get("base_id", ""))
	if not ScrapLoadoutDB.has_part(base_id):
		return {}
	var st: String = ScrapLoadoutDB.part_def(base_id)["slot_type"]
	var target_slot := st
	if st == "main":
		if active_slots.get("main_1", {}).is_empty():
			target_slot = "main_1"
		elif active_slots.get("main_2", {}).is_empty():
			target_slot = "main_2"
		else:
			target_slot = "main_1"
	elif st == "arms":
		target_slot = "arms_r" if not active_slots.get("arms_l", {}).is_empty() and active_slots.get("arms_r", {}).is_empty() else "arms_l"
	elif st == "dorsal":
		if active_slots.get("dorsal_1", {}).is_empty():
			target_slot = "dorsal_1"
		elif active_slots.get("dorsal_2", {}).is_empty():
			target_slot = "dorsal_2"
		else:
			target_slot = "dorsal_1"

	var previous: Dictionary = active_slots.get(target_slot, {}).duplicate(true)
	var hp_ratio := hp / maxf(1.0, max_hp)
	cancel_main_actions()
	active_slots[target_slot] = new_item.duplicate(true)
	if target_slot == "main_1":
		weapon = ScrapLoadoutDB.build_scrap_weapon(new_item, "pulse")
	apply_assembly_stats(false)
	hp = clampf(roundf(max_hp * hp_ratio), 1.0, max_hp)
	switch_fx = 0.34
	return previous

func _physics_process(delta: float) -> void:
	if destroyed or arena.finished:
		return
	if Input.is_action_just_pressed("jump"):
		jump_buffer = 0.13
	if Input.is_action_just_pressed("dash"):
		dash_buffer = 0.13
	if Input.is_action_just_pressed("attack"):
		attack_buffer = 0.17
	if Input.is_action_just_pressed("attack_2"):
		attack2_buffer = 0.17
	if arena.frozen:
		return

	jump_buffer = maxf(0, jump_buffer - delta)
	dash_buffer = maxf(0, dash_buffer - delta)
	attack_buffer = maxf(0, attack_buffer - delta)
	attack2_buffer = maxf(0, attack2_buffer - delta)
	immunity = maxf(0, immunity - delta)
	hurt_left = maxf(0, hurt_left - delta)
	landing = maxf(0, landing - delta)
	regen_delay = maxf(0, regen_delay - delta)
	switch_fx = maxf(0, switch_fx - delta)
	combo_time = maxf(0, combo_time - delta)
	cooldown = maxf(0, cooldown - delta)
	attack_visual = maxf(0, attack_visual - delta)
	aegis_left = maxf(0, aegis_left - delta)
	parry_buff_left = maxf(0, parry_buff_left - delta)
	step_gun_timers(delta)

	var floor_now := is_on_floor()
	if floor_now:
		air_left = max_air_dashes
		coyote = 0.095
	else:
		coyote = maxf(0, coyote - delta)

	# BUG FIX: Visual guard & movement/regen penalty ONLY activate when energy >= actual_guard_cost (or Aegis shield active)!
	var pressing_guard := (
		(Input.is_action_pressed("guard") and energy >= actual_guard_cost) or aegis_left > 0.0
	) and dash_left <= 0 and hurt_left <= 0
	guard_time = guard_time + delta if (Input.is_action_pressed("guard") and guard) else 0.0
	guard = pressing_guard
	if regen_delay <= 0 and not guard and dash_left <= 0:
		energy = minf(max_energy, energy + (en_regen_rate if floor_now else en_regen_rate * 0.59) * delta)

	var axis := Input.get_axis("walk_left", "walk_right")
	if axis != 0 and dash_left <= 0 and hurt_left <= 0 and windup <= 0:
		face = signf(axis)
	update_aim_direction()

	var ow_factor := overweight_speed_factor()
	if jump_buffer > 0 and coyote > 0 and hurt_left <= 0 and not guard and dash_left <= 0:
		jump_buffer = 0
		coyote = 0
		velocity.y = -jump_power * (0.90 if overweight else 1.0)
		floor_now = false
		arena.effect(position, "dust", face)
		arena.sound("step", 0.84)
	if Input.is_action_just_released("jump") and velocity.y < -138 and dash_left <= 0:
		velocity.y = -138

	var cur_dash_cost := dash_en_cost * (1.22 if overweight else 1.0)
	if dash_buffer > 0 and dash_left <= 0 and hurt_left <= 0 and energy >= cur_dash_cost and (floor_now or air_left > 0):
		start_dash(floor_now, cur_dash_cost)

	if dash_left > 0:
		dash_left = maxf(0, dash_left - delta)
		velocity = Vector2(face * dash_speed * ow_factor, 0)
		arena.effect(position + Vector2(-face * 19, -46), "boost", face)
	else:
		var mission: ScrapMission = arena.mission
		var lifted := not floor_now and mission.contains_field(mission.wind_zones, position - Vector2(0, 18))
		if lifted and not in_updraft:
			arena.sound("jumppad", .82)
		in_updraft = lifted
		if lifted:
			velocity.y = move_toward(velocity.y, -260.0, 780.0 * delta)
			air_left = maxi(air_left, mini(1, max_air_dashes))
		else:
			var gravity_scale: float = mission.gravity_scale_at(position - Vector2(0, 18))
			velocity.y = minf(440.0, velocity.y + delta * 925.0 * gravity_scale)
		var factor := (0.32 if guard and Input.is_action_pressed("guard") else 1.0) * ow_factor
		if winding_up_cannon():
			factor *= 0.43
		var target := axis * move_speed * factor if hurt_left <= 0 else 0.0
		if absf(velocity.x) > 250 and hurt_left <= 0:
			velocity.x = signf(velocity.x) * 245
		var acceleration: float = 1820.0 if floor_now else 1170.0
		if floor_now and is_zero_approx(axis) and mission.contains_field(mission.ice_spans, position):
			acceleration = 195.0
		velocity.x = move_toward(velocity.x, target, delta * acceleration)
		handle_weapons(delta)

	var impact := velocity.y
	move_and_slide()
	position.x = clampf(position.x, arena.left_bound, arena.right_bound)
	if is_on_floor() and not floor_now and impact > 145:
		landing = 0.16
		arena.effect(position, "dust", face)
		arena.sound("land")
		if impact > 285:
			arena.shake(1.9)
	if is_on_floor() and absf(velocity.x) > 65 and dash_left <= 0:
		gait += absf(velocity.x) * delta
		if gait > 41:
			gait -= 41
			arena.sound("step")
			arena.effect(position, "dust", face)
	update_rig()

func step_gun_timers(delta: float) -> void:
	for w_slot in ["main_1", "main_2", "dorsal_1", "dorsal_2"]:
		if not gun_states.has(w_slot):
			continue
		var st: Dictionary = gun_states[w_slot]
		if str(st.get("id", "")).is_empty():
			continue
		if w_slot in ["main_1", "main_2"] and rig.dual_rig:
			st["attack_left"] = maxf(0.0, float(st.get("attack_left", 0.0)) - delta)
			sync_arm_pose(w_slot)
		st["fire_cd"] = maxf(0.0, float(st["fire_cd"]) - delta)
		if float(st["reload_left"]) > 0.0:
			st["reload_left"] = maxf(0.0, float(st["reload_left"]) - delta * slot_reload_rate(w_slot))
			if float(st["reload_left"]) <= 0.0:
				st["ammo"] = int(st["max_ammo"])
		elif w_slot in ["main_1", "main_2"] and int(st["ammo"]) < int(st["max_ammo"]):
			st["idle"] = float(st.get("idle", 0.0)) + delta
			if float(st["idle"]) >= 1.15:
				st["ammo"] = int(st["max_ammo"])
				st["idle"] = 0.0

func winding_up_cannon() -> bool:
	if windup <= 0.0:
		return false
	if queued_weapon != null:
		return queued_weapon.mode == ScrapWeapon.Mode.CANNON
	for slot: String in ["main_1", "main_2"]:
		var pending: ScrapWeapon = gun_states.get(slot, {}).get("pending_weapon")
		if pending != null and pending.mode == ScrapWeapon.Mode.CANNON:
			return true
	return false

func slot_reload_rate(slot: String) -> float:
	if slot in ["main_1", "main_2"]:
		return float(stats.get("reload_mult_l" if slot == "main_1" else "reload_mult_r", reload_mult))
	return reload_mult

func slot_melee_power(slot: String) -> float:
	return float(stats.get("melee_mult_l" if slot == "main_1" else "melee_mult_r", melee_mult))

func sync_arm_pose(slot: String) -> void:
	var state: Dictionary = gun_states[slot]
	var ratio: float = float(state.get("attack_left", 0.0)) / maxf(0.01, state.get("attack_duration", 0.2))
	var action: String = state.get("action", "idle") if ratio > 0 else "idle"
	var progress: float = 1.0 - ratio if action == "slash" else ratio
	if slot == "main_1":
		rig.pose_l = action
		rig.phase_l = progress
	else:
		rig.pose_r = action
		rig.phase_r = progress

func cancel_main_actions() -> void:
	for slot: String in ["main_1", "main_2"]:
		var state: Dictionary = gun_states.get(slot, {})
		state.erase("pending_weapon")
		state["attack_left"] = 0.0
		if is_instance_valid(rig) and gun_states.has(slot):
			sync_arm_pose(slot)

func update_aim_direction() -> void:
	aim_angle = 0.0
	if arena == null:
		return
	# 1. Mouse free aim when mouse aim is active in kb_mouse preset
	if arena.get("mouse_aim_active") == true:
		var origin := position + Vector2(0, -40)
		var target: Vector2 = arena.get_global_mouse_position()
		var diff := target - origin
		if diff.length() > 10.0:
			if absf(velocity.x) < 12.0 and windup <= 0.0 and absf(diff.x) > 8.0:
				face = signf(diff.x)
			if diff.x * face > 0:
				aim_angle = clampf(atan2(diff.y, absf(diff.x)), -1.10, 0.85)
				rig.aim_angle = aim_angle
				return

	# 2. Manual vertical tilt via aim_up / aim_down
	var v_input := Input.get_axis("aim_up", "aim_down")
	if absf(v_input) > 0.35:
		aim_angle = v_input * 0.62
		rig.aim_angle = aim_angle
		return

	# 3. Head Sensor Semi-Auto Aim Assist for elevated / airborne enemies (Kite, Sentry)!
	var origin := position + Vector2(16 * face, -42)
	var max_rad := deg_to_rad(sensor_angle_deg)
	var best_angle := 0.0
	var best_dist := sensor_range
	for foe in arena.live:
		if not is_instance_valid(foe) or foe.dead:
			continue
		var diff: Vector2 = foe.center() - origin
		if diff.x * face <= 4.0:
			continue
		var dist := diff.length()
		if dist > best_dist:
			continue
		var ang := atan2(diff.y, absf(diff.x))
		if absf(ang) <= max_rad and arena.clear_shot(origin, foe.center()):
			# Only auto-tilt if a pure horizontal shot would miss the foe's hurtbox!
			var h_box: Rect2 = foe.hurtbox()
			if origin.y < h_box.position.y + 2.0 or origin.y > h_box.end.y - 2.0:
				best_dist = dist
				best_angle = ang
	aim_angle = best_angle
	rig.aim_angle = aim_angle

func start_dash(floor_now: bool, cost: float) -> void:
	dash_buffer = 0
	dash_left = DASH_TIME
	energy = maxf(0.0, energy - cost)
	regen_delay = 0.34
	immunity = maxf(immunity, 0.12)
	guard = false
	queued_weapon = null
	cancel_main_actions()
	windup = 0
	cooldown = minf(cooldown, 0.19)
	if not floor_now:
		air_left -= 1
	arena.sound("boost")

func handle_weapons(delta: float) -> void:
	# Dorsal slots fire independently at any time (even during main weapon fire!)
	if hurt_left <= 0:
		if Input.is_action_pressed("dorsal_1"):
			try_fire_dorsal("dorsal_1")
		if Input.is_action_pressed("dorsal_2"):
			try_fire_dorsal("dorsal_2")

	if not active_slots.is_empty():
		windup = 0.0
		for slot: String in ["main_1", "main_2"]:
			var state: Dictionary = gun_states[slot]
			var pending: ScrapWeapon = state.get("pending_weapon")
			if pending == null:
				continue
			state["windup"] = float(state["windup"]) - delta
			if state["windup"] <= 0.0:
				state.erase("pending_weapon")
				execute_main_attack(pending, slot, active_slots.get(slot, {}))
				if pending.mode == ScrapWeapon.Mode.CANNON:
					velocity.x -= face * 108
			else:
				windup = maxf(windup, state["windup"])
	if queued_weapon != null:
		windup -= delta
		if windup <= 0:
			var current := queued_weapon
			var slot_used := queued_slot
			var item_used := queued_item
			queued_weapon = null
			execute_main_attack(current, slot_used, item_used)
			if current.mode == ScrapWeapon.Mode.CANNON:
				velocity.x -= face * 108
		return

	if (Input.is_action_pressed("guard") and guard) or hurt_left > 0:
		return

	# Legacy fallback when active_slots is totally empty (existing tests)
	if active_slots.is_empty():
		if cooldown <= 0 and (attack_buffer > 0 or Input.is_action_pressed("attack")) and energy >= weapon.energy:
			attack_buffer = 0
			energy -= weapon.energy
			regen_delay = maxf(regen_delay, 0.13 if weapon.mode == ScrapWeapon.Mode.PULSE else 0.23)
			cooldown = weapon.recovery
			windup = weapon.windup
			queued_weapon = weapon
			queued_slot = "main_1"
			queued_item = {}
			attack_duration = minf(0.34, weapon.recovery)
			attack_visual = attack_duration
			combo = (combo + 1) % 3 if combo_time > 0 else 0
			combo_time = 0.85
		return

	# Independent Left / Right Main Weapons (main_1 & main_2)!
	if attack_buffer > 0 or Input.is_action_pressed("attack"):
		if try_queue_main("main_1"):
			attack_buffer = 0
	if attack2_buffer > 0 or Input.is_action_pressed("attack_2"):
		if try_queue_main("main_2"):
			attack2_buffer = 0
			return

func try_queue_main(w_slot: String) -> bool:
	var base_id := slot_weapon_id(w_slot)
	if base_id.is_empty() or not gun_states.has(w_slot):
		return false
	var st: Dictionary = gun_states[w_slot]
	if float(st["fire_cd"]) > 0.0 or float(st["reload_left"]) > 0.0 or int(st["ammo"]) <= 0 or st.has("pending_weapon"):
		return false
	var item: Dictionary = active_slots.get(w_slot, {})
	var def := ScrapLoadoutDB.part_def(base_id)
	var en_need := float(def.get("en_cost", 0.0))
	if energy < en_need:
		return false
	energy -= en_need
	if en_need > 0:
		regen_delay = maxf(regen_delay, 0.22)
	var w_res := ScrapLoadoutDB.build_scrap_weapon(item, base_id)
	st["ammo"] = int(st["ammo"]) - 1
	st["idle"] = 0.0
	var interval := float(def.get("interval", 0.24))
	st["fire_cd"] = interval
	if int(st["ammo"]) <= 0:
		st["reload_left"] = float(def.get("reload_time", 1.05))
	cooldown = interval
	st["pending_weapon"] = w_res
	st["windup"] = w_res.windup
	windup = maxf(windup, w_res.windup)
	st["action"] = "slash" if w_res.mode == ScrapWeapon.Mode.BLADE else "shoot"
	st["attack_duration"] = minf(0.34, interval)
	st["attack_left"] = st["attack_duration"]
	sync_arm_pose(w_slot)
	combo = (combo + 1) % 3 if combo_time > 0 else 0
	st["combo"] = combo
	combo_time = 0.85
	return true

func execute_main_attack(w_res: ScrapWeapon, slot_used: String, item_used: Dictionary) -> void:
	var base_id := w_res.id
	if arena.has_method("player_weapon_fire"):
		var chain: int = combo if active_slots.is_empty() else int(gun_states[slot_used].get("combo", 0))
		arena.player_weapon_fire(self, w_res, base_id, item_used, chain, aim_angle, slot_used)
	else:
		arena.player_attack(self, w_res, combo)

func try_fire_dorsal(d_slot: String) -> bool:
	var base_id := slot_weapon_id(d_slot)
	if base_id.is_empty() or not gun_states.has(d_slot):
		return false
	var st: Dictionary = gun_states[d_slot]
	if float(st["fire_cd"]) > 0.0 or float(st["reload_left"]) > 0.0:
		return false
	var def := ScrapLoadoutDB.part_def(base_id)
	var en_need := float(def.get("en_cost", 0.0))
	if energy < en_need:
		return false
	energy -= en_need
	if en_need > 0:
		regen_delay = maxf(regen_delay, 0.24)
	st["ammo"] = 0
	st["fire_cd"] = 0.22
	st["reload_left"] = float(def.get("reload_time", 3.5))
	var item: Dictionary = active_slots.get(d_slot, {})
	if def.get("kind", "") == "aegis":
		energy = minf(max_energy, energy + float(def.get("en_restore", 38.0)))
		aegis_left = float(def.get("shield_time", 1.35))
		arena.effect(position + Vector2(14 * face, -38), "guard", face)
		arena.sound("salvage", 1.18)
		arena.notice("aegis_on")
		return true
	if arena.has_method("player_dorsal_fire"):
		arena.player_dorsal_fire(self, base_id, item, aim_angle, d_slot)
	return true

func damage(amount: float, origin_x: float) -> bool:
	if immunity > 0 or destroyed:
		return false
	var front := (origin_x - position.x) * face >= -5
	if aegis_left > 0.0 and front:
		immunity = 0.14
		arena.sound("metal", 1.2)
		arena.effect(position + Vector2(12 * face, -36), "shield_hit", face)
		return true
	if guard and front and energy >= actual_guard_cost:
		var is_parry := guard_time <= parry_window
		energy = maxf(0.0, energy - (actual_guard_cost * 0.35 if is_parry else actual_guard_cost))
		regen_delay = 0.15 if is_parry else 0.35
		hp = maxf(0, hp - (0.0 if is_parry else amount * 0.19))
		immunity = 0.16 if is_parry else 0.12
		arena.effect(position + Vector2(12 * face, -36), "shield_hit", face)
		if is_parry:
			energy = minf(max_energy, energy + 8.0)
			parry_buff_left = 2.0
			for d_slot in ["dorsal_1", "dorsal_2"]:
				if gun_states.has(d_slot):
					gun_states[d_slot]["reload_left"] = maxf(0.0, float(gun_states[d_slot]["reload_left"]) - parry_dorsal_cd)
					if float(gun_states[d_slot]["reload_left"]) <= 0.0:
						gun_states[d_slot]["ammo"] = int(gun_states[d_slot]["max_ammo"])
			arena.sound("parry")
			arena.freeze_for(0.05)
			if arena.get("extraction_mode") == true:
				arena.notice("parry_hit")
		else:
			arena.sound("metal")
		if hp <= 0:
			die()
		return true
	hp = maxf(0, hp - amount * (1.0 - armor_mitigation))
	regen_delay = 0.33
	immunity = 0.46
	hurt_left = 0.22
	queued_weapon = null
	cancel_main_actions()
	windup = 0
	velocity.x = -signf(origin_x - position.x) * 203
	velocity.y = -79
	rig.flash = 0.13
	arena.effect(position + Vector2(0, -39), "impact", -face)
	arena.sound("hurt")
	arena.shake(4.3)
	if hp <= 0:
		die()
	return true

func die() -> void:
	destroyed = true
	arena.player_destroyed()
	rig.pose = "break"

func update_rig() -> void:
	rig.facing = face
	rig.motion = velocity.x
	rig.pose = "idle"
	rig.phase = 0.0
	if absf(velocity.x) > 30:
		rig.pose = "walk"
	if not is_on_floor():
		rig.pose = "jump" if velocity.y < 0 else "fall"
	elif landing > 0:
		rig.pose = "land"
		rig.phase = landing / 0.16
	if guard:
		rig.pose = "guard"
	if attack_visual > 0 and not rig.dual_rig:
		rig.pose = "slash" if weapon.mode == ScrapWeapon.Mode.BLADE else "shoot"
		rig.phase = 1 - attack_visual / attack_duration if rig.pose == "slash" else attack_visual / attack_duration
	if switch_fx > 0:
		rig.pose = "swap"
		rig.phase = 1 - switch_fx / .34
	if dash_left > 0:
		rig.pose = "dash"
	if hurt_left > 0:
		rig.pose = "hurt"
		rig.phase = hurt_left / 0.22
