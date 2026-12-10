extends Node

const FOUNDRY = preload("res://resources/missions/foundry.tres")
const VIADUCT = preload("res://resources/missions/viaduct.tres")
const SEC02_VIADUCT = preload("res://resources/missions/sec02_viaduct.tres")

@export var pilot_scene: PackedScene
@export var preview_pilot_scene: PackedScene

var screen := "title"
var settings_source := "title"
var hangar_tab := "assembly"
var hangar_view_dir: int = 0
var operation_sector: String = "SEC-01"
var recipe_page: int = 0
var active_equip_slot := "main_1"
var stash_page := 0
var hangar_notice := ""
var profile_path := "user://pilot.cfg"
var profile := ScrapProfile.new()
var audio: ScrapSound
var ui: ScrapInterface
var battle: ScrapBattle
var pad := false
var report: Dictionary = {}
var closing := false

# Cumulative run state across Continuous Deep Descent stages
var run_accum_cargo: Array[Dictionary] = []
var run_accum_scrap := 0
var run_accum_kills := 0
var run_accum_time := 0.0
var run_wreck_recovered := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	profile.path = profile_path
	profile.load_profile()
	ScrapControls.setup(profile.control_mode)
	apply_window_mode()
	audio = ScrapSound.new()
	add_child(audio)
	audio.apply(profile.music, profile.effects, profile.master)
	ui = ScrapInterface.new()
	ui.game = self
	add_child(ui)
	show_title()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(audio):
		close_game()

func close_game() -> void:
	if closing:
		return
	closing = true
	if screen == "settings":
		profile.save()
	audio.stop_audio()
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.55):
		pad = true
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		pad = false
	if event is InputEventKey and event.pressed and not event.echo and screen == "hangar" and hangar_tab == "assembly" and not ui.has_modal():
		if event.keycode in [KEY_Q, KEY_E]:
			rotate_hangar_view(-1 if event.keycode == KEY_Q else 1)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause") and not event.is_echo():
		# BUG FIX: If a modal popup (Controls / Licenses) is open, ESC closes ONLY the popup!
		if is_instance_valid(ui) and ui.close_modal():
			get_viewport().set_input_as_handled()
			return
		match screen:
			"battle": pause()
			"pause": resume()
			"settings": show_settings_parent()
			"operation": show_hangar()
			"hangar": show_title()
			_: return
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if screen == "battle":
		ui.update_hud()

func navigate(view: String) -> void:
	screen = view
	ui.build(screen)

func show_title() -> void:
	audio.play_music("hangar")
	navigate("title")

func show_hangar() -> void:
	get_tree().paused = false
	hangar_notice = ""
	audio.play_music("hangar")
	navigate("hangar")

func set_hangar_tab(tab_id: String) -> void:
	hangar_tab = tab_id
	hangar_notice = ""
	navigate("hangar")
	ui.focus_named("tab_" + tab_id)

func rotate_hangar_view(step: int) -> void:
	hangar_view_dir = posmod(hangar_view_dir + step, 2)
	navigate("hangar")
	ui.focus_named("turn_left" if step < 0 else "turn_right")

func quick_deploy_from_hangar() -> void:
	if hangar_tab != "sortie":
		set_hangar_tab("sortie")
	else:
		launch_sortie(operation_sector)

func select_operation(code: String) -> void:
	operation_sector = code
	navigate("hangar")
	ui.focus_named("select_sector_" + code)

func set_recipe_page(page: int) -> void:
	recipe_page = page
	navigate("hangar")
	ui.focus_named("recipes_prev" if page > 0 else "recipes_next")

func select_equip_slot(slot_id: String) -> void:
	active_equip_slot = slot_id
	stash_page = 0
	hangar_notice = ""
	navigate("hangar")
	ui.focus_named("slot_" + slot_id)

func step_stash_page(delta_page: int) -> void:
	stash_page += delta_page
	navigate("hangar")

func equip_stash_part(slot_id: String, uid: String) -> void:
	profile.equip_slot_uid(slot_id, uid)
	hangar_notice = ("장착 갱신 완료" if profile.locale != "en" else "Loadout updated")
	navigate("hangar")

func reset_loadout_default() -> void:
	profile.reset_to_default_rook()
	hangar_notice = ("ROOK 디폴트 세팅 적용" if profile.locale != "en" else "Reset to default ROOK")
	navigate("hangar")

func salvage_part(uid: String) -> void:
	var gained := profile.salvage_stash_uid(uid)
	if gained > 0:
		audio.play_effect("salvage")
		hangar_notice = ("+%d %s 분해 획득" % [gained, word("scrap_unit")]) if profile.locale != "en" else ("+%d Scrap salvaged" % gained)
	navigate("hangar")

func run_synthesis(uid_a: String, uid_b: String) -> void:
	var created := profile.synthesize_stash_items(uid_a, uid_b)
	if not created.is_empty():
		audio.play_effect("salvage", 1.2)
		var nm := ScrapLoadoutDB.item_title(created, profile.locale)
		var af := ScrapLoadoutDB.affix_summary(created, profile.locale)
		hangar_notice = "%s [%s]" % [nm, af] if not af.is_empty() else nm
	navigate("hangar")

