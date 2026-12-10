class_name ScrapBattle
extends Node2D

signal resolved(success: bool, cargo: Array[String], duration: float, kills: int)
signal extraction_resolved(outcome: Dictionary)
signal field_reserve_spent(amount: int)

const SMUGGLER_DRONE: Texture2D = preload("res://assets/parts/wasp_head.png")
const RoomEvents = preload("res://scripts/levels/room_events.gd")
const RoomDevices = preload("res://scripts/levels/room_devices.gd")
const FX = preload("res://scripts/combat/pixelfx_clips.gd")
const FX_PLAYER = preload("res://scripts/combat/pixelfx_player.gd")
const HAZARDS = preload("res://scripts/levels/sector_hazards.gd")
const DUST = preload("res://assets/effects/dust.png")
const THRUST = preload("res://assets/effects/thrust.png")
const LOOT = preload("res://assets/effects/loot.png")
const SHOT_ART := {
	"pulse": preload("res://assets/effects/pulse.png"),
	"cannon": preload("res://assets/effects/cannon.png"),
	"enemy": preload("res://assets/effects/enemy.png"),
	"warning": preload("res://assets/effects/warning.png"),
}
const RAIL_VFX := {"muzzle": "rail_flash", "round": "rail_round", "hit": "rail_impact"}
const HOSTILE_FLASH := {
	"hostile_tracer": "hostile_muzzle", "hostile_shell": "cannon_flash",
	"hostile_missile": "missile_launch", "hostile_frost": "hostile_cryo_flash",
	"plasma_round": "plasma_flash", "scatter_round": "scatter_flash",
}
const WEAPON_VFX := {
	"scatter": {"muzzle": "scatter_flash", "round": "scatter_round"},
	"plasma_lance": {"muzzle": "plasma_flash", "round": "plasma_round", "hit": "plasma_impact"},
	"cryo_lance": {"muzzle": "cryo_flash", "round": "cryo_round", "hit": "cryo_impact"},
	"rail_repeater": RAIL_VFX,
	"back_rail": RAIL_VFX,
	"drake_siege": RAIL_VFX,
	"shock_blade": {"muzzle": "shock_slash", "round": "shock_round"},
	"micro_missile": {"muzzle": "missile_launch", "round": "missile_round", "hit": "blast"},
	"orbital_funnel": {"muzzle": "plasma_flash", "round": "plasma_round", "hit": "plasma_impact"},
	"mortar_pod": {"muzzle": "cannon_flash", "round": "flak_round"},
	"flak_burst": {"muzzle": "scatter_flash", "round": "flak_round"},
}
const AMBER := Color("#ffba7f")
const TEAL := Color("#78f0d5")
const RUST := Color("#ff7869")
const ORANGE := Color("#f0ac70")
const COMBAT_BAR_BG := Color("#101c25")
const FLOOR_BG := Color("#17242c")
const EMERGENCY_COST := 25
const POPUP_LIFE := 0.58

var mission: ScrapMission
var audio
var starting_weapon: ScrapWeapon
var pilot_scene: PackedScene = preload("res://scenes/player/pilot.tscn")
var shake_enabled := true
var control_mode := "kb_mouse"
var mouse_aim_active := false
var extraction_mode := false
var initial_slots: Dictionary = {}
var rook_upgrade_lv := 0
var repair_amount := 46.0
var vault_scrap := 0
var scrap_earned := 0
var scrap_mult := 1.0
var cargo_items: Array[Dictionary] = []
var pending_wreck_in: Dictionary = {}
var wreck_spawned := false
var wreck_site: Dictionary = {}
var wreck_rig: ScrapRig
var wreck_recovered := false
var hold_f_time := -1.0
var hold_up_time := -1.0
var relay_fast_wait := 0.0

var known: Array[String] = []
var player: ScrapPilot
var camera: Camera2D
var visited_rooms: Dictionary = {}
var cleared_rooms: Dictionary = {}
var room_waves: Dictionary = {}
var room_events: RoomEvents = RoomEvents.new()
var terrain_devices: RoomDevices
var field: ScrapField
var foreground := Node2D.new()
var live: Array[ScrapHostile] = []
var bullets: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var recovered: Array[String] = []
var left_bound := 12.0
var right_bound := 0.0
var elapsed := 0.0
var visual_time := 0.0
var view := Vector2(320, 220)
var safe_position := Vector2(80, 295)
var fall_count := 0
var frozen := false
var finished := false
var extracted := false
var extraction_ready := false
var active := false
var boss_defeated := false
var sector := 0
var squad := 0
var kills := 0
var gate_delay := -1.0
var relay_elapsed := 0.0
var relay_left := 0.0
var freeze_left := 0.0
var shake_power := 0.0
var failure_clock := 0.0
var latest := ""
var latest_time := 0.0
var rng := RandomNumberGenerator.new()
var boost_fx_rng := RandomNumberGenerator.new()
var repairs_used: Array[int] = []
var welders_used: Array[int] = []

func _ready() -> void:
	if extraction_mode:
		rng.randomize()
	else:
		rng.seed = 13612
	right_bound = mission.length - 12
	if mission.is_room_graph:
		safe_position = mission.sectors[0]["spawn"]
		visited_rooms[0] = true
		view = graph_camera_target(safe_position)
	field = ScrapField.new()
	field.mission = mission
	add_child(field)
	if mission.is_room_graph:
		terrain_devices = RoomDevices.new()
		terrain_devices.arena = self
		add_child(terrain_devices)
	camera = Camera2D.new()
	camera.position = view
	add_child(camera)
	camera.make_current()
	foreground.z_index = 2
	foreground.draw.connect(draw_combat_foreground)
	add_child(foreground)
	player = pilot_scene.instantiate() as ScrapPilot
	player.arena = self
	if starting_weapon != null:
		player.weapon = starting_weapon
	if extraction_mode:
		player.configure_loadout(initial_slots, rook_upgrade_lv)
	player.position = safe_position
	add_child(player)
	for cache in mission.caches:
		if extraction_mode:
			var c_id := str(cache.get("weapon", "pulse"))
			var c_tier := int(cache.get("tier", 1))
			var c_aff := ScrapLoadoutDB.roll_affixes(rng, 1 if c_tier >= 2 else 0)
			spawn_part_drop(ScrapLoadoutDB.make_item("drop_%d" % rng.randi(), c_id, c_tier, c_aff), cache["at"])
		else:
			spawn_drop(cache["weapon"], cache["at"])

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		mouse_aim_active = (control_mode == "kb_mouse")
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		mouse_aim_active = false
	elif event is InputEventKey and event.pressed and event.physical_keycode in [KEY_J, KEY_K, KEY_U, KEY_I, KEY_UP, KEY_DOWN]:
		if control_mode == "kb_only":
			mouse_aim_active = false

func boss_index() -> int:
	return mission.sectors.size() - 1

func active_boss() -> ScrapHostile:
	if sector == boss_index():
		for foe in live:
			if is_instance_valid(foe) and not foe.dead and foe.is_boss():
				return foe
	return null

func extraction_x() -> float:
	return extraction_point().x

func descent_x() -> float:
	return descent_point().x

func extraction_point() -> Vector2:
	if mission.is_room_graph:
		var boss_room: Dictionary = mission.sectors[boss_index()]
		var rect: Rect2 = boss_room["rect"]
		return Vector2(rect.end.x - 72, boss_room["floor_y"])
	return Vector2(mission.length - 72.0, mission.deck_y)

func descent_point() -> Vector2:
	return extraction_point() - Vector2(82, 0)

func room_floor(zone: int) -> float:
	return float(mission.sectors[zone]["floor_y"]) if mission.is_room_graph else float(mission.deck_y)

func fall_limit(zone: int) -> float:
	if mission.is_room_graph:
		var rect: Rect2 = mission.sectors[zone]["rect"]
		return rect.end.y + 140.0
	return ScrapField.FALL_LIMIT

func near_warp_pylon() -> int:
	return terrain_devices.near_pylon() if terrain_devices != null else -1

func graph_camera_target(focus: Vector2) -> Vector2:
	var room: Dictionary = mission.sectors[sector]
	var rect: Rect2 = room.get("camera_rect", room["rect"])
	var inset: Vector2 = Vector2(320, 180).min(rect.size * 0.5)
	return focus.clamp(rect.position + inset, rect.end - inset)

func locked_gate() -> bool:
	return room_events.wave > 0 or (active and sector < mission.sectors.size() and mission.sectors[sector]["locked"])

func recover_from_shaft() -> void:
	fall_count += 1
	player.position = safe_position
	player.immunity = 0.0
	player.guard = false
	player.dash_left = 0.0
	player.damage(20, safe_position.x + 24)
	player.velocity = Vector2.ZERO
	effect(safe_position, "dust", player.face)
	notice("fall_recovery")

func _physics_process(delta: float) -> void:
	if finished:
		if player.destroyed and not extracted:
			failure_clock += delta
			player.rig.phase = clampf(failure_clock / .7, 0, 1)
			if failure_clock >= 0.9:
				extracted = true
				finish_battle(false, "death")
		return
	frozen = freeze_left > 0
	freeze_left = maxf(0, freeze_left - delta)
	if frozen:
		return
	var in_chasm: bool = false
	if mission.biome == "viaduct":
		for pit: Dictionary in mission.chasms:
			var gap: Rect2 = pit["rect"]
			if int(pit["zone"]) == sector and player.position.x > gap.position.x and player.position.x < gap.end.x and player.position.y > gap.position.y + 45.0:
				in_chasm = true
				break
	# A legal descent enters the lower room at the throat, a full 140 px
	# before this plane. Looking up the nearest room here would forgive a
	# fall through a sky gap beside an unrelated room on the next row.
	if in_chasm or player.position.y > fall_limit(sector):
		recover_from_shaft()
		if finished:
			return
	elif player.is_on_floor() and absf(field.surface_below(player.position, 21) - player.position.y) < 4:
		safe_position = player.position
	elapsed += delta
	latest_time = maxf(0, latest_time - delta)
	step_projectiles(delta)
	step_hazards(delta)
	if finished:
		return
	step_encounter(delta)
	if terrain_devices != null:
		terrain_devices.step(delta)
	handle_field_interactions(delta)

