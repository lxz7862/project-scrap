class_name ScrapInterface
extends CanvasLayer

const HANGAR = preload("res://assets/backgrounds/hangar.png")
const FONT = preload("res://assets/ui/NotoSansKR.ttf")
const ORANGE := Color("#f0ac70")
const JADE := Color("#85e6cf")
const WHITE := Color("#edf3e8")
const MUTED := Color("#a4b9b8")
const DARK := Color("#111d27")
const LINE := Color("#3f5560")
const RED := Color("#f4776f")
const ROOM_MINIMAP = preload("res://scripts/ui/room_minimap.gd")
const CARGO_PAGE_SIZE := 5

var game
var canvas: Control
var modal_close: Callable
var display_font := FontVariation.new()
var regular_font := FontVariation.new()
var ui_theme := Theme.new()
var first: Control
var focus_targets: Dictionary = {}
var hud: Dictionary = {}
var last_sfx_preview_ms := 0
var cargo_page := 0
var synth_page := 0

func _ready() -> void:
	layer = 10
	display_font.base_font = FONT
	display_font.variation_opentype = {0x77676874: 750}
	regular_font.base_font = FONT
	regular_font.variation_opentype = {0x77676874: 460}
	ui_theme.default_font = regular_font
	ui_theme.default_font_size = 13

func has_modal() -> bool:
	return modal_close.is_valid()

func close_modal() -> bool:
	if not modal_close.is_valid():
		return false
	var fn := modal_close
	modal_close = Callable()
	fn.call()
	return true

func build(view: String) -> void:
	modal_close = Callable()
	if is_instance_valid(canvas):
		remove_child(canvas)
		canvas.queue_free()
	hud.clear()
	focus_targets.clear()
	first = null
	canvas = Control.new()
	canvas.size = Vector2(640, 360)
	canvas.theme = ui_theme
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	match view:
		"title": title_view()
		"hangar": ScrapHangarUI.build_hangar(self, game)
		"operation": operation_view()
		"settings": settings_view()
		"pause": pause_view()
		"battle":
			cargo_page = 0
			battle_view()
		"report": report_view()
	if is_instance_valid(first):
		grab_if_active.call_deferred(first)

func w(key: String) -> String:
	return game.word(key)

func title_view() -> void:
	backdrop(true)
	panel(Rect2(0, 0, 329, 360), Color("#0e1822"))
	bar(Rect2(25, 25, 278, 1), LINE)
	bar(Rect2(25, 25, 32, 2), ORANGE)
	label("SCRAP DIVISION  /  PILOT TERMINAL", Rect2(29, 29, 281, 22), 9, MUTED, true)
	label("PROJECT", Rect2(28, 60, 290, 60), 42, WHITE, true)
	label("SCRAP", Rect2(23, 93, 294, 93), 76, ORANGE, true)
	label(w("title_desc"), Rect2(30, 188, 269, 48), 11, MUTED, false, true)
	button(w("title_enter"), Rect2(29, 243, 268, 37), game.show_hangar, true)
	button(w("settings"), Rect2(29, 288, 159, 30), game.show_settings)
	button(w("quit"), Rect2(195, 288, 102, 30), game.close_game)
	bar(Rect2(329, 26, 1, 309), LINE)
	unit_tag()
	label("EXTRACTION ROGUELIKE  /  0.3.0-DEMO", Rect2(30, 331, 270, 14), 8, MUTED, true)