func buy_supply_offer(idx: int) -> void:
	var bought := profile.buy_shop_item(idx)
	if not bought.is_empty():
		audio.play_effect("salvage")
		hangar_notice = ScrapLoadoutDB.item_title(bought, profile.locale)
	navigate("hangar")

func upgrade_facility(key: String) -> void:
	if profile.buy_upgrade(key):
		audio.play_effect("salvage", 1.15)
		hangar_notice = ("시설 강화 완료!" if profile.locale != "en" else "Facility upgraded!")
	navigate("hangar")

func show_operation() -> void:
	navigate("operation")

func launch() -> void:
	launch_mission(FOUNDRY, pilot_scene)

func launch_viaduct() -> void:
	launch_mission(VIADUCT, pilot_scene)

func launch_viaduct_preview() -> void:
	if preview_pilot_scene != null:
		launch_mission(VIADUCT, preview_pilot_scene)

func launch_procedural(sector_code: String, depth := 1, carry_slots: Dictionary = {}, carry_hp_ratio := 1.0, seed_override := 0) -> void:
	if is_instance_valid(battle):
		return
	start_extraction(ScrapProcedural.generate(sector_code, depth, seed_override), carry_slots, carry_hp_ratio)

func launch_sortie(sector_code: String) -> void:
	if is_instance_valid(battle) or not profile.unlocked_sectors.has(sector_code):
		return
	if sector_code == SEC02_VIADUCT.code:
		start_extraction(SEC02_VIADUCT, {}, 1.0)
	else:
		launch_procedural(sector_code)

func start_extraction(operation: ScrapMission, carry_slots: Dictionary, carry_hp_ratio: float) -> void:
	var depth := operation.depth
	if depth == 1:
		run_accum_cargo.clear()
		run_accum_scrap = 0
		run_accum_kills = 0
		run_accum_time = 0.0
		run_wreck_recovered = false
	battle = ScrapBattle.new()
	battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	battle.mission = operation
	battle.audio = audio
	battle.extraction_mode = true
	battle.control_mode = profile.control_mode
	battle.initial_slots = carry_slots if not carry_slots.is_empty() else profile.resolved_loadout()
	battle.rook_upgrade_lv = profile.rook_level()
	battle.repair_amount = profile.repair_bonus_hp()
	battle.vault_scrap = profile.scrap + run_accum_scrap
	battle.field_reserve_spent.connect(spend_field_reserve)
	battle.scrap_mult = 1.0 + 0.5 * float(depth - 1)
	battle.cargo_items = run_accum_cargo.duplicate(true)
	battle.pending_wreck_in = profile.pending_wreck.duplicate(true) if not run_wreck_recovered else {}
	battle.starting_weapon = ScrapCatalog.weapon(profile.selected)
	if pilot_scene != null:
		battle.pilot_scene = pilot_scene
	battle.shake_enabled = profile.shake
	battle.extraction_resolved.connect(on_extraction_resolved, CONNECT_DEFERRED)
	add_child(battle)
	battle.refresh_cargo_weight()
	if carry_hp_ratio < 0.99:
		battle.player.hp = clampf(roundf(battle.player.max_hp * carry_hp_ratio), 1.0, battle.player.max_hp)
	if depth > 1:
		battle.notice("descent_start")
	audio.play_music(ScrapSound.sector_track(operation))
	navigate("battle")

func spend_field_reserve(amount: int) -> void:
	var carried: int = clampi(run_accum_scrap, 0, amount)
	run_accum_scrap -= carried
	if amount > carried:
		profile.scrap -= amount - carried
		profile.save()

func launch_mission(operation: ScrapMission, frame: PackedScene) -> void:
	if is_instance_valid(battle):
		return
	battle = ScrapBattle.new()
	battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	battle.mission = operation
	battle.audio = audio
	battle.extraction_mode = false
	battle.control_mode = profile.control_mode
	battle.known.assign(profile.unlocked)
	battle.starting_weapon = ScrapCatalog.weapon(profile.selected)
	if frame != null:
		battle.pilot_scene = frame
	battle.shake_enabled = profile.shake
	battle.resolved.connect(end_mission, CONNECT_DEFERRED)
	add_child(battle)
	audio.play_music(ScrapSound.sector_track(operation))
	navigate("battle")

func pause() -> void:
	if not is_instance_valid(battle) or battle.finished:
		return
	get_tree().paused = true
	navigate("pause")

func resume() -> void:
	get_tree().paused = false
	navigate("battle")

func abort() -> void:
	if battle.extraction_mode:
		on_extraction_resolved({
			"success": false,
			"mode": "abort",
			"cargo_items": [],
			"scrap_earned": battle.scrap_earned,
			"duration": battle.elapsed,
			"kills": battle.kills,
			"sector_code": battle.mission.code,
			"depth": battle.mission.depth,
			"death_zone": battle.mission.room_index_at(battle.player.position, battle.sector) if battle.mission.is_room_graph else battle.field.zone_at(battle.player.position.x),
			"wreck_recovered": false,
			"final_equipped": battle.player.active_slots.duplicate(true),
		})
	else:
		end_mission(false, battle.recovered, battle.elapsed, battle.kills)