func step_hazards(delta := 0.0) -> void:
	if finished or player.destroyed:
		return
	HAZARDS.step(mission.hazards, elapsed, player, delta)
	if terrain_devices == null or player.immunity > 0.0:
		return
	for gate_data: Dictionary in mission.laser_barriers:
		var bounds: Rect2 = gate_data["rect"]
		if bounds.intersects(player.hurtbox()) and terrain_devices.remaining_cores(gate_data["zone"]) > 0:
			if player.damage(16, bounds.get_center().x):
				sound("laser")
				effect(player.hurtbox().get_center(), "laser_sweep_hit", player.face)
			return

func handle_field_interactions(delta: float) -> void:
	if mission.is_room_graph and Input.is_action_just_pressed("aim_down") and Input.is_physical_key_pressed(KEY_DOWN):
		if (extraction_mode and room_events.interact(self)) or terrain_devices.warp():
			hold_f_time = -1.0
			return
	if not extraction_mode:
		if Input.is_action_just_pressed("fit"):
			try_pickup(true)
		elif Input.is_action_just_pressed("recover"):
			try_pickup(false)
		if Input.is_action_just_pressed("interact"):
			if not locked_gate() and extraction_ready and near_point(extraction_point(), 60, 48):
				extracted = true
				finished = true
				finish_battle(true, "extract")
			else:
				repair()
		return

	# Extraction mode unified + dedicated interactions
	if Input.is_action_just_pressed("fit"):
		if near_wreck_beacon():
			claim_wreck(true)
		else:
			try_pickup(true)

	# Pad D-pad Up / Q recover tap-vs-hold
	if Input.is_action_just_pressed("recover"):
		hold_up_time = 0.0
	elif hold_up_time >= 0.0:
		if Input.is_action_pressed("recover"):
			hold_up_time += delta
			if hold_up_time >= 0.30:
				hold_up_time = -1.0
				if near_wreck_beacon():
					claim_wreck(true)
				else:
					try_pickup(true)
		else:
			hold_up_time = -1.0
			if near_wreck_beacon():
				claim_wreck(false)
			else:
				try_pickup(false)

	# F / D-pad Down context interaction: terminals trigger on press; loot/wreck uses tap=stow, hold=fit!
	if Input.is_action_just_pressed("interact"):
		if try_terminal_interaction():
			hold_f_time = -1.0
		elif near_wreck_beacon() or closest_drop() >= 0:
			hold_f_time = 0.0
	elif hold_f_time >= 0.0:
		if Input.is_action_pressed("interact"):
			hold_f_time += delta
			if hold_f_time >= 0.30:
				hold_f_time = -1.0
				if near_wreck_beacon():
					claim_wreck(true)
				else:
					try_pickup(true)
		else:
			hold_f_time = -1.0
			if near_wreck_beacon():
				claim_wreck(false)
			else:
				try_pickup(false)

func try_terminal_interaction() -> bool:
	if extraction_mode and mission.is_room_graph and room_events.interact(self):
		return true
	if terrain_devices != null and terrain_devices.warp():
		return true
	if not locked_gate() and extraction_ready:
		if near_point(extraction_point(), 42, 48):
			extracted = true
			finished = true
			scrap_earned += roundi(35.0 * scrap_mult)
			finish_battle(true, "extract")
			return true
		if mission.is_procedural and near_point(descent_point(), 40, 48):
			extracted = true
			finished = true
			scrap_earned += roundi(25.0 * scrap_mult)
			finish_battle(true, "descent")
			return true
	if not locked_gate():
		var em_idx := near_emergency_exit()
		if em_idx >= 0:
			if vault_scrap + scrap_earned >= EMERGENCY_COST:
				scrap_earned -= EMERGENCY_COST
				extracted = true
				finished = true
				finish_battle(true, "emergency")
			else:
				notice("no_scrap_exit")
			return true
	var w_idx := near_welder()
	if w_idx >= 0:
		use_field_welder(w_idx)
		return true
	if near_repair():
		repair()
		return true
	return false

func finish_battle(success: bool, mode: String) -> void:
	if extraction_mode:
		var death_zone := field.zone_at(player.position.x) if is_instance_valid(field) and is_instance_valid(player) else sector
		if mission.is_room_graph:
			death_zone = mission.room_index_at(player.position, sector)
		extraction_resolved.emit({
			"success": success,
			"mode": mode,
			"cargo_items": cargo_items.duplicate(true),
			"scrap_earned": scrap_earned,
			"duration": elapsed,
			"kills": kills,
			"sector_code": mission.code,
			"depth": mission.depth,
			"death_zone": death_zone,
			"wreck_recovered": wreck_recovered,
			"final_equipped": player.active_slots.duplicate(true),
		})
	else:
		resolved.emit(success, recovered, elapsed, kills)

func near_point(pt: Vector2, dx: float, dy: float) -> bool:
	return absf(player.position.x - pt.x) <= dx and absf(player.position.y - pt.y) <= dy

func near_wreck_beacon() -> bool:
	return bool(wreck_site.get("active", false)) and near_point(wreck_site["position"], 52, 52)

func near_emergency_exit() -> int:
	for i in range(mission.emergency_exits.size()):
		if near_point(mission.emergency_exits[i], 40, 48):
			return i
	return -1

func near_welder() -> int:
	if locked_gate():
		return -1
	for i in range(mission.welder_points.size()):
		if not welders_used.has(i) and near_point(mission.welder_points[i], 38, 48):
			return i
	return -1

func use_field_welder(idx: int) -> void:
	var best_pair := []
	var best_recipe := {}
	for i in range(cargo_items.size()):
		for j in range(i + 1, cargo_items.size()):
			var rec := ScrapLoadoutDB.find_synthesis_match(cargo_items[i], cargo_items[j])
			if not rec.is_empty() and (vault_scrap + scrap_earned) >= int(rec["scrap_cost"]):
				if best_recipe.is_empty() or rec["kind"] == "hybrid":
					best_pair = [i, j]
					best_recipe = rec
	if best_recipe.is_empty():
		notice("welded_none")
		return
	welders_used.append(idx)
	scrap_earned -= int(best_recipe["scrap_cost"])
	var idx_hi: int = maxi(best_pair[0], best_pair[1])
	var idx_lo: int = mini(best_pair[0], best_pair[1])
	cargo_items.remove_at(idx_hi)
	cargo_items.remove_at(idx_lo)
	var aff := ScrapLoadoutDB.roll_affixes(rng, int(best_recipe["affix_count"]))
	var fused := ScrapLoadoutDB.make_item("weld_%d" % rng.randi(), best_recipe["out_base"], int(best_recipe["out_tier"]), aff)
	cargo_items.append(fused)
	refresh_cargo_weight()
	effect(mission.welder_points[idx] + Vector2(0, -28), "collect", 1)
	sound("salvage", 1.22)
	notice("welded_ok")

func salvage_from_cargo(index: int) -> int:
	if not extraction_mode or index < 0 or index >= cargo_items.size():
		return 0
	var item: Dictionary = cargo_items[index]
	if item.get("base_id", "") == "wreck_core":
		return 0
	var val: int = ScrapLoadoutDB.item_scrap_value(item)
	cargo_items.remove_at(index)
	scrap_earned += val
	refresh_cargo_weight()
	sound("salvage")
	if val > 0:
		spawn_popup(player.position + Vector2(0, -62), "+%d" % val, TEAL)
	return val

func equip_from_cargo(index: int) -> bool:
	if not extraction_mode or index < 0 or index >= cargo_items.size():
		return false
	var item: Dictionary = cargo_items[index]
	if not ScrapLoadoutDB.has_part(str(item.get("base_id", ""))):
		return false
	cargo_items.remove_at(index)
	var displaced: Dictionary = player.field_equip_item(item)
	if not displaced.is_empty():
		cargo_items.insert(index, displaced)
	refresh_cargo_weight()
	sound("swap")
	return true

func refresh_cargo_weight() -> void:
	var sum_w := 0.0
	for it in cargo_items:
		sum_w += ScrapLoadoutDB.item_weight(it)
	player.cargo_weight = sum_w
	player.update_weight_state()

func spawn_popup(world_pos: Vector2, text: String, col: Color) -> void:
	if popups.size() >= 32:
		popups.pop_front()
	popups.append({"position": world_pos, "text": text, "color": col, "life": POPUP_LIFE})

