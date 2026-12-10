class_name ScrapHangarUI
extends RefCounted

const RECIPES_PER_PAGE: int = 6
# Short ingredient names keep the result and both inputs visible at native resolution.
const RECIPE_INGREDIENTS := {
	"rivet_arms": ["리벳 절단암", "Rivet Arms"],
	"bulwark_arms": ["벌워크 견갑암", "Bulwark Arms"],
	"bulwark_core": ["벌워크 코어", "Bulwark Core"],
	"sentry_head": ["센트리 헤드", "Sentry Head"],
	"kite_head": ["카이트 레이더", "Kite Radar"],
	"kite_legs": ["카이트 역관절", "Kite Legs"],
	"rivet_legs": ["리벳 각부", "Rivet Legs"],
	"kite_booster": ["카이트 에어로젯", "Kite Jet"],
	"rook_booster": ["ROOK 부스터", "ROOK Jet"],
	"back_rail": ["등부 레일포", "Railcannon"],
	"micro_missile": ["미사일 포드", "Missile Pod"],
}

static func build_hangar(ui: ScrapInterface, game) -> void:
	var ko: bool = game.profile.locale != "en"
	ui.backdrop(false)
	ui.panel(Rect2(8, 8, 624, 344), Color("#0d1721f2"), ui.LINE)
	ui.bar(Rect2(8, 8, 76, 2), ui.ORANGE)

	# Top bar: Title + Vault Scrap + Stash Count + Pending Wreck Alert
	ui.label(ui.w("hangar"), Rect2(18, 12, 130, 24), 18, ui.WHITE, true)
	var scrap_txt := "%s: %d" % [ui.w("scrap_unit"), game.profile.scrap]
	var stash_txt := "STASH %02d/%02d" % [game.profile.stash.size(), game.profile.stash_limit()]
	ui.label("%s   |   %s" % [scrap_txt, stash_txt], Rect2(150, 14, 245, 20), 10, ui.JADE, true)

	if bool(game.profile.pending_wreck.get("active", false)):
		var ws: String = str(game.profile.pending_wreck.get("sector", "SEC-01"))
		var wz: int = int(game.profile.pending_wreck.get("zone", 0)) + 1
		var w_alert := ("[!] %s %d구역 미회수 잔해" % [ws, wz]) if ko else ("[!] WRECK @ %s Z%d" % [ws, wz])
		var wl := ui.label(w_alert, Rect2(396, 14, 226, 20), 9, ui.RED, true)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# 4 Main Hangar Tabs
	var tabs := [
		["assembly", ui.w("tab_assembly")],
		["synth", ui.w("tab_synth")],
		["supply", ui.w("tab_supply")],
		["sortie", ui.w("tab_sortie")],
	]
	for t_i in range(tabs.size()):
		var tid: String = tabs[t_i][0]
		var active_tab: bool = game.hangar_tab == tid
		ui.button(tabs[t_i][1], Rect2(16 + t_i * 153, 39, 147, 25),
			game.set_hangar_tab.bind(tid), active_tab, "tab_" + tid, 10)

	ui.bar(Rect2(16, 68, 608, 1), ui.LINE)

	match game.hangar_tab:
		"synth": _build_synth_tab(ui, game, ko)
		"supply": _build_supply_tab(ui, game, ko)
		"sortie": _build_sortie_tab(ui, game, ko)
		_: _build_assembly_tab(ui, game, ko)

	# Bottom navigation bar
	ui.bar(Rect2(16, 316, 608, 1), ui.LINE)
	ui.button(ui.w("back"), Rect2(16, 322, 56, 24), game.show_title, false, "", 10)
	ui.button(ui.w("settings"), Rect2(78, 322, 68, 24), game.show_settings, false, "", 10)
	ui.button(ui.w("controls_title"), Rect2(152, 322, 72, 24), ui.controls_popup, false, "", 10)
	if not game.hangar_notice.is_empty():
		ui.label(game.hangar_notice, Rect2(232, 318, 256, 32), 8, ui.JADE, true, true)
	if game.hangar_tab != "sortie":
		var go_label: String = "출격 섹터 선택 >>" if ko else "SELECT SECTOR >>"
		ui.button(go_label, Rect2(496, 322, 128, 24), game.quick_deploy_from_hangar, true, "quick_deploy", 10)