func on_extraction_resolved(outcome: Dictionary) -> void:
	if not is_instance_valid(battle):
		return
	var cleared_sector: bool = battle.boss_defeated
	remove_child(battle)
	battle.queue_free()
	battle = null
	get_tree().paused = false

	var success := bool(outcome.get("success", false))
	var mode := str(outcome.get("mode", "extract"))
	var sec_code := str(outcome.get("sector_code", "SEC-01"))
	var cur_depth := int(outcome.get("depth", 1))
	var final_eq: Dictionary = outcome.get("final_equipped", {})
	run_accum_scrap += int(outcome.get("scrap_earned", 0))
	run_accum_kills += int(outcome.get("kills", 0))
	var sector_duration := float(outcome.get("duration", 0.0))
	run_accum_time += sector_duration
	run_accum_cargo.assign(outcome.get("cargo_items", []))
	run_wreck_recovered = run_wreck_recovered or bool(outcome.get("wreck_recovered", false))

	if success and mode == "descent":
		profile.record_sector_clear(sec_code, sector_duration)
		profile.save()
		var next_code: String = ScrapProfile.NEXT_SECTOR.get(sec_code, sec_code)
		launch_procedural(next_code, cur_depth + 1, final_eq, 0.85)
		return

	var extracted_parts: Array = []
	var double_loss := false
	if success:
		var res := profile.extract_sortie(run_accum_cargo, run_accum_scrap, sec_code,
			sector_duration, run_wreck_recovered, final_eq, cleared_sector)
		extracted_parts = res.get("added", [])
	else:
		profile.scrap = maxi(0, profile.scrap + mini(0, run_accum_scrap))
		var death_res := profile.record_sortie_death(sec_code, int(outcome.get("death_zone", 0)), final_eq)
		double_loss = bool(death_res.get("previous_lost", false))

	var saved := profile.save() == OK
	report = {
		"success": success,
		"newly": [],
		"extracted_parts": extracted_parts,
		"scrap_gained": run_accum_scrap if success else 0,
		"double_loss": double_loss,
		"duration": run_accum_time,
		"kills": run_accum_kills,
		"saved": saved,
		"operation": "%s (D%d)" % [sec_code, cur_depth],
	}
	audio.play_music("hangar")
	audio.play_effect("success" if success else "failure")
	navigate("report")

func end_mission(success: bool, cargo: Array[String], duration: float, kills: int) -> void:
	if not is_instance_valid(battle):
		return
	var operation := battle.mission
	remove_child(battle)
	battle.queue_free()
	battle = null
	get_tree().paused = false
	var newly: Array[String] = []
	var saved := true
	if success:
		newly = profile.complete(cargo, duration, operation == FOUNDRY)
		saved = profile.save() == OK
	report = {"success": success, "newly": newly, "duration": duration, "kills": kills, "saved": saved,
		"operation": operation.code, "scrap_gained": (30 if operation == FOUNDRY else 20) if success else 0}
	audio.play_music("hangar")
	audio.play_effect("success" if success else "failure")
	navigate("report")

func retry_save() -> void:
	report["saved"] = profile.save() == OK
	navigate("report")

func show_settings() -> void:
	settings_source = screen
	navigate("settings")

func show_settings_parent() -> void:
	profile.save()
	navigate(settings_source)

func toggle_language() -> void:
	profile.locale = "en" if profile.locale == "ko" else "ko"
	profile.save()
	navigate("settings")
	ui.focus_named("Language")

func cycle_window_mode() -> void:
	profile.window_mode = (profile.window_mode + 1) % 3
	apply_window_mode()
	profile.save()
	navigate("settings")
	ui.focus_named("WindowMode")

func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	match profile.window_mode:
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)

func toggle_control_mode() -> void:
	profile.control_mode = "kb_only" if profile.control_mode == "kb_mouse" else "kb_mouse"
	ScrapControls.apply_preset(profile.control_mode)
	if is_instance_valid(battle):
		battle.control_mode = profile.control_mode
		if profile.control_mode == "kb_only":
			battle.mouse_aim_active = false
	profile.save()
	navigate("settings")
	ui.focus_named("ControlMode")

func toggle_shake() -> void:
	profile.shake = not profile.shake
	if is_instance_valid(battle):
		battle.shake_enabled = profile.shake
	profile.save()
	navigate("settings")
	ui.focus_named("Shake")

func set_volume(which: String, value: float) -> void:
	match which:
		"master": profile.master = value
		"music": profile.music = value
		_: profile.effects = value
	audio.apply(profile.music, profile.effects, profile.master)

func equip(id: String) -> void:
	profile.equip(id)
	navigate("hangar")
	ui.focus_named(id)

func word(key: String) -> String:
	return ScrapWords.word(key, profile.locale)