func _process(delta: float) -> void:
	if player == null:
		return
	visual_time += delta
	shake_power = move_toward(shake_power, 0, 34 * delta)
	var lead := player.position + Vector2(player.face * 62 + clampf(player.velocity.x * .12, -41, 41), -77)
	if not mission.is_room_graph and field.theme_at(field.zone) == 1:
		lead.y = maxf(128, lead.y)
	var boss := active_boss() if active else null
	if boss != null:
		lead.x = lerpf(player.position.x, boss.position.x, .45)
		var bounds: Vector2 = mission.sectors[sector]["bounds"]
		lead.x = clampf(lead.x, bounds.x + 214, bounds.y - 214)
		if not mission.is_room_graph:
			lead.y = clampf(lead.y, 171, 224)
	if mission.is_room_graph:
		lead = graph_camera_target(lead)
	else:
		lead = lead.clamp(Vector2(320, 38), Vector2(mission.length - 320, 237))
	view.x = lerpf(view.x, lead.x, 1.0 - exp(-delta * 7.6))
	view.y = lerpf(view.y, lead.y, 1.0 - exp(-delta * 6.2))
	camera.position = view.round()
	camera.offset = Vector2(
		roundf(sin(visual_time * 111) * shake_power), roundf(cos(visual_time * 137) * shake_power * .58)
	) if shake_enabled else Vector2.ZERO
	if mission.is_room_graph:
		field.update_view(camera.position, player.position.x, delta, player.position)
	else:
		field.update_view(camera.position, player.position.x, delta)
	for i in range(effects.size() - 1, -1, -1):
		var puff := effects[i]
		if not puff["clip"].is_empty() and (frozen or freeze_left > 0):
			continue
		puff["time"] += delta
		if puff["time"] >= puff["life"]:
			effects.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		var popup: Dictionary = popups[i]
		popup["life"] -= delta
		if float(popup["life"]) <= 0.0:
			popups.remove_at(i)
		else:
			var point: Vector2 = popup["position"]
			popup["position"] = point - Vector2(0.0, 22.0 * delta / POPUP_LIFE)
	queue_redraw()
	foreground.queue_redraw()

func step_graph_encounter(delta: float = 0.0) -> void:
	if not locked_gate():
		var new_sector: int = mission.room_index_at(player.position, sector)
		if new_sector != sector:
			sector = new_sector
			active = false
			squad = 0
	visited_rooms[sector] = true
	var room: Dictionary = mission.sectors[sector]
	var bounds: Vector2 = room["bounds"]
	if extraction_mode and not wreck_spawned and bool(pending_wreck_in.get("active", false)):
		var wreck_zone: int = clampi(int(pending_wreck_in.get("zone", 0)), 0, boss_index())
		if mission.code == str(pending_wreck_in.get("sector", "")) and sector == wreck_zone:
			spawn_pending_wreck_encounter()
	if room["kind"] == "TRIAL":
		room_events.step(self, room, delta)
		return
	if not room_waves.has(sector):
		var rect: Rect2 = room["rect"]
		# Wait until the whole pilot is through the doorway before raising a barrier.
		if bool(room["locked"]) and not rect.grow(-10).encloses(player.hurtbox()):
			return
		room_waves[sector] = 0
		spawn_next_room_wave(room, bounds)
		if bool(room["locked"]):
			active = true
			left_bound = rect.position.x + 15
			right_bound = rect.end.x - 15
			terrain_devices.seal_doors(room["gates"])
			safe_position = room["spawn"]
			match str(room["kind"]):
				"BOSS":
					audio.play_music(ScrapSound.boss_track(mission))
					var boss: ScrapHostile = active_boss()
					if boss != null:
						notice(boss.boss_label() + "_in")
				"SABOTAGE": notice(room.get("hint", "sabotage_start"))
				"ELITE_HUNT": notice("elite_start")
				_: notice("lockdown")
		elif room.has("hint"):
			notice(room["hint"])
	if cleared_rooms.has(sector):
		return
	var cores_down: bool = room["kind"] == "SABOTAGE" and terrain_devices.remaining_cores(sector) == 0
	if not cores_down:
		for foe: ScrapHostile in live:
			if foe.room_index == sector and not foe.dead and foe.kind != "rogue_wreck":
				return
		if spawn_next_room_wave(room, bounds) or room["kind"] == "SABOTAGE":
			return
	cleared_rooms[sector] = true
	if active:
		terrain_devices.open_doors()
		active = false
		left_bound = 12
		right_bound = mission.length - 12
		if sector == boss_index() and boss_defeated:
			extraction_ready = true
			notice("extract")
		else:
			notice("sabotage_clear" if room["kind"] == "SABOTAGE" else "room_clear")
			sound("salvage", .72)

func spawn_next_room_wave(room: Dictionary, bounds: Vector2) -> bool:
	var wave_index: int = room_waves[sector]
	var waves: Array = room["squads"]
	if wave_index >= waves.size():
		return false
	spawn_squad(waves[wave_index][1], bounds)
	room_waves[sector] = wave_index + 1
	squad = wave_index + 1
	return true

func overload_cores(zone: int, at: Vector2) -> void:
	for foe: ScrapHostile in live.duplicate():
		if foe.room_index == zone and not foe.dead:
			foe.damage(150, 1.5, at.x, true)
	var bonus: int = 20 + 4 * mission.depth
	scrap_earned += bonus
	spawn_popup(at, "+%d" % bonus, TEAL)
	effect(at, "blast", 1)
	shake(5)

func step_encounter(delta: float) -> void:
	if mission.is_room_graph:
		step_graph_encounter(delta)
		return
	if extraction_mode and not wreck_spawned and bool(pending_wreck_in.get("active", false)):
		if str(pending_wreck_in.get("sector", "")) == mission.code and sector == int(pending_wreck_in.get("zone", 0)):
			spawn_pending_wreck_encounter()
	if sector >= mission.sectors.size():
		return
	var room := mission.sectors[sector]
	var bounds: Vector2 = room["bounds"]
	var squads: Array = room["squads"]
	if not active:
		var trig: float = float(room.get("trigger", squads[0][0] if not squads.is_empty() else bounds.x + 30))
		if player.position.x < trig:
			return
		active = true
		squad = 0
		gate_delay = -1
		relay_elapsed = 0
		relay_fast_wait = 0.0
		if room["locked"]:
			left_bound = bounds.x + 12
			right_bound = bounds.y - 12
			if sector != boss_index():
				notice("lockdown")
		elif room.has("hint"):
			notice(room["hint"])
		if sector == boss_index():
			audio.play_music(ScrapSound.boss_track(mission))
	if room.has("relay"):
		step_relay(delta, room, bounds, squads)
		return
	if not room["locked"]:
		if squad < squads.size() and player.position.x >= float(squads[squad][0]):
			spawn_squad(squads[squad][1], bounds)
			squad += 1
		if player.position.x >= bounds.y:
			leave_sector(false)
		return
	if squad == 0:
		if not squads.is_empty():
			spawn_squad(squads[0][1], bounds)
			var boss := active_boss()
			if boss != null:
				notice(boss.boss_label() + "_in")
		squad = 1
		return
	if not live.is_empty():
		return
	if gate_delay < 0:
		gate_delay = .83
	gate_delay -= delta
	if gate_delay <= 0:
		leave_sector(true)

func step_relay(delta: float, room: Dictionary, bounds: Vector2, squads: Array) -> void:
	relay_elapsed += delta
	# BUG FIX: In procedural / fast_relay missions, clearing all live enemies fast-forwards the next wave so there's zero empty-room dead air!
	if mission.fast_relay and live.is_empty():
		relay_fast_wait += delta
		if squad < squads.size() and relay_fast_wait >= 1.15:
			relay_elapsed = maxf(relay_elapsed, float(squads[squad][0]))
			relay_fast_wait = 0.0
		elif squad >= squads.size() and relay_fast_wait >= 0.85:
			relay_elapsed = float(room["relay"])
	else:
		relay_fast_wait = 0.0
	relay_left = maxf(0.0, float(room["relay"]) - relay_elapsed)
	if squad < squads.size() and relay_elapsed >= float(squads[squad][0]):
		spawn_squad(squads[squad][1], bounds)
		notice(room["hint"] if squad == 0 else "reinforcements")
		squad += 1
	if relay_left <= 0.0 and squad == squads.size() and live.is_empty():
		leave_sector(true)

func spawn_pending_wreck_encounter() -> void:
	wreck_spawned = true
	var z_idx := clampi(int(pending_wreck_in.get("zone", 0)), 0, mission.sectors.size() - 1)
	var bounds: Vector2 = mission.sectors[z_idx]["bounds"]
	var wx := lerpf(bounds.x, bounds.y, 0.46)
	var pos: Vector2 = mission.sectors[z_idx]["spawn"] if mission.is_room_graph else field.drop_surface(Vector2(wx, mission.deck_y - 20))
	if mission.is_room_graph:
		var ground: Vector2 = field.drop_surface(pos - Vector2(0, 3))
		var room_rect: Rect2 = mission.sectors[z_idx]["rect"]
		if room_rect.grow(1).has_point(ground):
			pos = ground
	var slot_map := {}
	for entry in pending_wreck_in.get("parts", []):
		if entry is Dictionary:
			var es := str(entry.get("equip_slot", ""))
			if es == "arms":
				es = "arms_l"
			if not es.is_empty():
				slot_map[es] = entry
	var tier_sum := int(pending_wreck_in.get("tier_sum", 0))
	var force_rogue := bool(pending_wreck_in.get("force_rogue", false))
	var spawn_as_rogue := force_rogue or ((z_idx >= 2 or tier_sum >= 9) and rng.randf() < 0.45)

	if spawn_as_rogue:
		var rogue := ScrapHostile.new()
		rogue.arena = self
		rogue.room_index = z_idx
		rogue.kind = "rogue_wreck"
		rogue.hp_scale = 1.0 + 0.12 * float(mission.depth - 1)
		rogue.custom_chassis = ScrapLoadoutDB.build_visual_chassis(slot_map)
		var m_item: Dictionary = slot_map.get("main_1", slot_map.get("main_2", {}))
		rogue.custom_weapon = ScrapLoadoutDB.build_scrap_weapon(m_item, "pulse")
		rogue.rogue_dorsal = str(slot_map.get("dorsal_1", slot_map.get("dorsal_2", {})).get("base_id", ""))
		rogue.position = pos - Vector2(0, 1)
		rogue.home = rogue.position
		rogue.patrol = bounds + Vector2(24, -24)
		live.append(rogue)
		add_child(rogue)
		effect(rogue.position, "spawn_portal", -1)
		notice("rogue_wreck_in")
	else:
		activate_wreck_beacon(pos, slot_map)
		notice("wreck_spotted")