func unit_tag() -> void:
	label("ROOK–01", Rect2(399, 74, 151, 25), 16, WHITE, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("MODULAR SALVAGE FRAME", Rect2(384, 95, 181, 17), 8, MUTED, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("BAY  01", Rect2(543, 320, 73, 20), 10, ORANGE, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func operation_view() -> void:
	if game.preview_pilot_scene != null:
		viaduct_brief()
		return
	backdrop(false)
	header(w("mission"), "FDY–01 / INDUSTRIAL DISTRICT")
	panel(Rect2(24, 98, 592, 195), DARK, LINE)
	texture_at(preload("res://assets/backgrounds/works.png"), Rect2(358, 99, 256, 192), true)
	bar(Rect2(355, 114, 1, 161), LINE)
	bar(Rect2(24, 98, 64, 2), ORANGE)
	label(w("mission_info"), Rect2(40, 112, 298, 56), 13, WHITE, true, true)
	label(w("mission_rules"), Rect2(40, 174, 298, 72), 11, MUTED, false, true)
	var rec_txt := "%s   |   CLEARS %d" % [w(game.profile.selected), game.profile.clears]
	label(rec_txt, Rect2(40, 255, 295, 22), 10, JADE, true)
	for i in range(5):
		var x := 384 + i * 43
		bar(Rect2(x - 13, 224, 41, 1), LINE)
		panel(Rect2(x - 9, 215, 18, 18), DARK, RED if i == 4 else JADE)
		label(str(i + 1), Rect2(x - 8, 215, 16, 17), 9, RED if i == 4 else JADE, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Fixed button widths so English labels never collide or overlap!
	button(w("deploy"), Rect2(24, 306, 146, 36), game.launch, true).add_theme_font_size_override("font_size", 11)
	var demo := button(w("demo_title"), Rect2(178, 306, 224, 36), game.launch_viaduct, false, "viaduct")
	demo.add_theme_font_size_override("font_size", 11)
	demo.tooltip_text = w("demo_info")
	button(w("back"), Rect2(410, 306, 98, 36), game.show_hangar).add_theme_font_size_override("font_size", 11)
	button(w("controls_title"), Rect2(516, 306, 100, 36), controls_popup).add_theme_font_size_override("font_size", 11)

func viaduct_brief() -> void:
	backdrop(false)
	header(w("demo_title"), "VIA-02 / SORTIE SELECT")
	panel(Rect2(24, 106, 592, 169), DARK, LINE)
	texture_at(preload("res://assets/backgrounds/foundry_2.png"), Rect2(378, 107, 237, 167), true)
	bar(Rect2(24, 106, 66, 2), ORANGE)
	label(w("demo_info"), Rect2(40, 120, 316, 52), 12, WHITE, true, true)
	label(w("demo_route"), Rect2(40, 178, 318, 25), 10, JADE, true, true)
	label(w("mission_rules"), Rect2(40, 208, 316, 54), 10, MUTED, false, true)
	button(w("demo_rook"), Rect2(24, 296, 234, 43), game.launch_viaduct, true, "viaduct")
	button(w("demo_dragon"), Rect2(270, 296, 234, 43), game.launch_viaduct_preview, false, "viaduct_dragon")
	button(w("quit"), Rect2(516, 296, 100, 43), game.close_game)

func settings_view() -> void:
	if game.settings_source != "pause":
		backdrop(false)
	else:
		bar(Rect2(0, 0, 640, 360), Color(.03, .06, .09, .78))
	panel(Rect2(76, 16, 488, 328), DARK, LINE)
	bar(Rect2(76, 16, 72, 2), ORANGE)
	label(w("settings"), Rect2(96, 24, 280, 32), 22, WHITE, true)

	label(w("language"), Rect2(98, 64, 168, 24), 11, MUTED)
	button("한국어" if game.profile.locale == "ko" else "English", Rect2(288, 62, 252, 26),
		game.toggle_language, false, "Language").add_theme_font_size_override("font_size", 11)

	label(w("window_mode"), Rect2(98, 96, 168, 24), 11, MUTED)
	var win_keys := ["win_windowed", "win_fullscreen", "win_borderless"]
	button(w(win_keys[clampi(game.profile.window_mode, 0, 2)]), Rect2(288, 94, 252, 26),
		game.cycle_window_mode, false, "WindowMode").add_theme_font_size_override("font_size", 11)

	label(w("control_scheme"), Rect2(98, 128, 168, 24), 11, MUTED)
	var scheme_key := "mode_kb_only" if game.profile.control_mode == "kb_only" else "mode_kb_mouse"
	button(w(scheme_key), Rect2(288, 126, 252, 26),
		game.toggle_control_mode, false, "ControlMode").add_theme_font_size_override("font_size", 11)

	add_slider(w("master_volume"), "master", game.profile.master, 162)
	add_slider(w("music_volume"), "music", game.profile.music, 192)
	add_slider(w("effects_volume"), "effects", game.profile.effects, 222)

	label(w("shake"), Rect2(98, 254, 168, 24), 11, MUTED)
	button(w("on" if game.profile.shake else "off"), Rect2(288, 252, 252, 26),
		game.toggle_shake, false, "Shake").add_theme_font_size_override("font_size", 11)

	button(w("licenses_btn"), Rect2(98, 294, 178, 32), licenses_popup).add_theme_font_size_override("font_size", 11)
	button(w("back"), Rect2(288, 294, 252, 32), game.show_settings_parent, true).add_theme_font_size_override("font_size", 11)

func add_slider(caption: String, id: String, value: float, y: int) -> void:
	label(caption, Rect2(98, y, 168, 22), 11, MUTED)
	var amount := label("%d%%" % roundi(value * 100), Rect2(494, y, 46, 22), 10, JADE, true)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var focus_ring := Panel.new()
	focus_ring.position = Vector2(286, y - 1)
	focus_ring.size = Vector2(204, 24)
	focus_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style := style(Color.TRANSPARENT, JADE, 2)
	ring_style.draw_center = false
	focus_ring.add_theme_stylebox_override("panel", ring_style)
	focus_ring.visible = false
	canvas.add_child(focus_ring)

	var slider := HSlider.new()
	slider.position = Vector2(290, y + 1)
	slider.size = Vector2(196, 20)
	slider.step = .05
	slider.max_value = 1.0
	slider.value = value
	slider.focus_entered.connect(func() -> void: focus_ring.visible = true)
	slider.focus_exited.connect(func() -> void: focus_ring.visible = false)
	slider.value_changed.connect(func(v: float) -> void:
		amount.text = "%d%%" % roundi(v * 100)
		game.set_volume(id, v)
		if id in ["effects", "master"]:
			var now := Time.get_ticks_msec()
			if now - last_sfx_preview_ms > 120:
				last_sfx_preview_ms = now
				game.audio.play_effect("ui")
	)
	canvas.add_child(slider)

func pause_view() -> void:
	bar(Rect2(0, 0, 640, 360), Color(.03, .06, .09, .74))
	var battle: ScrapBattle = game.battle
	var show_cargo := is_instance_valid(battle) and battle.extraction_mode
	var box := Rect2(24, 44, 216, 272) if show_cargo else Rect2(184, 54, 272, 253)
	var x := box.position.x
	var y := box.position.y
	var width := box.size.x - 34
	panel(box, DARK, LINE)
	bar(Rect2(x, y, 58, 2), ORANGE)
	label(w("pause"), Rect2(x + 18, y + 12, width, 41), 26, WHITE, true)
	button(w("resume"), Rect2(x + 17, y + 65, width, 38), game.resume, true)
	button(w("settings"), Rect2(x + 17, y + 112, width, 33), game.show_settings)
	button(w("controls_title"), Rect2(x + 17, y + 154, width, 33), controls_popup)
	button(w("abort"), Rect2(x + 17, y + 196, width, 33), game.abort)
	if show_cargo:
		pause_cargo_view(battle)

func pause_cargo_view(battle: ScrapBattle) -> void:
	var pilot := battle.player
	var locale: String = game.profile.locale
	var count := battle.cargo_items.size()
	var pages := maxi(1, ceili(float(count) / CARGO_PAGE_SIZE))
	cargo_page = clampi(cargo_page, 0, pages - 1)
	panel(Rect2(252, 44, 364, 272), DARK, LINE)
	bar(Rect2(252, 44, 58, 2), JADE)
	var title := w("cargo_bay") % [count, pilot.cargo_limit, pilot.total_weight(), pilot.weight_limit]
	label(title, Rect2(264, 53, 340, 24), 13, JADE, true)
	if count == 0:
		label(w("cargo_empty"), Rect2(264, 82, 340, 38), 11, MUTED)
		return

	var start := cargo_page * CARGO_PAGE_SIZE
	for i in range(start, mini(start + CARGO_PAGE_SIZE, count)):
		var item: Dictionary = battle.cargo_items[i]
		var row_y := 82 + (i - start) * 40
		panel(Rect2(264, row_y, 340, 36), Color("#162630"), LINE)
		var item_title := "%s (%.1fkg)" % [ScrapLoadoutDB.item_title(item, locale), ScrapLoadoutDB.item_weight(item)]
		if item.get("base_id", "") == "wreck_core":
			label(item_title, Rect2(272, row_y + 2, 230, 32), 10, JADE, true)
			label(w("cargo_protected"), Rect2(510, row_y + 2, 86, 32), 9, JADE, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			continue

		label(item_title, Rect2(272, row_y + 1, 230, 17), 10, WHITE, true).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var summary := ScrapLoadoutDB.part_stat_summary(item, locale)
		var affix := ScrapLoadoutDB.affix_summary(item, locale)
		if not affix.is_empty():
			summary += " · " + affix
		label(summary, Rect2(272, row_y + 17, 230, 16), 8, MUTED).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

		var fit_id := "cargo_fit_%d" % i
		var fit := cargo_button(w("cargo_fit"), Rect2(510, row_y + 6, 42, 24),
			change_cargo.bind(i, true, fit_id), fit_id)
		fit.tooltip_text = summary
		var salvage_id := "cargo_salvage_%d" % i
		var value := ScrapLoadoutDB.item_scrap_value(item)
		var salvage := cargo_button("+%d" % value, Rect2(558, row_y + 6, 40, 24),
			change_cargo.bind(i, false, salvage_id), salvage_id)
		salvage.tooltip_text = w("cargo_salvage") % value

	if pages > 1:
		var previous := cargo_button("<", Rect2(264, 286, 36, 20), step_cargo_page.bind(-1), "cargo_previous")
		previous.disabled = cargo_page == 0
		label("%d / %d" % [cargo_page + 1, pages], Rect2(304, 286, 56, 20), 9, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var next := cargo_button(">", Rect2(364, 286, 36, 20), step_cargo_page.bind(1), "cargo_next")
		next.disabled = cargo_page == pages - 1

func cargo_button(text: String, rect: Rect2, action: Callable, id: String) -> Button:
	var target := button(text, rect, action, false, id)
	target.add_theme_font_size_override("font_size", 9)
	target.size = rect.size
	target.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return target

func step_cargo_page(direction: int) -> void:
	cargo_page += direction
	build("pause")
	var key := "cargo_next" if direction > 0 else "cargo_previous"
	var target: Button = focus_targets.get(key)
	if target != null and target.disabled:
		key = "cargo_previous" if direction > 0 else "cargo_next"
	focus_named(key)

func change_cargo(index: int, fit: bool, focus_id: String) -> void:
	var battle: ScrapBattle = game.battle
	if fit:
		battle.equip_from_cargo(index)
	else:
		battle.salvage_from_cargo(index)
	build("pause")
	focus_named(focus_id)

func controls_popup() -> void:
	var back_to: String = game.screen
	modal_close = func() -> void: build(back_to)
	var pop := Panel.new()
	for child in canvas.get_children():
		if child is Button:
			child.disabled = true
	pop.position = Vector2(36, 66)
	pop.size = Vector2(568, 228)
	pop.add_theme_stylebox_override("panel", style(DARK, ORANGE))
	canvas.add_child(pop)
	place_label(pop, w("controls_title"), Rect2(18, 12, 500, 32), 20, WHITE, true)
	var y := 50
	for key in ["controls_move", "controls_field", "controls_pad", "controls_field_pad"]:
		place_label(pop, w(key), Rect2(18, y, 532, 24), 10, MUTED)
		y += 30
	var close := make_button(w("back"), Rect2(18, 182, 532, 30),
		func() -> void: close_modal(), true)
	pop.add_child(close)
	close.grab_focus()

func licenses_popup() -> void:
	var back_to: String = game.screen
	modal_close = func() -> void: build(back_to)
	var pop := Panel.new()
	for child in canvas.get_children():
		if child is Button:
			child.disabled = true
	pop.position = Vector2(44, 42)
	pop.size = Vector2(552, 276)
	pop.add_theme_stylebox_override("panel", style(DARK, JADE))
	canvas.add_child(pop)
	place_label(pop, w("licenses_btn"), Rect2(18, 12, 512, 28), 18, WHITE, true)
	var credits := (
		"PROJECT SCRAP — Salvage Mecha Extraction Action Roguelike\n\n"
		+ "• Engine: Godot Engine 4.7 (MIT License — Copyright (c) Godot Engine contributors)\n"
		+ "• Typography: Noto Sans KR (SIL Open Font License 1.1 — Google Fonts)\n"
		+ "• Combat VFX Sheets: PixelFx (MIT License — patch-gg/pixelfx)\n"
		+ "• Full license texts are bundled under /licenses in release builds."
	)
	place_label(pop, credits, Rect2(18, 46, 516, 174), 10, MUTED, false, true)
	var close := make_button(w("back"), Rect2(18, 232, 516, 30),
		func() -> void: close_modal(), true)
	pop.add_child(close)
	close.grab_focus()

func report_view() -> void:
	backdrop(false)
	var outcome: Dictionary = game.report
	var tone := JADE if outcome["success"] else RED
	header(w("success" if outcome["success"] else "failure"), "%s / DEBRIEF" % outcome["operation"])
	panel(Rect2(24, 96, 592, 204), DARK, LINE)
	bar(Rect2(24, 96, 72, 2), tone)
	label(w("time"), Rect2(42, 112, 140, 18), 10, MUTED, true)
	label(clock_text(outcome["duration"]), Rect2(41, 130, 140, 34), 24, WHITE, true)
	label(w("kills"), Rect2(204, 112, 140, 18), 10, MUTED, true)
	label("%02d" % outcome["kills"], Rect2(203, 130, 140, 34), 24, WHITE, true)
	var scrap_delta := int(outcome.get("scrap_gained", 0))
	label(w("scrap_unit"), Rect2(366, 112, 180, 18), 10, MUTED, true)
	label("%+d" % scrap_delta, Rect2(365, 130, 180, 34), 24, JADE if scrap_delta >= 0 else RED, true)

	var line_key := "report_success" if outcome["success"] else (
		"report_double_loss" if bool(outcome.get("double_loss", false)) else "report_failure"
	)
	var line := w(line_key) if outcome["saved"] else w("save_error")
	label(line, Rect2(42, 172, 548, 34), 11, MUTED, false, true)

	var extracted_parts: Array = outcome.get("extracted_parts", [])
	var items: Array = outcome.get("newly", [])
	if not extracted_parts.is_empty():
		var names: Array[String] = []
		for ep in extracted_parts:
			if ep is Dictionary:
				var nm := ScrapLoadoutDB.item_title(ep, game.profile.locale)
				var af := ScrapLoadoutDB.affix_summary(ep, game.profile.locale)
				names.append(nm + (" [" + af + "]" if not af.is_empty() else ""))
		label(" · ".join(names), Rect2(42, 214, 548, 72), 10, JADE, true, true)
	elif items.is_empty():
		label(w("no_unlock"), Rect2(42, 242, 549, 23), 11, MUTED)
	else:
		var x := 43
		for id in items:
			texture_at(ScrapCatalog.weapon(id).icon, Rect2(x, 238, 48, 28))
			label(w("unlocked") + "  /  " + w(id), Rect2(x + 57, 238, 202, 28), 11, tone, true)
			x += 265
	button(w("return") if outcome["saved"] else w("save_retry"), Rect2(24, 310, 344, 34),
		game.show_hangar if outcome["saved"] else game.retry_save, true)

func battle_view() -> void:
	panel(Rect2(10, 9, 178, 46), Color("#101c26e8"), LINE)
	bar(Rect2(10, 9, 31, 1), ORANGE)
	label(w("armor"), Rect2(17, 10, 50, 13), 8, WHITE, true)
	hud["hp_count"] = label("", Rect2(105, 10, 75, 13), 8, WHITE, true)
	hud["hp_count"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter("hp", Rect2(17, 25, 163, 5), ORANGE)
	label(w("energy"), Rect2(17, 32, 64, 17), 8, MUTED, true)
	meter("energy", Rect2(69, 38, 111, 5), JADE)
	hud["overweight"] = label(w("overweight"), Rect2(12, 57, 110, 14), 8, RED, true)
	hud["overweight"].visible = false

	# Top-right 4-Weapon + Cargo/Weight/Scrap HUD
	panel(Rect2(422, 9, 208, 64), Color("#101c26e8"), LINE)
	bar(Rect2(598, 9, 32, 1), JADE)
	var slot_coords := [
		["main_1", Rect2(428, 11, 96, 13)],
		["main_2", Rect2(530, 11, 96, 13)],
		["dorsal_1", Rect2(428, 30, 96, 13)],
		["dorsal_2", Rect2(530, 30, 96, 13)],
	]
	for sc in slot_coords:
		var sid: String = sc[0]
		var sr: Rect2 = sc[1]
		hud["wlbl_" + sid] = label("", sr, 7, WHITE, true)
		hud["wlbl_" + sid].vertical_alignment = VERTICAL_ALIGNMENT_TOP
		hud["wlbl_" + sid].clip_text = true
		meter("wbar_" + sid, Rect2(sr.position.x, sr.position.y + 14, sr.size.x - 4, 2), JADE)
	hud["cargo"] = label("", Rect2(428, 53, 196, 15), 7, MUTED, true)

	var title_rect: Rect2 = Rect2(192, 11, 234, 21)
	if game.battle.mission.is_room_graph:
		panel(Rect2(195, 9, 219, 23), Color("#101c26ed"), LINE)
		title_rect = Rect2(195, 10, 219, 21)
	hud["sector"] = label("", title_rect, 10, WHITE, true)
	hud["sector"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if game.battle.mission.is_room_graph:
		var minimap: Control = ROOM_MINIMAP.new()
		minimap.position = Vector2(246, 33)
		minimap.size = Vector2(148, 42)
		canvas.add_child(minimap)
		minimap.configure(game.battle.mission.sectors)
		hud["minimap"] = minimap
	else:
		for i in range(5):
			hud["pip%d" % i] = bar(Rect2(261 + i * 21, 37, 14, 3), LINE)
	hud["relay"] = label("", Rect2(180, 47, 250, 18), 9, JADE, true)
	hud["relay"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud["notice"] = label("", Rect2(95, 89, 450, 18), 10, JADE, true)
	hud["notice"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud["boss_tag"] = label("", Rect2(181, 57, 250, 17), 9, RED, true)
	hud["boss_tag"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter("boss", Rect2(196, 76, 220, 5), RED)
	var prompt_y: int = 110 if game.battle.mission.is_room_graph else 329
	hud["prompt_bg"] = panel(Rect2(55, prompt_y, 530, 22), Color("#0a131dec"), LINE)
	hud["prompt"] = label("", Rect2(60, prompt_y, 520, 22), 9, WHITE, true)
	hud["prompt"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	update_hud()

func update_hud() -> void:
	var battle: ScrapBattle = game.battle
	if hud.is_empty() or not is_instance_valid(battle):
		return
	var pilot: ScrapPilot = battle.player
	var ko: bool = game.profile.locale != "en"
	hud["hp"].size.x = floorf(163 * pilot.hp / maxf(1.0, pilot.max_hp))
	hud["energy"].size.x = floorf(111 * pilot.energy / maxf(1.0, pilot.max_energy))
	hud["hp_count"].text = "%03d / %03d" % [ceili(pilot.hp), ceili(pilot.max_hp)]
	hud["overweight"].visible = pilot.overweight

	for sid in ["main_1", "main_2", "dorsal_1", "dorsal_2"]:
		var wid := pilot.slot_weapon_id(sid)
		var badge := ScrapControls.badge(sid, game.profile.control_mode, game.pad)
		var bar_w := 88.0
		if wid.is_empty():
			hud["wlbl_" + sid].text = "%s —" % badge
			hud["wlbl_" + sid].add_theme_color_override("font_color", LINE)
			hud["wbar_" + sid].size.x = 0
		else:
			var gst: Dictionary = pilot.gun_states.get(sid, {})
			var rl := float(gst.get("reload_left", 0.0))
			var ammo := int(gst.get("ammo", 1))
			var max_a := maxi(1, int(gst.get("max_ammo", 1)))
			hud["wlbl_" + sid].text = "%s %s" % [badge, w(wid)]
			hud["wlbl_" + sid].add_theme_color_override("font_color", ORANGE if rl > 0.0 else WHITE)
			if rl > 0.0:
				var r_tot := maxf(0.2, float(ScrapLoadoutDB.part_def(wid).get("reload_time", 1.2)))
				hud["wbar_" + sid].color = ORANGE
				hud["wbar_" + sid].size.x = floorf(bar_w * clampf(1.0 - rl / r_tot, 0.0, 1.0))
			else:
				hud["wbar_" + sid].color = JADE
				hud["wbar_" + sid].size.x = floorf(bar_w * float(ammo) / float(max_a))

	if battle.extraction_mode:
		hud["cargo"].text = "%s %d/%d · %.0f/%.0fkg · +%d %s · %s" % [
			w("cargo"), battle.cargo_items.size(), pilot.cargo_limit,
			pilot.total_weight(), pilot.weight_limit,
			battle.scrap_earned, w("scrap_unit"), clock_text(battle.elapsed)
		]
	else:
		hud["cargo"].text = "%s  %02d     /     %s" % [w("cargo"), battle.recovered.size(), clock_text(battle.elapsed)]

	var graph: bool = battle.mission.is_room_graph
	var zone: int = battle.mission.room_index_at(pilot.position, battle.sector) if graph else battle.field.zone_at(pilot.position.x)
	if battle.mission.is_procedural:
		hud["sector"].text = "%s (D%d)  /  %s" % [battle.mission.code, battle.mission.depth, w(battle.mission.sectors[zone]["label"])]
	elif battle.mission.district_number > 0:
		hud["sector"].text = "SECTOR %02d  /  %s" % [battle.mission.district_number, w(battle.mission.sectors[zone]["label"])]
	else:
		hud["sector"].text = "%02d   /   %s" % [zone + 1, w(battle.mission.sectors[zone]["label"])]
	if not graph:
		for i in range(5):
			hud["pip%d" % i].color = ORANGE if i == zone else (JADE if i < battle.sector else LINE)
	var relaying: bool = battle.active and battle.sector < battle.mission.sectors.size() and battle.mission.sectors[battle.sector].has("relay")
	var relay_text := ""
	if relaying:
		relay_text = "%s  %s" % [w("demo_relay"), clock_text(ceilf(battle.relay_left))] if battle.relay_left > 0 else w("demo_relay_clear")
	hud["relay"].text = relay_text
	hud["notice"].text = w(battle.latest) if battle.latest_time > 0 else ""

	var foe: ScrapHostile = battle.active_boss()
	if graph:
		var marker: int = -1
		if (bool(battle.pending_wreck_in.get("active", false)) and not battle.wreck_recovered
				and battle.pending_wreck_in.get("sector", "") == battle.mission.code):
			marker = clampi(int(battle.pending_wreck_in.get("zone", -1)), 0, battle.boss_index())
		hud["minimap"].visible = foe == null
		hud["minimap"].discover(zone, battle.visited_rooms, marker)
		hud["relay"].visible = false
	hud["boss"].visible = foe != null
	hud["boss_bg"].visible = foe != null
	hud["boss_tag"].visible = foe != null
	if foe != null:
		hud["boss"].size.x = maxf(0, floorf(220 * foe.hp / maxf(1.0, foe.max_hp)))
		hud["boss_tag"].text = w(foe.boss_label()) + ("  /  " + w("boss_open") if foe.state == "recover" else "")

	hud["prompt"].text = _compute_prompt(battle, pilot, zone, ko)
	hud["prompt_bg"].visible = not hud["prompt"].text.is_empty()

func _compute_prompt(battle: ScrapBattle, pilot: ScrapPilot, zone: int, ko: bool) -> String:
	var use_b := ScrapControls.badge("interact", game.profile.control_mode, game.pad)
	var stow_b := ScrapControls.badge("stow", game.profile.control_mode, game.pad)
	var fit_b := ScrapControls.badge("fit", game.profile.control_mode, game.pad)
	var suffix := "_pad" if game.pad else "_kb"

	if battle.extraction_ready and battle.near_point(battle.extraction_point(), 42, 48):
		return ("%s 안전 철수 (+보너스 고철)" % use_b) if ko else ("%s SAFE EXTRACT (+BONUS SCRAP)" % use_b)
	if battle.extraction_ready and battle.mission.is_procedural and battle.near_point(battle.descent_point(), 40, 48):
		return ("%s 심층 연속 강하 (수리 + 보상 배율 상승!)" % use_b) if ko else ("%s DEEP DESCENT (REPAIR + LOOT MULT UP!)" % use_b)
	if battle.extraction_mode:
		if battle.mission.is_room_graph:
			var event_prompt: String = battle.room_events.prompt(battle, battle.mission.sectors[zone], use_b, ko)
			if not event_prompt.is_empty():
				return event_prompt
		if battle.near_warp_pylon() >= 0:
			return "%s %s" % [use_b, w("use_warp")]
		if battle.near_emergency_exit() >= 0:
			return ("%s 비상 철수구 탈출 (25 고철 소모)" % use_b) if ko else ("%s EMERGENCY EXTRACT (25 SCRAP)" % use_b)
		if battle.near_welder() >= 0:
			return ("%s 현장 용접 단말기 (가방 파츠 2개 합성·압축)" % use_b) if ko else ("%s FIELD WELDER (FUSE 2 CARGO PARTS)" % use_b)
		if battle.near_wreck_beacon():
			return ("%s 잔해 코어 가방 수납(1칸)   |   %s 잔해 기체 즉시 갈아타기" % [stow_b, fit_b]) if ko else (
				"%s PACK WRECK CORE (1 SLOT)   |   %s RE-BOARD MECH NOW" % [stow_b, fit_b]
			)
	if battle.near_repair():
		return w("repair" + suffix)
	var drop: int = battle.closest_drop()
	if drop >= 0:
		if battle.extraction_mode:
			var it: Dictionary = battle.drops[drop].get("item", {"base_id": battle.drops[drop]["id"], "tier": 1})
			var nm := ScrapLoadoutDB.item_title(it, game.profile.locale)
			var wt := ScrapLoadoutDB.item_weight(it)
			return ("%s (%.0fkg)  |  %s 적재함 회수   %s 현장 장착" % [nm, wt, stow_b, fit_b]) if ko else (
				"%s (%.0fkg)  |  %s STOW   %s FIELD FIT" % [nm, wt, stow_b, fit_b]
			)
		var id: String = battle.drops[drop]["id"]
		return w(id) + "   /   " + w("fit" + suffix) + "     " + w("stow" + suffix)
	if zone == 0 and battle.elapsed < 12:
		return w("controls_pad" if game.pad else "controls_move")
	return ""

func meter(id: String, r: Rect2, shade: Color) -> void:
	hud[id + "_bg"] = bar(r, Color("#283b45"))
	hud[id] = bar(r, shade)

func header(text: String, sub: String) -> void:
	bar(Rect2(24, 25, 280, 1), LINE)
	bar(Rect2(24, 25, 34, 2), ORANGE)
	label(sub, Rect2(25, 29, 500, 20), 9, MUTED, true)
	label(text, Rect2(23, 48, 586, 43), 28, WHITE, true)

func backdrop(show_unit: bool) -> void:
	texture_at(HANGAR, Rect2(0, 0, 640, 360))
	if show_unit:
		var rig := ScrapRig.new()
		var resolved: Dictionary = game.profile.resolved_loadout()
		rig.chassis = ScrapLoadoutDB.build_visual_chassis(resolved, game.profile.selected)
		rig.weapon = rig.chassis.weapon_l if rig.chassis.weapon_l != null else rig.chassis.weapon_r
		rig.position = Vector2(464, 276)
		# Crisp 2x integer pixel scale (fixes 2.42x mixel distortion!)
		rig.scale = Vector2(2.0, 2.0)
		rig.pose = "guard" if rig.weapon.mode == ScrapWeapon.Mode.BLADE else "idle"
		canvas.add_child(rig)
	else:
		bar(Rect2(0, 0, 640, 360), Color(.04, .075, .105, .83))

func focus_named(key: String) -> void:
	var target: Control = focus_targets.get(key)
	if is_instance_valid(target):
		grab_if_active.call_deferred(target)

func grab_if_active(target: Control) -> void:
	if is_instance_valid(target) and target.is_inside_tree():
		target.grab_focus()

func texture_at(texture: Texture2D, r: Rect2, cropped := false) -> TextureRect:
	var control := TextureRect.new()
	control.texture = texture
	control.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	control.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cropped else TextureRect.STRETCH_SCALE
	control.position = r.position
	control.size = r.size
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(control)
	return control

func clock_text(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60 as int, int(seconds) % 60]

func label(text: String, r: Rect2, size: int, shade := WHITE, bold := false, wrap := false) -> Label:
	return place_label(canvas, text, r, size, shade, bold, wrap)

func place_label(parent: Control, text: String, r: Rect2, size: int, shade := WHITE, bold := false, wrap := false) -> Label:
	var line := Label.new()
	# Wrapping needs its final width before Godot calculates a minimum height.
	line.size = r.size
	line.text = text
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color", shade)
	line.add_theme_font_size_override("font_size", size)
	line.add_theme_font_override("font", display_font if bold else regular_font)
	if wrap:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.position = r.position
	parent.add_child(line)
	line.size = r.size
	return line

func bar(r: Rect2, fill: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = r.position
	rect.size = r.size
	rect.color = fill
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(rect)
	return rect

func panel(r: Rect2, fill: Color, edge := Color.TRANSPARENT) -> Panel:
	var box := Panel.new()
	box.position = r.position
	box.size = r.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", style(fill, edge))
	canvas.add_child(box)
	return box

func style(fill: Color, edge: Color, width := 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box

func make_button(text: String, r: Rect2, action: Callable, primary: bool) -> Button:
	var target := Button.new()
	target.text = text
	target.clip_text = true
	target.position = r.position
	target.size = r.size
	target.alignment = HORIZONTAL_ALIGNMENT_LEFT
	target.add_theme_font_override("font", display_font)
	target.add_theme_color_override("font_color", Color("#18212a") if primary else WHITE)
	target.add_theme_color_override("font_hover_color", Color("#111923") if primary else WHITE)
	target.add_theme_color_override("font_pressed_color", Color("#111923") if primary else WHITE)
	target.add_theme_color_override("font_focus_color", Color("#18212a") if primary else WHITE)
	target.add_theme_stylebox_override("normal", style(ORANGE if primary else Color("#1a2b36"), ORANGE if primary else LINE))
	target.add_theme_stylebox_override("hover", style(Color("#ffc68b") if primary else Color("#29434e"), JADE))
	target.add_theme_stylebox_override("pressed", style(Color("#d7945a") if primary else Color("#233742"), JADE))
	target.add_theme_stylebox_override("disabled", style(Color("#16232b"), Color("#354451")))
	var focus_border := style(Color.TRANSPARENT, JADE, 2)
	focus_border.draw_center = false
	target.add_theme_stylebox_override("focus", focus_border)
	target.pressed.connect(func() -> void:
		game.audio.play_effect("ui")
		action.call())
	return target

func button(text: String, r: Rect2, action: Callable, primary := false, id := "", font_size := 0) -> Button:
	var target := make_button(text, r, action, primary)
	canvas.add_child(target)
	if font_size > 0:
		target.add_theme_font_size_override("font_size", font_size)
	target.size = r.size
	if not id.is_empty():
		focus_targets[id] = target
	if first == null and (not text.is_empty() or primary):
		first = target
	return target