static func _build_assembly_tab(ui: ScrapInterface, game, ko: bool) -> void:
	var resolved: Dictionary = game.profile.resolved_loadout()
	var stats: Dictionary = ScrapLoadoutDB.compute_assembly(resolved, game.profile.rook_level(), game.profile.selected)

	# Left column uses a 24-pixel pitch for all ten sockets.
	for i in range(ScrapLoadoutDB.EQUIP_SLOTS.size()):
		var slot_id: String = ScrapLoadoutDB.EQUIP_SLOTS[i]
		var picked: bool = game.active_equip_slot == slot_id
		var item: Dictionary = resolved.get(slot_id, {})
		var part_txt := ""
		if not item.is_empty():
			part_txt = ScrapLoadoutDB.item_title(item, game.profile.locale)
		elif slot_id in ScrapLoadoutDB.FRAME_SLOTS:
			part_txt = "ROOK (" + ui.w("default_tag") + ")"
		elif slot_id == "main_1" and resolved.get("main_2", {}).is_empty():
			part_txt = ui.w(game.profile.selected) + "*"
		else:
			part_txt = "—"
		var row_btn := ui.button("", Rect2(16, 73 + i * 24, 178, 22),
			game.select_equip_slot.bind(slot_id), picked, "slot_" + slot_id, 8)
		row_btn.size = Vector2(178, 22)
		ui.place_label(row_btn, ui.w("slot_" + slot_id), Rect2(6, 1, 54, 20), 8,
			Color("#18212a") if picked else ui.ORANGE, true)
		var name_lbl := ui.place_label(row_btn, part_txt, Rect2(60, 1, 112, 20), 8,
			Color("#111923") if picked else (ui.WHITE if not item.is_empty() else ui.MUTED), not item.is_empty())
		name_lbl.clip_text = true

	# Center Column: Stash Parts matching selected slot
	var cur_slot: String = game.active_equip_slot
	ui.panel(Rect2(200, 74, 242, 236), Color("#111e29"), ui.LINE)
	var hdr := ("[%s] 창고 장착 가능 파츠" % ui.w("slot_" + cur_slot)) if ko else ("[%s] STASH PARTS" % ui.w("slot_" + cur_slot))
	ui.label(hdr, Rect2(208, 77, 172, 18), 9, ui.JADE, true)

	var unequip_txt := "해제" if ko else "Clear"
	var clr_btn := ui.button(unequip_txt, Rect2(380, 77, 56, 20), game.equip_stash_part.bind(cur_slot, ""))
	clr_btn.add_theme_font_size_override("font_size", 8)
	clr_btn.size = Vector2(56, 20)
	clr_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER

	var matching: Array[Dictionary] = []
	for it in game.profile.stash:
		if ScrapLoadoutDB.slot_accepts(cur_slot, it["base_id"]):
			matching.append(it)

	var total_pages := maxi(1, ceili(float(matching.size()) / 4.0))
	game.stash_page = clampi(game.stash_page, 0, total_pages - 1)
	var start_idx: int = game.stash_page * 4
	if matching.is_empty():
		var empty_msg := ("창고에 해당 부위 파츠가 없습니다.\n출격해서 노획하거나 보급소를 이용하세요." if ko
			else "No matching parts in Stash.\nSalvage in sorties or check Supply.")
		ui.label(empty_msg, Rect2(210, 118, 222, 64), 9, ui.MUTED, false, true)
	else:
		for r in range(mini(4, matching.size() - start_idx)):
			var item: Dictionary = matching[start_idx + r]
			var uid: String = item["uid"]
			var eq_here: bool = game.profile.loadout.get(cur_slot, "") == uid
			var eq_else: bool = not eq_here and game.profile.is_uid_equipped(uid)
			var y_pos := 100 + r * 46
			var card := ui.button("", Rect2(206, y_pos, 186, 42), game.equip_stash_part.bind(cur_slot, uid), eq_here)
			var title_col := Color("#111923") if eq_here else ui.WHITE
			var sub_col := Color("#1f2e38") if eq_here else ui.MUTED
			var wt := ScrapLoadoutDB.item_weight(item)
			ui.place_label(card, "%s (%skg)" % [ScrapLoadoutDB.item_title(item, game.profile.locale), String.num(wt)],
				Rect2(7, 2, 172, 18), 9, title_col, true).clip_text = true
			var summary := ScrapLoadoutDB.part_stat_summary(item, game.profile.locale)
			var aff := ScrapLoadoutDB.affix_summary(item, game.profile.locale)
			if not aff.is_empty():
				summary += " · " + aff
			card.tooltip_text = summary
			if eq_here or eq_else:
				card.tooltip_text += "\n" + ("장착 중" if ko else "Equipped")
			ui.place_label(card, summary, Rect2(7, 21, 172, 16), 8, sub_col).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

			var salv_val := ScrapLoadoutDB.item_scrap_value(item)
			var salv_btn := ui.button("+%d" % salv_val, Rect2(395, y_pos + 6, 41, 30), game.salvage_part.bind(uid))
			salv_btn.add_theme_font_size_override("font_size", 8)
			salv_btn.tooltip_text = ("분해 (+%d 고철)" % salv_val) if ko else ("Dismantle (+%d Scrap)" % salv_val)

	if total_pages > 1:
		var prev_b := ui.button("<", Rect2(206, 286, 34, 20), game.step_stash_page.bind(-1))
		prev_b.add_theme_font_size_override("font_size", 9)
		prev_b.size = Vector2(34, 20)
		prev_b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui.label("%d / %d" % [game.stash_page + 1, total_pages], Rect2(242, 286, 52, 20), 9, ui.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var next_b := ui.button(">", Rect2(296, 286, 34, 20), game.step_stash_page.bind(1))
		next_b.add_theme_font_size_override("font_size", 9)
		next_b.size = Vector2(34, 20)
		next_b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rst_txt := "디폴트 초기화" if ko else "Reset ROOK"
	var rst_b := ui.button(rst_txt, Rect2(338, 286, 98, 20), game.reset_loadout_default)
	rst_b.add_theme_font_size_override("font_size", 8)
	rst_b.size = Vector2(98, 20)
	rst_b.alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Right Column: Clipped Mecha Rig Preview + Full Stats
	ui.panel(Rect2(448, 74, 176, 236), Color("#101b24"), ui.LINE)
	var dir_labels: Array = ["우측면", "좌측면"] if ko else ["RIGHT", "LEFT"]
	var left_btn: Button = ui.button("<", Rect2(454, 78, 26, 18), game.rotate_hangar_view.bind(-1), false, "turn_left", 9)
	left_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var caption: Label = ui.label(dir_labels[game.hangar_view_dir], Rect2(482, 78, 108, 18), 9, ui.JADE, true)
	caption.name = "ViewDirection"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right_btn: Button = ui.button(">", Rect2(592, 78, 26, 18), game.rotate_hangar_view.bind(1), false, "turn_right", 9)
	right_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var viewport_clip: Control = Control.new()
	viewport_clip.name = "Turntable"
	viewport_clip.position = Vector2(450, 97)
	viewport_clip.size = Vector2(172, 102)
	viewport_clip.clip_contents = true
	viewport_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.canvas.add_child(viewport_clip)
	var rig: ScrapRig = ScrapRig.new()
	rig.chassis = ScrapLoadoutDB.build_visual_chassis(resolved, game.profile.selected)
	rig.view_dir = game.hangar_view_dir
	rig.position = Vector2(86, 89)
	viewport_clip.add_child(rig)

	var eq_w := float(stats["equipped_weight"])
	var lim_w := float(stats["weight_limit"])
	var ow := eq_w > lim_w + 0.01
	var stat_lines := [
		"HP %d   |   EN %d   |   DEF %d%%" % [int(stats["max_hp"]), int(stats["max_energy"]), roundi(float(stats["armor"]) * 100)],
		("%s %d칸   |   하중 %s/%skg" if ko else "%s %d   |   LOAD %s/%skg") % [
			ui.w("cargo"), int(stats["cargo_slots"]), String.num(eq_w), String.num(lim_w)],
		("센서 %.0f°/%dpx | 공중대시 %d회" if ko else "AIM %.0f°/%dpx | AIR DASH %d") % [
			float(stats["sensor_angle"]), int(stats["sensor_range"]), int(stats["air_dashes"])
		],
	]
	for s_i in range(stat_lines.size()):
		var col := ui.RED if (s_i == 1 and ow) else (ui.JADE if s_i == 0 else ui.MUTED)
		ui.label(stat_lines[s_i], Rect2(455, 201 + s_i * 17, 164, 16), 8, col, s_i == 0)

	# Quick legacy weapon unlock equip bar for backwards compatibility
	var leg_y := 260
	var leg_ids := ["pulse", "blade", "cannon"]
	var starter_names: Array = ["펄스", "블레이드", "캐논"] if ko else ["Pulse", "Blade", "Cannon"]
	for lw_i in range(leg_ids.size()):
		var wid: String = leg_ids[lw_i]
		var avail: bool = game.profile.unlocked.has(wid)
		var b := ui.button(starter_names[lw_i], Rect2(454 + lw_i * 55, leg_y, 52, 20),
			game.equip.bind(wid), game.profile.selected == wid and resolved.get("main_1", {}).is_empty(), wid)
		b.disabled = not avail
		b.add_theme_font_size_override("font_size", 8)
		b.size = Vector2(52, 20)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.label(("기본 주무장 지급" if ko else "Free Starter Gun"), Rect2(455, 282, 160, 16), 8, ui.MUTED)

static func _build_synth_tab(ui: ScrapInterface, game, ko: bool) -> void:
	ui.panel(Rect2(16, 74, 376, 236), Color("#111e29"), ui.LINE)
	ui.panel(Rect2(398, 74, 226, 236), Color("#101b24"), ui.LINE)

	ui.label(("가용 확정 합성 조합 (100% 성공 + 랜덤 특성 부여)" if ko else "Available 100% Deterministic Fusions (+Random Affixes)"),
		Rect2(24, 78, 360, 18), 9, ui.JADE, true)

	# Find all fusible pairs in Stash (deduplicated by signature)
	var pairs: Array[Dictionary] = []
	var seen_sig := {}
	var st: Array[Dictionary] = game.profile.stash
	for i in range(st.size()):
		for j in range(i + 1, st.size()):
			var rec := ScrapLoadoutDB.find_synthesis_match(st[i], st[j])
			if not rec.is_empty():
				var sig := "%s_%d" % [rec["recipe_id"], int(rec["out_tier"])]
				if not seen_sig.has(sig):
					seen_sig[sig] = true
					pairs.append({"a": st[i], "b": st[j], "rec": rec})

	if pairs.is_empty():
		var msg := ("현재 창고에 합성 가능한 파츠 쌍이 없습니다.\n· 등급 합성: 동일 파츠·동일 등급 2개 (최대 Mk.III)\n· 변이 합성: 우측 합성 도감의 두 기체 파츠 보유" if ko
			else "No fusible pairs in Stash right now.\n· Tier Up: 2 identical parts (up to Mk.III)\n· Hybrid: Collect cross-frame pairs shown on the right.")
		ui.label(msg, Rect2(26, 112, 354, 88), 9, ui.MUTED, false, true)
	else:
		var pages := ceili(pairs.size() / 4.0)
		ui.synth_page = clampi(ui.synth_page, 0, pages - 1)
		var start := ui.synth_page * 4
		for idx in range(mini(4, pairs.size() - start)):
			var p: Dictionary = pairs[start + idx]
			var rec: Dictionary = p["rec"]
			var cost := int(rec["scrap_cost"])
			var can_afford: bool = game.profile.scrap >= cost
			var out_dummy := {"base_id": rec["out_base"], "tier": rec["out_tier"], "affixes": []}
			var kind_tag := ("변이" if ko else "HYBRID") if rec["kind"] == "hybrid" else ("강화" if ko else "TIER")
			var result_name := ScrapLoadoutDB.item_title(out_dummy, game.profile.locale)
			var ingredients := "%s + %s" % [ScrapLoadoutDB.item_title(p["a"], game.profile.locale),
				ScrapLoadoutDB.item_title(p["b"], game.profile.locale)]
			var y := 102 + idx * 48
			var btn := ui.button("", Rect2(22, y, 362, 43),
				game.run_synthesis.bind(p["a"]["uid"], p["b"]["uid"]), rec["kind"] == "hybrid" and can_afford)
			btn.disabled = not can_afford
			var active: bool = rec["kind"] == "hybrid" and can_afford
			ui.place_label(btn, "[%s] %s" % [kind_tag, result_name], Rect2(8, 3, 196, 18), 8,
				Color("#111923") if active else ui.WHITE, true)
			var sub := ("%d %s · 특성 +%d" if ko else "%d %s · AFFIX +%d") % [
				cost, ui.w("scrap_unit"), int(rec["affix_count"])
			]
			var price := ui.place_label(btn, sub, Rect2(206, 3, 148, 18), 8,
				Color("#1c2b35") if active else (ui.JADE if can_afford else ui.RED))
			price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			ui.place_label(btn, ingredients, Rect2(8, 22, 346, 16), 8, Color("#1c2b35") if active else ui.MUTED)
		if pages > 1:
			for delta_page in [-1, 1]:
				var page: int = ui.synth_page + delta_page
				var rect := Rect2(248 if delta_page < 0 else 350, 290, 34, 18)
				var change := func() -> void:
					ui.synth_page = page
					ui.build("hangar")
				var arrow := ui.button("<" if delta_page < 0 else ">", rect, change)
				arrow.disabled = page < 0 or page >= pages
				arrow.add_theme_font_size_override("font_size", 8)
				arrow.size = rect.size
				arrow.alignment = HORIZONTAL_ALIGNMENT_CENTER
			var counter := ui.label("%d / %d" % [ui.synth_page + 1, pages], Rect2(282, 290, 68, 18), 8, ui.MUTED)
			counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Right panel: Permanent Hybrid Recipe Compendium
	var disc_count := 0
	for recipe in ScrapLoadoutDB.HYBRID_RECIPES:
		if game.profile.discovered_recipes.has(recipe["id"]):
			disc_count += 1
	var comp_hdr := ("합성 레시피 도감 (%d 기록)" % disc_count) if ko else ("Recipe Compendium (%d Found)" % disc_count)
	ui.label(comp_hdr, Rect2(406, 78, 210, 18), 9, ui.ORANGE, true)
	var recipe_count: int = ScrapLoadoutDB.HYBRID_RECIPES.size()
	var page_count: int = ceili(float(recipe_count) / RECIPES_PER_PAGE)
	var page: int = clampi(game.recipe_page, 0, page_count - 1)
	var first_recipe: int = page * RECIPES_PER_PAGE
	for r_i: int in range(first_recipe, mini(first_recipe + RECIPES_PER_PAGE, recipe_count)):
		var hr: Dictionary = ScrapLoadoutDB.HYBRID_RECIPES[r_i]
		var known_rec: bool = game.profile.discovered_recipes.has(hr["id"])
		var out_name := ScrapLoadoutDB.base_title(hr["out"], game.profile.locale) if known_rec else "???"
		var materials: Array[String] = []
		var full_names: Array[String] = []
		for id in [hr["a"], hr["b"]]:
			var name := ScrapLoadoutDB.base_title(id, game.profile.locale)
			full_names.append(name)
			materials.append(RECIPE_INGREDIENTS[id][0 if ko else 1] if RECIPE_INGREDIENTS.has(id) else name)
		var y: int = 99 + (r_i - first_recipe) * 31
		var source: Label = ui.label(" + ".join(materials), Rect2(406, y, 210, 15), 9, ui.WHITE)
		source.tooltip_text = " + ".join(full_names)
		source.mouse_filter = Control.MOUSE_FILTER_PASS
		ui.label("→ " + out_name, Rect2(412, y + 15, 204, 14), 8, ui.JADE if known_rec else ui.MUTED)
	for delta_page: int in [-1, 1]:
		var previous: bool = delta_page < 0
		var target: int = page + delta_page
		var arrow: Button = ui.button("<" if previous else ">", Rect2(406 if previous else 586, 287, 30, 19),
			game.set_recipe_page.bind(target), false, "recipes_prev" if previous else "recipes_next", 9)
		arrow.alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.disabled = target < 0 or target >= page_count
	var indicator: Label = ui.label("%d / %d" % [page + 1, page_count], Rect2(437, 287, 148, 19), 9, ui.JADE, true)
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func _build_supply_tab(ui: ScrapInterface, game, ko: bool) -> void:
	# Left: Rotating Black-Market Supply (limited stock per sortie)
	ui.panel(Rect2(16, 74, 300, 236), Color("#111e29"), ui.LINE)
	ui.label(("암시장 로테이션 보급소 (출격 시 갱신)" if ko else "Rotating Supply Post (Refreshes on Sortie)"),
		Rect2(24, 78, 284, 18), 9, ui.ORANGE, true)

	for i in range(game.profile.shop_stock.size()):
		var offer: Dictionary = game.profile.shop_stock[i]
		var base_id := str(offer["base_id"])
		var price := int(offer["price"])
		var sold := bool(offer.get("sold", false))
		var can_buy: bool = not sold and game.profile.scrap >= price and game.profile.stash.size() < game.profile.stash_limit()
		var y := 104 + i * 48
		var b := ui.button("", Rect2(24, y, 284, 42), game.buy_supply_offer.bind(i), false)
		b.disabled = not can_buy
		var st_type: String = ScrapLoadoutDB.part_def(base_id)["slot_type"]
		ui.place_label(b, "%s  [%s]" % [ScrapLoadoutDB.base_title(base_id, game.profile.locale), st_type.to_upper()],
			Rect2(8, 3, 200, 18), 9, ui.MUTED if sold else ui.WHITE, true).clip_text = true
		var price_txt := ("품절" if ko else "SOLD") if sold else ("%d %s" % [price, ui.w("scrap_unit")])
		var pl := ui.place_label(b, price_txt, Rect2(204, 3, 72, 18), 9,
			ui.MUTED if sold else (ui.JADE if can_buy else ui.RED), true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var wt := float(ScrapLoadoutDB.part_def(base_id).get("weight", 6.0))
		var summary := "Mk.I · %.0fkg · %s" % [wt, ScrapLoadoutDB.part_stat_summary(base_id, game.profile.locale)]
		ui.place_label(b, summary, Rect2(8, 22, 268, 15), 8, ui.MUTED)

	# Right: Permanent Hangar Facility Upgrades (never lost on double death!)
	ui.panel(Rect2(324, 74, 300, 236), Color("#101b24"), ui.LINE)
	ui.label(("격납고 영구 시설 강화 (사망 시에도 영구 보존)" if ko else "Permanent Bay Upgrades (Kept Forever)"),
		Rect2(332, 78, 284, 18), 9, ui.JADE, true)

	var upg_defs := [
		["stash_lv", "창고 슬롯 확장 (+8칸/Lv)" if ko else "Stash Expansion (+8/Lv)",
			("현재 최대 %d칸" % game.profile.stash_limit()) if ko else ("Max %d slots" % game.profile.stash_limit())],
		["repair_lv", "현장 수리대 출력 (+20 HP/Lv)" if ko else "Field Repair Output (+20 HP/Lv)",
			("수리당 +%d HP" % int(game.profile.repair_bonus_hp())) if ko else ("+%d HP per station" % int(game.profile.repair_bonus_hp()))],
		["rook_lv", "디폴트 ROOK 프레임 개량 (+8%/Lv)" if ko else "Default ROOK Frame (+8%/Lv)",
			("기본 파츠 스탯 +%d%%" % (game.profile.rook_level() * 8)) if ko else ("Default stats +%d%%" % (game.profile.rook_level() * 8))],
	]
	for u_i in range(upg_defs.size()):
		var key: String = upg_defs[u_i][0]
		var lv := int(game.profile.upgrades.get(key, 0))
		var cost: int = game.profile.upgrade_cost(key)
		var can_up: bool = cost > 0 and game.profile.scrap >= cost
		var y := 106 + u_i * 64
		var ub := ui.button("", Rect2(332, y, 284, 54), game.upgrade_facility.bind(key), can_up)
		ub.disabled = not can_up
		ui.place_label(ub, "%s  [Lv.%d/3]" % [upg_defs[u_i][1], lv], Rect2(8, 5, 268, 18), 9,
			Color("#111923") if can_up else ui.WHITE, true)
		var cost_str := ("MAX" if cost < 0 else ("%d %s" % [cost, ui.w("scrap_unit")]))
		ui.place_label(ub, "%s   |   %s" % [upg_defs[u_i][2], cost_str], Rect2(8, 27, 268, 18), 8,
			Color("#1c2b35") if can_up else ui.MUTED)

static func _build_sortie_tab(ui: ScrapInterface, game, ko: bool) -> void:
	var active_code: String = game.operation_sector
	for code: String in ScrapProfile.INITIAL_CLEARS:
		var index: int = code.right(2).to_int()
		var key: String = "proc_sec%d" % index
		var open: bool = game.profile.unlocked_sectors.has(code)
		var selected: bool = code == active_code
		var row: Button = ui.button("", Rect2(16, 76 + (index - 1) * 36, 282, 32),
			game.select_operation.bind(code), selected, "select_sector_" + code, 10)
		var ink: Color = Color("#18212a") if selected else ui.WHITE
		ui.place_label(row, code, Rect2(8, 2, 46, 28), 9, ink if selected else ui.JADE, true)
		var title: String = ui.w(key).trim_prefix(code + " ")
		ui.place_label(row, title, Rect2(58, 2, 172, 28), 9, ink, true)
		var status: String = ("개방" if ko else "OPEN") if open else ("잠김" if ko else "LOCKED")
		var status_color: Color = ink if selected else ui.MUTED
		if game.profile.pending_wreck.get("active", false) and game.profile.pending_wreck.get("sector") == code:
			status = "잔해" if ko else "WRECK"
			status_color = Color("#742611") if selected else ui.RED
		var tag: Label = ui.place_label(row, status, Rect2(231, 2, 43, 28), 8, status_color)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if selected:
			var deploy_text: String = ui.w("deploy_sortie") if open else ui.w("sector_lock") % ("SEC-%02d" % (index - 1))
			_draw_sector_card(ui, game, ko, code, Rect2(306, 76, 318, 178),
				ui.w(key), ui.w(key + "_desc"), open, deploy_text)

	# Bottom Secondary Strip: Classic Fixed Missions (FDY-01 & VIA-02)
	ui.panel(Rect2(16, 262, 608, 46), Color("#101b24"), ui.LINE)
	var cls_txt := ("클래식 고정 맵 작전 (설계도 모드)  |  FDY-01 클리어 %d회 · 최고 %s" % [
		game.profile.clears, ui.clock_text(game.profile.best) if game.profile.best > 0 else "--:--"
	]) if ko else ("Classic Fixed Missions  |  FDY-01 Clears %d · Best %s" % [
		game.profile.clears, ui.clock_text(game.profile.best) if game.profile.best > 0 else "--:--"
	])
	ui.label(cls_txt, Rect2(26, 273, 330, 24), 9, ui.MUTED, true)
	ui.button(ui.w("deploy"), Rect2(364, 270, 118, 30), game.launch).add_theme_font_size_override("font_size", 9)
	ui.button("VIA-02", Rect2(490, 270, 124, 30), game.launch_viaduct).add_theme_font_size_override("font_size", 9)

static func _draw_sector_card(ui: ScrapInterface, game, ko: bool, code: String, r: Rect2,
		title: String, desc: String, open: bool, deploy_text: String) -> void:
	ui.panel(r, Color("#111e29"), ui.ORANGE if open else ui.LINE)
	ui.label(title, Rect2(r.position.x + 10, r.position.y + 10, r.size.x - 20, 22), 10,
		ui.WHITE if open else ui.MUTED, true)
	ui.label(desc, Rect2(r.position.x + 10, r.position.y + 36, r.size.x - 20, 46), 8, ui.MUTED, false, true)

	var c_cnt := int(game.profile.sector_clears.get(code, 0))
	var b_time := float(game.profile.sector_best.get(code, 0.0))
	var rec_str := ("클리어 %d회  ·  최고 기록 %s" % [c_cnt, ui.clock_text(b_time) if b_time > 0 else "--:--"]) if ko else (
		"Clears: %d  ·  Best: %s" % [c_cnt, ui.clock_text(b_time) if b_time > 0 else "--:--"]
	)
	ui.label(rec_str, Rect2(r.position.x + 10, r.position.y + 88, r.size.x - 20, 18), 8, ui.JADE, true)

	if bool(game.profile.pending_wreck.get("active", false)) and str(game.profile.pending_wreck.get("sector", "")) == code:
		var wz := int(game.profile.pending_wreck.get("zone", 0)) + 1
		var w_str := ("%d구역 · 내 기체 잔해" % wz) if ko else ("WRECK BEACON · ZONE %d" % wz)
		ui.label(w_str, Rect2(r.position.x + 10, r.position.y + 109, r.size.x - 20, 18), 8, ui.RED, true)

	var rect := Rect2(r.position.x + 10, r.position.y + 138, r.size.x - 20, 30)
	var btn := ui.button(deploy_text, rect,
		game.launch_sortie.bind(code), open, "deploy_" + code)
	btn.disabled = not open
	btn.add_theme_font_size_override("font_size", 9)
	btn.size = rect.size