func activate_wreck_beacon(ground_pos: Vector2, slot_map: Dictionary) -> void:
	wreck_site = {"active": true, "position": ground_pos, "slots": slot_map}
	if is_instance_valid(wreck_rig):
		wreck_rig.queue_free()
	wreck_rig = ScrapRig.new()
	wreck_rig.chassis = ScrapLoadoutDB.build_visual_chassis(slot_map)
	var m_item: Dictionary = slot_map.get("main_1", slot_map.get("main_2", {}))
	wreck_rig.weapon = ScrapLoadoutDB.build_scrap_weapon(m_item, "pulse")
	wreck_rig.position = ground_pos
	wreck_rig.pose = "hurt"
	wreck_rig.phase = 0.75
	wreck_rig.facing = -1.0
	wreck_rig.modulate = Color(0.86, 0.78, 0.72, 0.94)
	add_child(wreck_rig)
	effect(ground_pos + Vector2(0, -24), "collect", 1)

func claim_wreck(board_now: bool) -> void:
	if not bool(wreck_site.get("active", false)):
		return
	if not board_now:
		if cargo_items.size() >= player.cargo_limit:
			notice("cargo_full")
			return
		cargo_items.append({"uid": "wreck_core", "base_id": "wreck_core", "tier": 1, "affixes": []})
		wreck_recovered = true
		refresh_cargo_weight()
		sound("salvage", 1.15)
		notice("wreck_packed")
	else:
		# Instant Re-board: swap current non-default parts into cargo (if space) and wear the recovered loadout!
		var prev_slots := player.active_slots.duplicate(true)
		var rec_slots: Dictionary = wreck_site.get("slots", {}).duplicate(true)
		for s_key in ScrapLoadoutDB.EQUIP_SLOTS:
			if not rec_slots.has(s_key):
				rec_slots[s_key] = {}
		player.configure_loadout(rec_slots, rook_upgrade_lv)
		player.hp = minf(player.max_hp, player.hp + 42.0)
		player.energy = player.max_energy
		for s_key in ScrapLoadoutDB.EQUIP_SLOTS:
			var old_it: Dictionary = prev_slots.get(s_key, {})
			if not old_it.is_empty():
				if cargo_items.size() < player.cargo_limit:
					cargo_items.append(old_it)
				else:
					spawn_part_drop(old_it, player.position + Vector2(18, 0))
		refresh_cargo_weight()
		wreck_recovered = true
		sound("swap", 1.1)
		notice("wreck_boarded")
	wreck_site["active"] = false
	if is_instance_valid(wreck_rig):
		wreck_rig.queue_free()
		wreck_rig = null
	effect(player.position + Vector2(0, -34), "collect", 1)

func leave_sector(was_locked: bool) -> void:
	for foe in live:
		if foe.kind == "rogue_wreck":
			continue
		foe.queue_free()
	var survivors: Array[ScrapHostile] = []
	for foe in live:
		if is_instance_valid(foe) and foe.kind == "rogue_wreck":
			survivors.append(foe)
	live = survivors
	bullets.clear()
	sector += 1
	active = false
	relay_left = 0.0
	left_bound = 12
	right_bound = mission.length - 12
	if boss_defeated:
		extraction_ready = true
		notice("extract")
	elif was_locked:
		notice("open")
		sound("salvage", .72)

func spawn_squad(foes: Array, bounds: Vector2) -> void:
	var scale_hp := 1.0 + 0.20 * float(maxi(0, mission.depth - 1)) if extraction_mode else 1.0
	for data in foes:
		var foe := ScrapHostile.new()
		foe.arena = self
		foe.kind = data[0]
		foe.room_index = sector
		foe.is_elite = data.size() > 4 and bool(data[4])
		foe.hp_scale = scale_hp
		foe.drop = data[2]
		foe.position = data[1]
		foe.home = foe.position
		foe.patrol = data[3] if data.size() > 3 else bounds + Vector2(24, -24)
		live.append(foe)
		add_child(foe)
		effect(foe.position, "spawn_portal", -1)

func station_x(room: int) -> float:
	var bounds: Vector2 = mission.sectors[room]["bounds"]
	return bounds.y + 27

func repair_index() -> int:
	if mission.is_room_graph:
		if not locked_gate():
			for i: int in range(mission.graph_repair_points.size()):
				if not repairs_used.has(i) and near_point(mission.graph_repair_points[i], 36, 47):
					return i
		return -1
	if absf(player.position.y - mission.deck_y) > 47:
		return -1
	if not locked_gate():
		for room in range(boss_index()):
			if sector > room and not repairs_used.has(room) and absf(player.position.x - station_x(room)) <= 36:
				return room
	for i in range(mission.repair_points.size()):
		var slot := boss_index() + i
		if not repairs_used.has(slot) and absf(player.position.x - mission.repair_points[i]) <= 36:
			return slot
	return -1

func repair() -> void:
	var room := repair_index()
	if room == -1:
		return
	repairs_used.append(room)
	var at: Vector2
	var amount: float = repair_amount
	if mission.is_room_graph:
		at = mission.graph_repair_points[room]
	elif room < boss_index():
		at = Vector2(station_x(room), mission.deck_y)
	else:
		at = Vector2(mission.repair_points[room - boss_index()], mission.deck_y)
		amount = player.max_hp
	player.hp = minf(player.max_hp, player.hp + amount)
	player.energy = player.max_energy
	effect(at - Vector2(0, 30), "collect", 1)
	sound("salvage")
	notice("repaired")

func near_repair() -> bool:
	return repair_index() >= 0

func spawn_drop(id: String, where: Vector2) -> void:
	if extraction_mode:
		var item := ScrapLoadoutDB.make_item("drop_%d" % rng.randi(), id, 1, [])
		spawn_part_drop(item, where)
		return
	var point := field.drop_surface(where) - Vector2(0, 14)
	for item in drops:
		if item["id"] == id and point.distance_to(item["position"]) < 24:
			return
	drops.append({"id": id, "position": point})
	effect(point, "collect", 1)

func spawn_part_drop(item: Dictionary, where: Vector2) -> void:
	var point := field.drop_surface(where) - Vector2(0, 14)
	for existing in drops:
		if point.distance_to(existing["position"]) < 16:
			point.x += 18.0
	drops.append({"id": item["base_id"], "item": item, "position": point})
	effect(point, "collect", 1)

func closest_drop() -> int:
	var best := -1
	var distance := 78.0
	for i in range(drops.size()):
		var current := (player.position + Vector2(0, -19)).distance_to(drops[i]["position"])
		var id: String = drops[i]["id"]
		if not extraction_mode and id == player.weapon.id and (known.has(id) or recovered.has(id)):
			continue
		if current < distance:
			distance = current
			best = i
	return best

func try_pickup(fit: bool) -> bool:
	var index := closest_drop()
	if index == -1 or finished:
		return false
	if extraction_mode:
		var drop_entry: Dictionary = drops[index]
		var part_item: Dictionary = drop_entry.get("item", ScrapLoadoutDB.make_item("drop_%d" % rng.randi(), drop_entry["id"], 1, []))
		if fit:
			var displaced := player.field_equip_item(part_item)
			drops.remove_at(index)
			if not displaced.is_empty():
				if cargo_items.size() < player.cargo_limit:
					cargo_items.append(displaced)
				else:
					spawn_part_drop(displaced, player.position + Vector2(-14 * player.face, 0))
			refresh_cargo_weight()
			sound("swap")
			notice("fitted")
			effect(player.position + Vector2(0, -38), "collect", 1)
			return true
		else:
			if cargo_items.size() >= player.cargo_limit:
				notice("cargo_full")
				return false
			cargo_items.append(part_item)
			var at_pos: Vector2 = drops[index]["position"]
			drops.remove_at(index)
			refresh_cargo_weight()
			sound("salvage")
			notice("stowed")
			effect(at_pos, "collect", 1)
			return true

	# Classic blueprint mode
	var item: String = drops[index]["id"]
	if fit and player.weapon.id == item:
		notice("already_fitted")
		return false
	if not fit and (known.has(item) or recovered.has(item)):
		notice("already_known")
		return false
	if fit:
		player.equip(ScrapCatalog.weapon(item))
		sound("swap")
		notice("fitted")
	else:
		recovered.append(item)
		sound("salvage")
		notice("stowed")
	var at: Vector2 = player.position + Vector2(0, -38) if fit else drops[index]["position"]
	effect(at, "collect", 1)
	drops.remove_at(index)
	return true

func hostile_destroyed(foe: ScrapHostile) -> void:
	live.erase(foe)
	kills += 1
	var boss := foe.is_boss()
	effect(foe.center(), "wreck", foe.face)
	effect(foe.position, "dust", foe.face)
	sound("explode")
	shake(7.0 if boss else 3.0)
	if foe.kind == "rogue_wreck":
		var slot_map := {}
		for entry in pending_wreck_in.get("parts", []):
			if entry is Dictionary and not str(entry.get("equip_slot", "")).is_empty():
				var equip_slot: String = str(entry["equip_slot"])
				slot_map["arms_l" if equip_slot == "arms" else equip_slot] = entry
		activate_wreck_beacon(field.drop_surface(foe.position), slot_map)
		notice("rogue_wreck_down")
		return
	if extraction_mode:
		var base_scrap := 42 if boss else (16 if foe.kind == "bulwark" else 10)
		var gained_scrap := roundi(float(base_scrap) * scrap_mult)
		scrap_earned += gained_scrap
		if gained_scrap > 0:
			spawn_popup(foe.center() + Vector2(0, -10), "+%d" % gained_scrap, TEAL)
		var drop_chance := 1.0 if (boss or foe.is_elite or foe.drop != "") else 0.58
		if rng.randf() <= drop_chance:
			var rolled := ScrapLoadoutDB.roll_enemy_drop(rng, foe.kind, mission.depth)
			if foe.drop != "" and ScrapLoadoutDB.has_part(foe.drop) and rng.randf() < 0.5:
				rolled["base_id"] = foe.drop
			if foe.is_elite:
				rolled["tier"] = maxi(2, int(rolled["tier"]))
				if rolled["affixes"].is_empty():
					rolled["affixes"] = ScrapLoadoutDB.roll_affixes(rng, 1)
			var p_item := ScrapLoadoutDB.make_item("drop_%d" % rng.randi(), rolled["base_id"], int(rolled["tier"]), rolled["affixes"])
			spawn_part_drop(p_item, foe.position)
	elif foe.drop != "":
		spawn_drop(foe.drop, foe.position)
	if boss:
		boss_defeated = true
		effect(foe.center() + Vector2(-27, -22), "wreck", -1)
		effect(foe.center() + Vector2(33, 16), "blast", 1)

func player_destroyed() -> void:
	finished = true
	bullets.clear()
	effect(player.position + Vector2(0, -37), "wreck", player.face)
	sound("explode")
	shake(7.0)

func notice(key: String) -> void:
	latest = key
	latest_time = 2.45

func freeze_for(duration: float) -> void:
	freeze_left = maxf(freeze_left, duration)

func sound(key: String, pitch := 1.0) -> void:
	audio.play_effect(key, pitch)

func shake(strength: float) -> void:
	shake_power = maxf(shake_power, strength)

func effect(point: Vector2, kind: String, face: float, stretch: Vector2 = Vector2.ONE, rotation: float = 0.0) -> void:
	var clip: Dictionary = FX.CLIPS.get(kind, {})
	var life := 0.22
	if not clip.is_empty():
		life = clip["life"]
	else:
		match kind:
			"boost": life = .105
			"dust": life = .28
	if effects.size() >= 68:
		effects.pop_front()
	var start_time := 0.0 if clip.is_empty() else -1.0 / 60.0
	var seed := boost_fx_rng.randf() if kind == "boost" else 0.0
	effects.append({"p": point, "kind": kind, "face": -1.0 if face < 0 else 1.0,
		"life": life, "time": start_time, "seed": seed, "clip": clip, "stretch": stretch, "rotation": rotation})

func player_attack(pilot: ScrapPilot, weapon: ScrapWeapon, combo: int) -> void:
	player_weapon_fire(pilot, weapon, weapon.id, {}, combo, pilot.aim_angle)

func player_weapon_fire(pilot: ScrapPilot, weapon: ScrapWeapon, base_id: String, item: Dictionary, combo: int, aim_rad: float, slot: String = "main_1") -> void:
	var direction := pilot.face
	var current := pilot.position + Vector2(0, -38)
	var def := ScrapLoadoutDB.part_def(base_id)
	var art: Dictionary = WEAPON_VFX.get(base_id, {})
	var kind_id: String = def.get("kind", "blade" if weapon.mode == ScrapWeapon.Mode.BLADE else ("cannon" if weapon.mode == ScrapWeapon.Mode.CANNON else "pulse"))
	var tier_m := ScrapLoadoutDB.tier_mult(int(item.get("tier", 1)))
	var dmg_scale := pilot.damage_mult * tier_m

	if kind_id in ["blade", "shock_blade"]:
		var struck := false
		var reach := weapon.reach + 9 * combo
		var offset := -13.0 if direction > 0 else -reach
		var arc := Rect2(current + Vector2(offset, -33), Vector2(reach + 13, 64))
		var parry_bonus := 1.35 if pilot.parry_buff_left > 0.0 else 1.0
		var final_dmg := roundi((float(def.get("damage", weapon.damage)) + combo * 6.0) * pilot.slot_melee_power(slot) * dmg_scale * parry_bonus)
		for foe in live.duplicate():
			if arc.intersects(foe.hurtbox()) and clear_shot(current, foe.hurtbox().get_center()):
				foe.damage(final_dmg, weapon.stagger, current.x, true)
				struck = true
		if terrain_devices != null and terrain_devices.melee_hit(arc, current, final_dmg):
			struck = true
		if struck:
			freeze_for(0.047 if combo == 2 else 0.035)
			shake(2.9 if combo == 2 else 1.8)
			sound("metal")
		var tip: Vector2 = pilot.shot_flash_position(slot) if pilot.rig.dual_rig else current + Vector2(12 * direction, 0)
		effect(tip, art.get("muzzle", "slash"), direction)
		sound("blade", [0.92, 1.0, 0.79][combo])
		if not pilot.is_on_floor():
			pilot.velocity.y = minf(pilot.velocity.y, 35.0)
		if kind_id == "shock_blade":
			var aim_vec := Vector2(direction * cos(aim_rad), sin(aim_rad)).normalized()
			var wave_dmg := roundi(float(def.get("wave_damage", 26)) * dmg_scale)
			fire(tip if pilot.rig.dual_rig else current + Vector2(16 * direction, -2), aim_vec, 520.0, wave_dmg, 0.52,
				"pulse", 0.14, Vector2.ZERO, false, "", art.get("round", ""))
		return

	var aim_vec := Vector2(direction * cos(aim_rad), sin(aim_rad)).normalized()
	var muzzle := current + Vector2(18 * direction, -4)
	var barrel: Vector2 = pilot.shot_flash_position(slot)
	if pilot.rig.dual_rig:
		muzzle = barrel
	var barrel_delta := barrel - muzzle if (is_zero_approx(aim_rad) and pilot.visual_weapon().muzzle.x >= 0) else Vector2.ZERO

	if kind_id == "scatter":
		var pellets := int(def.get("pellets", 4))
		var p_dmg := roundi(float(def.get("damage", 11)) * dmg_scale)
		if main_muzzle_clear(current, muzzle, p_dmg * pellets, "cannon"):
			for p_i in range(pellets):
				var spread := lerpf(-0.17, 0.17, float(p_i) / maxf(1.0, float(pellets - 1)))
				var dir := Vector2(direction * cos(aim_rad + spread), sin(aim_rad + spread)).normalized()
				fire(muzzle, dir, weapon.projectile_speed, p_dmg, weapon.reach / weapon.projectile_speed,
					"pulse", weapon.stagger, Vector2.ZERO, false, "", art["round"])
		effect(barrel, art["muzzle"], direction, Vector2.ONE, aim_rad * direction)
		sound("cannon", 1.25)
		shake(2.0)
		return

	var projectile_kind := "cannon" if kind_id in ["cannon", "plasma_lance"] else "pulse"
	var shot_dmg := roundi(float(def.get("damage", weapon.damage)) * dmg_scale)
	var pierces: bool = kind_id == "plasma_lance"
	var impact_clip: String = art.get("hit", "")
	if main_muzzle_clear(current, muzzle, shot_dmg, projectile_kind, impact_clip):
		fire(muzzle, aim_vec, weapon.projectile_speed, shot_dmg,
			weapon.reach / weapon.projectile_speed, projectile_kind, weapon.stagger, barrel_delta,
			pierces, impact_clip, art.get("round", ""))
	effect(barrel, art.get("muzzle", projectile_kind + "_flash"), direction, Vector2.ONE, aim_rad * direction)
	sound(ScrapSound.weapon_effect(base_id, projectile_kind))
	if projectile_kind == "cannon":
		shake(3.1)

func player_dorsal_fire(pilot: ScrapPilot, base_id: String, item: Dictionary, aim_rad: float, slot: String = "dorsal_1") -> void:
	var def := ScrapLoadoutDB.part_def(base_id)
	var kind_id: String = def.get("kind", "missile")
	var art: Dictionary = WEAPON_VFX.get(base_id, WEAPON_VFX["micro_missile"])
	var direction := pilot.face
	var origin: Vector2 = pilot.position + Vector2(-6 * direction, -52)
	if pilot.rig.dual_rig:
		origin = pilot.position + pilot.rig.dorsal_origin("l" if slot == "dorsal_1" else "r", direction)
	var tier_m := ScrapLoadoutDB.tier_mult(int(item.get("tier", 1)))
	var dmg := roundi(float(def.get("damage", 24)) * pilot.damage_mult * tier_m)

	match kind_id:
		"missile":
			var salvo := int(def.get("salvo", 3))
			for i in range(salvo):
				var ang := aim_rad - 0.34 + i * 0.18
				var dir := Vector2(direction * cos(ang), sin(ang)).normalized()
				fire_homing(origin + Vector2(0, -i * 3), dir, float(def.get("speed", 470.0)), dmg, 1.35,
					"pulse", 0.12, art["round"], art["hit"])
			effect(origin, art["muzzle"], direction, Vector2.ONE, aim_rad * direction)
			sound("missile")
		"flak":
			var salvo := int(def.get("salvo", 4))
			var speed := float(def.get("speed", 520.0))
			var lifetime := .72 if base_id == "flak_burst" else float(def["reach"]) / speed
			for i in range(salvo):
				var ang := -0.10 - i * 0.16
				var dir := Vector2(direction * cos(ang), sin(ang)).normalized()
				fire(origin, dir, speed, dmg, lifetime, "cannon", float(def.get("stagger", .16)),
					Vector2.ZERO, false, "", art["round"])
			effect(origin, art["muzzle"], direction, Vector2.ONE, -.22 * direction)
			sound("cannon", 1.15)
			shake(2.4)
		"rail":
			var dir := Vector2(direction * cos(aim_rad), sin(aim_rad)).normalized()
			fire(origin + Vector2(14 * direction, 2), dir, float(def.get("speed", 820.0)), dmg, 0.85,
				"cannon", 0.30, Vector2.ZERO, true, art["hit"], art["round"])
			effect(origin + Vector2(14 * direction, 2), art["muzzle"], direction, Vector2.ONE, aim_rad * direction)
			sound("rail", 0.90)
			shake(3.6)
		"drake_siege":
			var dir := Vector2(direction * cos(aim_rad), sin(aim_rad)).normalized()
			fire(origin + Vector2(14 * direction, 2), dir, 800.0, dmg, 0.85,
				"cannon", 0.34, Vector2.ZERO, true, art["hit"], art["round"])
			var missile: Dictionary = WEAPON_VFX["micro_missile"]
			for i in range(2):
				var m_dir := Vector2(direction * cos(aim_rad - 0.30 + i * 0.22), sin(aim_rad - 0.30 + i * 0.22)).normalized()
				fire_homing(origin, m_dir, 480.0, roundi(dmg * 0.38), 1.35,
					"pulse", 0.14, missile["round"], missile["hit"])
			effect(origin, missile["muzzle"], direction, Vector2.ONE, aim_rad * direction)
			effect(origin + Vector2(14 * direction, 2), art["muzzle"], direction, Vector2.ONE, aim_rad * direction)
			sound("rail", 0.76)
			shake(4.2)

func in_strike_range(origin: Vector2, reach: float, height: float, direction: float, radial: bool) -> bool:
	var gap := player.position - origin
	var horizontal := absf(gap.x) if radial else gap.x * direction
	return horizontal >= -11 and horizontal <= reach and absf(gap.y) < height

func enemy_strike(origin: Vector2, reach: float, height: float, direction: float, damage: int, radial: bool) -> bool:
	if in_strike_range(origin, reach, height, direction, radial):
		return player.damage(damage, origin.x)
	return false

func fire(from: Vector2, direction: Vector2, speed: float, damage: int, life: float,
		kind: String, stun: float = 0.0, visual_offset: Vector2 = Vector2.ZERO, pierce: bool = false,
		impact_clip: String = "", visual_clip: String = "") -> void:
	bullets.append({"p": from, "v": direction * speed, "damage": damage, "life": life,
		"kind": kind, "stun": stun, "visual_offset": visual_offset, "age": 0.0,
		"homing": false, "pierce": pierce, "hit_ids": [], "impact_clip": impact_clip, "visual_clip": visual_clip})

func fire_hostile(from: Vector2, direction: Vector2, speed: float, damage: int, life: float,
		kind: String, art: String, flash := true, impact_clip := "") -> void:
	fire(from, direction, speed, damage, life, kind, 0, Vector2.ZERO, false, impact_clip, art)
	var cue: String = HOSTILE_FLASH.get(art, "")
	if flash and not cue.is_empty():
		var side := -1.0 if direction.x < 0 else 1.0
		effect(from, cue, side, Vector2.ONE, atan2(direction.y, absf(direction.x)) * side)

func fire_arc(from: Vector2, initial_velocity: Vector2) -> void:
	bullets.append({"p": from, "v": initial_velocity, "damage": 22, "life": 3.2,
		"kind": "warning", "visual_offset": Vector2.ZERO, "age": 0.0,
		"gravity": ScrapHostile.SHELL_GRAVITY, "aoe": 44.0, "visual_clip": "hostile_shell"})
	var side := -1.0 if initial_velocity.x < 0 else 1.0
	effect(from, "cannon_flash", side, Vector2.ONE, atan2(initial_velocity.y, absf(initial_velocity.x)) * side)

func mortar_blast(at: Vector2, dart: Dictionary) -> void:
	effect(at, "blast", signf(Vector2(dart["v"]).x))
	shake(2.0)
	var body := player.hurtbox()
	var nearest := at.clamp(body.position, body.end)
	if at.distance_to(nearest) <= float(dart["aoe"]) and clear_shot(at, nearest):
		player.damage(dart["damage"], at.x)

func fire_homing(from: Vector2, direction: Vector2, speed: float, damage: int, life: float,
		kind: String, stun := 0.0, visual_clip: String = "", impact_clip: String = "") -> void:
	bullets.append({"p": from, "v": direction * speed, "damage": damage, "life": life,
		"kind": kind, "stun": stun, "visual_offset": Vector2.ZERO, "age": 0.0,
		"homing": true, "pierce": false, "hit_ids": [], "visual_clip": visual_clip, "impact_clip": impact_clip})

func clear_shot(from: Vector2, to: Vector2) -> bool:
	if from.is_equal_approx(to):
		return true
	var ray := PhysicsRayQueryParameters2D.create(from, to, ScrapField.SOLID)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func main_muzzle_clear(from: Vector2, tip: Vector2, damage: int, kind: String, impact_clip: String = "") -> bool:
	if terrain_devices == null or from.is_equal_approx(tip):
		return clear_shot(from, tip)
	# A long barrel can project through cover at contact distance. Resolve
	# its first obstruction here, before the projectile starts at the tip.
	var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, tip, ScrapField.SOLID)
	ray.hit_from_inside = true
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return true
	if hit["collider"] is RoomDevices.Breakable:
		terrain_devices.damage_object(hit["collider"], damage)
		effect(hit["position"], impact_clip if impact_clip != "" else ("blast" if kind == "cannon" else "impact"), signf(tip.x - from.x))
	return false

func step_projectiles(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var dart := bullets[i]
		if bool(dart.get("homing", false)):
			var start_point: Vector2 = dart["p"]
			var target: Vector2 = start_point
			if dart["kind"] in ["enemy", "warning"]:
				target = player.hurtbox().get_center()
			else:
				var best_distance: float = 340.0 * 340.0
				for foe: ScrapHostile in live:
					if not is_instance_valid(foe) or foe.dead:
						continue
					var distance: float = start_point.distance_squared_to(foe.center())
					if distance < best_distance:
						best_distance = distance
						target = foe.center()
			if not target.is_equal_approx(start_point):
				var speed_vector: Vector2 = dart["v"]
				var speed: float = speed_vector.length()
				var desired: Vector2 = start_point.direction_to(target) * speed
				dart["v"] = speed_vector.lerp(desired, clampf(delta * 7.5, 0.0, 1.0)).normalized() * speed
		var start: Vector2 = dart["p"]
		var stop: Vector2 = start + Vector2(dart["v"]) * delta
		var arcing := dart.has("gravity")
		if arcing:
			var acceleration := Vector2.DOWN * float(dart["gravity"])
			stop += acceleration * delta * delta * .5
			dart["v"] = Vector2(dart["v"]) + acceleration * delta
		var query := PhysicsRayQueryParameters2D.create(start, stop, ScrapField.TERRAIN if arcing else ScrapField.SOLID)
		if terrain_devices != null:
			query.hit_from_inside = true
		var wall := get_world_2d().direct_space_state.intersect_ray(query)
		if not wall.is_empty():
			stop = wall["position"]
		var kind: String = dart["kind"]
		var impact_clip: String = dart.get("impact_clip", "")
		var remove := false
		if arcing:
			var hit_pilot := segment_hits(player.hurtbox(), start, stop)
			if hit_pilot or not wall.is_empty():
				var blast_at := stop
				if hit_pilot:
					blast_at = start if start.is_equal_approx(stop) else Geometry2D.get_closest_point_to_segment(player.hurtbox().get_center(), start, stop)
				else:
					blast_at += Vector2(wall["normal"]) * .5
				mortar_blast(blast_at, dart)
				if finished:
					return
				remove = true
		elif kind == "enemy" or kind == "warning":
			if segment_hits(player.hurtbox().grow(3 if kind == "warning" else 1), start, stop):
				if player.damage(dart["damage"], start.x):
					if impact_clip != "":
						effect(player.hurtbox().get_center(), impact_clip, signf(Vector2(dart["v"]).x))
					remove = true
					if finished:
						return
		else:
			var hit_list: Array = dart.get("hit_ids", [])
			var struck: ScrapHostile
			var nearest := INF
			for foe in live:
				if hit_list.has(foe.get_instance_id()):
					continue
				if segment_hits(foe.hurtbox(), start, stop):
					var distance := foe.center().distance_squared_to(start)
					if distance < nearest:
						struck = foe
						nearest = distance
			if struck != null:
				hit_list.append(struck.get_instance_id())
				struck.damage(dart["damage"], dart["stun"], start.x, bool(dart.get("pierce", false)))
				if kind == "cannon":
					effect(struck.center(), impact_clip if impact_clip != "" else "blast", signf(Vector2(dart["v"]).x))
					shake(4.0)
					freeze_for(0.048)
					for foe in live.duplicate():
						if foe != struck and foe.center().distance_to(struck.center()) < 66 and clear_shot(struck.center(), foe.center()):
							foe.damage(26, .10, struck.center().x if foe.kind == "aegis_guard" else start.x)
				else:
					if impact_clip != "":
						effect(struck.center(), impact_clip, signf(Vector2(dart["v"]).x), Vector2(.55, .55))
					freeze_for(0.02)
				remove = not bool(dart.get("pierce", false))
		if not remove and not wall.is_empty() and wall["collider"] is RoomDevices.Breakable and kind not in ["enemy", "warning"]:
			terrain_devices.damage_object(wall["collider"], dart["damage"])
		dart["life"] -= delta
		dart["age"] += delta
		dart["p"] = stop
		if not wall.is_empty() and not arcing:
			effect(stop, impact_clip if impact_clip != "" else "impact", signf(Vector2(dart["v"]).x))
		if remove or not wall.is_empty() or dart["life"] <= 0:
			bullets.remove_at(i)

func segment_hits(box: Rect2, start: Vector2, end: Vector2) -> bool:
	if box.has_point(start) or box.has_point(end):
		return true
	var upper_right := Vector2(box.end.x, box.position.y)
	var lower_left := Vector2(box.position.x, box.end.y)
	return (
		Geometry2D.segment_intersects_segment(start, end, box.position, upper_right) != null
		or Geometry2D.segment_intersects_segment(start, end, upper_right, box.end) != null
		or Geometry2D.segment_intersects_segment(start, end, box.end, lower_left) != null
		or Geometry2D.segment_intersects_segment(start, end, lower_left, box.position) != null
	)

func _draw() -> void:
	if field == null:
		return
	var visible_area := Rect2(view - Vector2(352, 210), Vector2(704, 420))
	for wind: Dictionary in mission.wind_zones:
		var area: Rect2 = wind["rect"]
		if visible_area.intersects(area):
			FX_PLAYER.loop(self, "updraft_flow", wind["at"], visual_time, area.size / Vector2(88, 184))
	for flux: Dictionary in mission.low_grav_zones:
		var area: Rect2 = flux["rect"]
		if visible_area.intersects(area):
			FX_PLAYER.draw_floor_volume(self, "flux_field", area, visual_time, Color(1, 1, 1, .62))
	if not mission.is_room_graph:
		for i in range(mission.sectors.size()):
			var bounds: Vector2 = mission.sectors[i]["bounds"]
			var closed := locked_gate() and sector == i
			gate(bounds.x, closed, i)
			if mission.sectors[i]["locked"]:
				gate(bounds.y, closed, i)
			if i < boss_index():
				draw_station(Vector2(station_x(i), mission.deck_y), sector > i and not repairs_used.has(i), false)
		for i in range(mission.repair_points.size()):
			draw_station(Vector2(mission.repair_points[i], mission.deck_y), not repairs_used.has(boss_index() + i), false)
	else:
		for i: int in range(mission.graph_repair_points.size()):
			draw_station(mission.graph_repair_points[i], not repairs_used.has(i), false)
	for i in range(mission.welder_points.size()):
		draw_special_terminal(mission.welder_points[i], not welders_used.has(i), "WELD", AMBER)
	for pt in mission.emergency_exits:
		draw_special_terminal(pt, not locked_gate(), "EXIT", RUST)
	if mission.is_room_graph:
		var room: Dictionary = mission.sectors[sector]
		if room.has("event_at"):
			var at: Vector2 = room["event_at"]
			if room["kind"] == "SMUGGLER":
				var stocked: bool = room_events.purchases < RoomEvents.DEALS
				draw_special_terminal(at, stocked, "SMUGGLE", TEAL)
				var hover: float = roundf(sin(visual_time * 3.0) * 2.0) if stocked else 4.0
				draw_texture(SMUGGLER_DRONE, at + Vector2(-10, -64 + hover), Color.WHITE if stocked else Color.GRAY)
			elif room["kind"] == "TRIAL":
				draw_special_terminal(at, not room_events.trial_used, "TRIAL", RUST)
				if not cleared_rooms.has(sector) or room_events.time_left <= 0:
					var chest: Vector2 = room_events.cache_at(room)
					draw_texture(LOOT, chest - Vector2(10, 16))
					draw_string(ThemeDB.fallback_font, chest - Vector2(13, 19), "LOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
	if mission.is_procedural:
		draw_special_terminal(descent_point(), extraction_ready, "DEEP", AMBER)
	draw_station(extraction_point(), extraction_ready, true)
	if bool(wreck_site.get("active", false)):
		var wp: Vector2 = wreck_site["position"]
		FX_PLAYER.draw_frame(self, FX.CLIPS["spawn_portal"], wp, .27 + .13 * sin(visual_time * 4),
			Vector2(.65, .66), 0, Color(1, .82, .58, .63))
		draw_string(ThemeDB.fallback_font, wp + Vector2(-22, -62), "WRECK", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, AMBER)
	for data in drops:
		var point: Vector2 = data["position"]
		var tier := int(data.get("item", {}).get("tier", 1))
		var beam_col := AMBER if tier >= 2 else Color("#438f8c")
		FX_PLAYER.draw_frame(self, FX.CLIPS["warp_flash"], point + Vector2(0, 6),
			.24 + .11 * sin(visual_time * 4), Vector2(.30, .38), 0, Color(beam_col, .6))
		draw_texture(LOOT, point + Vector2(-10, -9 + floorf(sin(visual_time * 5) * 2)))
	for puff in effects:
		var clip: Dictionary = puff["clip"]
		if clip.is_empty():
			draw_ambient_effect(puff)
		elif not clip["front"]:
			draw_clip(self, puff, clip)
	for dart in bullets:
		if dart["kind"] == "pulse" or dart["kind"] == "cannon":
			draw_projectile(self, dart)
	draw_set_transform(Vector2.ZERO)

func draw_special_terminal(pt: Vector2, available: bool, tag: String, accent: Color) -> void:
	if absf(view.x - pt.x) > 375:
		return
	var tint := accent if available else Color("#42555c")
	draw_rect(Rect2(pt.x - 18, pt.y - 46, 36, 46), Color("#1a2832"))
	draw_rect(Rect2(pt.x - 18, pt.y - 46, 36, 46), tint, false, 1)
	draw_string(ThemeDB.fallback_font, Vector2(pt.x - 14, pt.y - 26), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tint)
	draw_rect(Rect2(pt.x - 10, pt.y - 11, 20, 4), tint if available else FLOOR_BG)

func draw_combat_foreground() -> void:
	if terrain_devices != null:
		draw_sector_fields()
	if not mission.hazards.is_empty():
		HAZARDS.draw_plumes(foreground, mission.hazards, elapsed, view)
	for puff in effects:
		var clip: Dictionary = puff["clip"]
		if not clip.is_empty() and clip["front"]:
			draw_clip(foreground, puff, clip)
	if is_instance_valid(player) and player.guard:
		draw_guard(player.position + Vector2(11 * player.face, -36), player.face, 1.0)
	for foe in live:
		if foe.dead:
			continue
		for track: Dictionary in foe.live_track:
			var area := ScrapHostile.LATE_BOSSES.track_bounds(track["at"])
			var age := ScrapHostile.LATE_BOSSES.TRACK_LIFE - float(track["life"])
			HAZARDS.draw_discharge(foreground, "live_rail", area, age)
		if foe.kind == "aegis_guard" and foe.state == "track":
			FX_PLAYER.loop(foreground, "aegis_ready", foe.center(), visual_time,
				Vector2(foe.face, 1.0) * foe.size)
		if (not foe.is_boss() and foe.hp < foe.max_hp) or foe.kind == "rogue_wreck":
			var bounds := Rect2((foe.position + Vector2(-13, -foe.body_height - 7)).round(), Vector2(26, 3))
			var health := clampf(foe.hp / maxf(1.0, foe.max_hp), 0.0, 1.0)
			foreground.draw_rect(bounds, COMBAT_BAR_BG)
			bounds.size.x = floorf(bounds.size.x * health)
			foreground.draw_rect(bounds, AMBER if foe.kind == "rogue_wreck" else RUST)
		if foe.state == "tell":
			draw_warning(foe)
	if is_instance_valid(player) and not player.destroyed:
		var state: Dictionary = player.gun_states.get("main_1", {})
		var reload_left := float(state.get("reload_left", 0.0))
		if reload_left > 0.0:
			var def := ScrapLoadoutDB.part_def(player.slot_weapon_id("main_1"))
			var duration := maxf(0.2, float(def.get("reload_time", 1.05)))
			var progress := clampf(1.0 - reload_left / duration, 0.0, 1.0)
			var bounds := Rect2((player.position + Vector2(-12, -66)).round(), Vector2(24, 2))
			foreground.draw_rect(bounds, COMBAT_BAR_BG)
			bounds.size.x = floorf(bounds.size.x * progress)
			foreground.draw_rect(bounds, ORANGE)
	for dart in bullets:
		if dart["kind"] == "enemy" or dart["kind"] == "warning":
			draw_projectile(foreground, dart)
	foreground.draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	for popup in popups:
		var caption: String = popup["text"]
		var pos: Vector2 = popup["position"]
		var tint: Color = popup["color"]
		tint.a *= float(popup["life"]) / POPUP_LIFE
		# Scrap appears beside the damage number on a killing blow.
		pos.x += 11.0 if caption.begins_with("+") else -font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x * 0.5
		pos = pos.round()
		foreground.draw_string(font, pos + Vector2.ONE, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.04, 0.08, 0.11, tint.a))
		foreground.draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tint)

func draw_projectile(canvas: Node2D, dart: Dictionary) -> void:
	var velocity: Vector2 = dart["v"]
	var visible_position: Vector2 = dart["p"] + dart["visual_offset"] * maxf(0.0, 1.0 - dart["age"] / .13)
	var visual_clip: String = dart.get("visual_clip", "")
	if not visual_clip.is_empty():
		FX_PLAYER.loop(canvas, visual_clip, visible_position, dart["age"], Vector2.ONE, Color.WHITE, velocity.angle())
		return
	canvas.draw_set_transform(visible_position, velocity.angle())
	canvas.draw_texture(SHOT_ART[dart["kind"]], Vector2(-11, -6))

func draw_clip(canvas: Node2D, puff: Dictionary, clip: Dictionary) -> void:
	var factor: Vector2 = Vector2(puff["face"], 1.0) * Vector2(puff.get("stretch", Vector2.ONE))
	FX_PLAYER.draw_frame(canvas, clip, puff["p"], float(puff["time"]) / float(puff["life"]),
		factor, puff.get("rotation", 0.0))

func draw_sector_fields() -> void:
	var visible_area: Rect2 = Rect2(view - Vector2(352, 210), Vector2(704, 420))
	terrain_devices.draw_pads(foreground, visible_area)
	for gate_data: Dictionary in mission.laser_barriers:
		var area: Rect2 = gate_data["rect"]
		if visible_area.intersects(area) and terrain_devices.remaining_cores(gate_data["zone"]) > 0:
			FX_PLAYER.draw_lock(foreground, area, elapsed, Color("#79d2f2"))

func draw_guard(at: Vector2, face: float, body_scale: float) -> void:
	var phase: float = .25 + .14 * sin(visual_time * 6.0)
	FX_PLAYER.draw_frame(foreground, FX.CLIPS["shield_hit"], at, phase,
		Vector2(face * body_scale, 1.35 * body_scale), 0.0, Color(0.72, 0.94, 1.0, 0.46))

func gate(x: float, closed: bool, room: int) -> void:
	if absf(view.x - x) > 381:
		return
	var floor_y := float(mission.deck_y)
	draw_rect(Rect2(x - 8, floor_y - 114, 16, 114), Color("#233842"), false, 2)
	draw_rect(Rect2(x - 14, floor_y - 118, 28, 12), FLOOR_BG)
	draw_line(Vector2(x - 13, floor_y - 117), Vector2(x + 13, floor_y - 117), Color("#5f7071"))
	var tone := RUST if closed else Color("#67aa9d")
	draw_rect(Rect2(x - 4, floor_y - 112, 8, 3), tone)
	draw_string(ThemeDB.fallback_font, Vector2(x - 8, floor_y - 125), "%02d" % (room + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tone)
	if closed:
		FX_PLAYER.draw_lock(self, Rect2(x - 4, floor_y - 106, 8, 106), visual_time, RUST)

func draw_station(at: Vector2, available: bool, exit_station: bool) -> void:
	if absf(view.x - at.x) > 371 or absf(view.y - at.y) > 230:
		return
	var x: float = at.x
	var y: float = at.y
	var tint := TEAL if available else Color("#42555c")
	draw_rect(Rect2(x - 20, y - 48, 40, 48), Color("#1d3139"))
	draw_rect(Rect2(x - 20, y - 48, 40, 48), Color("#526970"), false, 1)
	draw_rect(Rect2(x - 15, y - 43, 30, 24), Color("#102029"))
	draw_line(Vector2(x - 8, y - 31), Vector2(x + 8, y - 31), tint, 2)
	if exit_station:
		draw_line(Vector2(x + 8, y - 31), Vector2(x + 2, y - 37), tint, 2)
		draw_line(Vector2(x + 8, y - 31), Vector2(x + 2, y - 25), tint, 2)
	else:
		draw_line(Vector2(x, y - 39), Vector2(x, y - 23), tint, 2)
	draw_rect(Rect2(x - 11, y - 13, 22, 5), tint if available else FLOOR_BG)

func draw_warning(foe: ScrapHostile) -> void:
	var ratio := clampf(1.0 - foe.timer / foe.pattern_time, 0, 1)
	var flare := RUST if ratio > .62 else AMBER
	var tint := Color(flare, .62 + ratio * .38)
	var top := foe.position + Vector2(0, -foe.body_height - 16)
	FX_PLAYER.draw_frame(foreground, FX_PLAYER.FX.CLIPS["attack_signal"], top, ratio, Vector2.ONE, 0, flare)
	if not foe.is_boss():
		draw_squad_warning(foe, ratio, tint)
		return
	var deck := room_floor(foe.room_index)
	var tip := foe.muzzle()
	match foe.kind:
		"dreadnought", "seraph":
			draw_convoy_spire_warning(foe, deck, ratio, tint)
		"helios":
			match foe.pattern:
				0:
					var left := maxf(left_bound, view.x - 340)
					var right := minf(right_bound, view.x + 340)
					FX_PLAYER.draw_zone(foreground, Rect2(left, deck - 26, maxf(0.0, right - left), 26), ratio, tint)
				1:
					draw_radial_trace(foe.center(), 5, 82 + ratio * 64, tint)
				2:
					FX_PLAYER.draw_trace(foreground, tip, player.hurtbox().get_center(), tint)
				3:
					draw_vent_trace(foe, deck, tint)
		"valkyrie":
			match foe.pattern:
				0:
					FX_PLAYER.draw_trace(foreground, foe.position, Vector2(foe.target_x, deck), tint, 2)
					FX_PLAYER.draw_zone(foreground, Rect2(foe.target_x - 52, deck - 43, 104, 43), ratio, tint)
				1:
					for i in range(4):
						FX_PLAYER.draw_trace(foreground, tip, tip + foe.shot_direction(i) * 184, tint)
				2:
					var start := Vector2(foe.position.x, deck - 46)
					FX_PLAYER.draw_trace(foreground, start, start + Vector2(foe.face * 300, 0), tint)
					FX_PLAYER.draw_trace(foreground, tip, tip + foe.telegraph_direction().normalized() * 120, tint)
				3:
					draw_vent_trace(foe, deck, tint)
		_:
			match foe.pattern:
				0:
					FX_PLAYER.draw_zone(foreground, Rect2(foe.position.x - 131, foe.position.y - 28, 262, 28), ratio, tint)
				1:
					for i in range(4):
						FX_PLAYER.draw_trace(foreground, tip, tip + foe.shot_direction(i) * 238, tint)
				2:
					draw_charge_zone(foe, deck, 36, ratio, tint)
				3:
					for i in range(ScrapHostile.MORTAR_SLOPES.size()):
						FX_PLAYER.draw_trace(foreground, tip, tip + foe.mortar_direction(i) * 238, tint)

func draw_squad_warning(foe: ScrapHostile, ratio: float, tint: Color) -> void:
	var tip := foe.muzzle()
	match foe.kind:
		"mortar":
			var flight := foe.mortar_flight_time()
			var launch := foe.mortar_velocity()
			var previous := tip
			for i in range(1, 13):
				var t := flight * i / 12.0
				var point := tip + launch * t + Vector2.DOWN * (.5 * ScrapHostile.SHELL_GRAVITY * t * t)
				FX_PLAYER.draw_trace(foreground, previous, point, Color(tint, .58))
				previous = point
			draw_mortar_marker(previous, ratio, tint)
		"stalker":
			var start := foe.position - Vector2(0, 10)
			FX_PLAYER.draw_trace(foreground, start, start + Vector2(foe.face * 90, -14), tint, 1.5)
		"rivet":
			# The alert above the chassis is the close-range cue.
			pass
		_:
			FX_PLAYER.draw_trace(foreground, tip, tip + foe.telegraph_direction().normalized() * (72 + ratio * 28), tint)

func draw_mortar_marker(at: Vector2, ratio: float, tint: Color) -> void:
	FX_PLAYER.draw_zone(foreground, Rect2(at - Vector2(44, 10), Vector2(88, 10)), ratio, tint)

func draw_charge_zone(foe: ScrapHostile, deck: float, height: float, ratio: float, tint: Color) -> void:
	var left := minf(foe.position.x, foe.target_x)
	var length := absf(foe.position.x - foe.target_x)
	FX_PLAYER.draw_zone(foreground, Rect2(left, deck - height, length, height), ratio, tint)

func draw_vent_trace(foe: ScrapHostile, deck: float, tint: Color) -> void:
	FX_PLAYER.draw_trace(foreground, foe.position, Vector2(foe.position.x, deck), Color(TEAL, tint.a))

func draw_radial_trace(at: Vector2, directions: int, reach: float, tint: Color) -> void:
	for i in range(directions):
		var ray := Vector2.from_angle(TAU * i / directions)
		FX_PLAYER.draw_trace(foreground, at + ray * 24, at + ray * reach, tint)

func draw_convoy_spire_warning(foe: ScrapHostile, deck: float, ratio: float, tint: Color) -> void:
	if foe.kind == "dreadnought":
		match foe.pattern:
			0:
				var end_x := foe.patrol.y if foe.face > 0 else foe.patrol.x
				for i in range(3):
					var tip := foe.mounted_tip(foe.rig.rail_sweep_frame(i * .5), "rail_sweep")
					FX_PLAYER.draw_trace(foreground, tip, Vector2(end_x, tip.y), tint)
			1:
				for x: float in foe.pattern_marks:
					draw_mortar_marker(Vector2(x, deck), ratio, tint)
			2:
				draw_charge_zone(foe, deck, 56, ratio, tint)
			3:
				draw_vent_trace(foe, deck, tint)
	else:
		match foe.pattern:
			0:
				FX_PLAYER.draw_zone(foreground, ScrapHostile.LATE_BOSSES.cleave_bounds(foe), ratio, tint)
			1:
				var room: Rect2 = mission.sectors[foe.room_index]["rect"]
				var width_px: float = ScrapHostile.LATE_BOSSES.COLUMN_WIDTH
				for x: float in foe.pattern_marks:
					FX_PLAYER.draw_zone(foreground, Rect2(x - width_px * .5, room.position.y, width_px,
						deck - room.position.y), ratio, tint)
			2:
				draw_radial_trace(foe.center(), 8, 55 + 37 * ratio, tint)
			3:
				draw_vent_trace(foe, deck, tint)

func draw_ambient_effect(data: Dictionary) -> void:
	var p: Vector2 = data["p"]
	var face: float = data["face"]
	var q: float = data["time"] / data["life"]
	var kind: String = data["kind"]
	var seed: float = data["seed"]
	match kind:
		"dust":
			var frame := mini(3, int(q * 4))
			var width := 21 + q * 27
			draw_texture_rect_region(DUST, Rect2(p + Vector2(-width * .5 + face * q * 6, -20 - q * 7),
				Vector2(width, 20)), Rect2(frame * 24, 0, 24, 20))
		"boost":
			var frame := mini(3, int(q * 4))
			draw_set_transform(p, 0, Vector2(-face, 1))
			draw_texture_rect_region(THRUST, Rect2(0, -7, 32 + seed * 11, 14),
				Rect2(frame * 32, 0, 32, 14), Color(1, 1, 1, 1 - q * .68))
			draw_set_transform(Vector2.ZERO)
