class_name ScrapProfile
extends RefCounted

var path := "user://pilot.cfg"
var unlocked: Array[String] = ["pulse"]
var selected := "pulse"
var clears := 0
var best := 0.0
var master := 0.90
var music := 0.62
var effects := 0.76
var locale := "ko"
var shake := true
var control_mode := "kb_mouse"
var window_mode := 0

# Extraction / Stash / Synthesis / Soulslike Wreckage state
var scrap := 60
var next_uid := 1
var stash: Array[Dictionary] = []
var loadout: Dictionary = {
	"head": "", "core": "", "arms_l": "", "arms_r": "", "legs": "", "booster": "",
	"main_1": "", "main_2": "", "dorsal_1": "", "dorsal_2": "",
}
var pending_wreck: Dictionary = {}
var discovered_recipes: Array[String] = []
var seen_parts: Array[String] = ["pulse", "rook_head", "rook_core", "rook_arms", "rook_legs", "rook_booster"]
var shop_stock: Array[Dictionary] = []
var upgrades: Dictionary = {"stash_lv": 0, "repair_lv": 0, "rook_lv": 0}
var unlocked_sectors: Array[String] = ["SEC-01"]
const NEXT_SECTOR: Dictionary = {"SEC-01": "SEC-02", "SEC-02": "SEC-03", "SEC-03": "SEC-04", "SEC-04": "SEC-05"}
const INITIAL_CLEARS: Dictionary = {"SEC-01": 0, "SEC-02": 0, "SEC-03": 0, "SEC-04": 0, "SEC-05": 0}
const INITIAL_BEST: Dictionary = {"SEC-01": 0.0, "SEC-02": 0.0, "SEC-03": 0.0, "SEC-04": 0.0, "SEC-05": 0.0}
var sector_clears: Dictionary = INITIAL_CLEARS.duplicate()
var sector_best: Dictionary = INITIAL_BEST.duplicate()
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()
	ensure_shop_initialized()

func stash_limit() -> int:
	return 24 + int(upgrades.get("stash_lv", 0)) * 8

func repair_bonus_hp() -> float:
	return 46.0 + float(upgrades.get("repair_lv", 0)) * 20.0

func rook_level() -> int:
	return int(upgrades.get("rook_lv", 0))

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var known: Array[String] = ["pulse"]
	var stored: Variant = file.get_value("pilot", "unlocked", [])
	if stored is Array:
		for id in stored:
			if id is String and ScrapCatalog.WEAPONS.has(id) and not known.has(id):
				known.append(id)
	unlocked = known
	var equipped := str(file.get_value("pilot", "selected", "pulse"))
	selected = equipped if known.has(equipped) else "pulse"
	clears = maxi(0, int(file.get_value("pilot", "clears", 0)))
	best = maxf(0.0, float(file.get_value("pilot", "best", 0.0)))

	master = clampf(float(file.get_value("settings", "master", master)), 0.0, 1.0)
	music = clampf(float(file.get_value("settings", "music", music)), 0.0, 1.0)
	effects = clampf(float(file.get_value("settings", "effects", effects)), 0.0, 1.0)
	locale = "en" if file.get_value("settings", "locale", locale) == "en" else "ko"
	shake = bool(file.get_value("settings", "shake", shake))
	control_mode = "kb_only" if str(file.get_value("settings", "control_mode", control_mode)) == "kb_only" else "kb_mouse"
	window_mode = clampi(int(file.get_value("settings", "window_mode", window_mode)), 0, 2)

	scrap = maxi(0, int(file.get_value("hangar", "scrap", scrap)))
	next_uid = maxi(1, int(file.get_value("hangar", "next_uid", next_uid)))
	stash.clear()
	var raw_stash: Variant = file.get_value("hangar", "stash", [])
	if raw_stash is Array:
		for entry in raw_stash:
			if entry is Dictionary and ScrapLoadoutDB.has_part(str(entry.get("base_id", ""))):
				stash.append(ScrapLoadoutDB.make_item(
					str(entry.get("uid", alloc_uid())),
					str(entry.get("base_id", "pulse")),
					int(entry.get("tier", 1)),
					entry.get("affixes", [])
				))
	var raw_loadout: Variant = file.get_value("hangar", "loadout", {})
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		var uid := str(raw_loadout.get(slot, "")) if raw_loadout is Dictionary else ""
		if slot == "arms_l" and uid.is_empty() and raw_loadout is Dictionary:
			uid = str(raw_loadout.get("arms", ""))
		var item: Dictionary = get_stash_item(uid)
		loadout[slot] = uid if not item.is_empty() and ScrapLoadoutDB.slot_accepts(slot, item["base_id"]) else ""

	var raw_wreck: Variant = file.get_value("wreck", "pending", {})
	pending_wreck = raw_wreck.duplicate(true) if raw_wreck is Dictionary else {}
	for part: Variant in pending_wreck.get("parts", []):
		if part is Dictionary and part.get("equip_slot") == "arms":
			part["equip_slot"] = "arms_l"

	discovered_recipes.clear()
	var raw_rec: Variant = file.get_value("meta", "recipes", [])
	if raw_rec is Array:
		for r in raw_rec:
			if r is String and not discovered_recipes.has(r):
				discovered_recipes.append(r)

	var raw_seen: Variant = file.get_value("meta", "seen_parts", seen_parts)
	if raw_seen is Array:
		for pid in raw_seen:
			if pid is String and ScrapLoadoutDB.has_part(pid) and not seen_parts.has(pid):
				seen_parts.append(pid)

	var raw_upg: Variant = file.get_value("meta", "upgrades", upgrades)
	if raw_upg is Dictionary:
		for k in ["stash_lv", "repair_lv", "rook_lv"]:
			upgrades[k] = clampi(int(raw_upg.get(k, 0)), 0, 3)

	var raw_sec: Variant = file.get_value("meta", "unlocked_sectors", unlocked_sectors)
	unlocked_sectors = ["SEC-01"]
	if raw_sec is Array:
		for sc in raw_sec:
			if sc is String and not unlocked_sectors.has(sc):
				unlocked_sectors.append(sc)
	var raw_sclears: Variant = file.get_value("meta", "sector_clears", {})
	sector_clears = INITIAL_CLEARS.duplicate()
	if raw_sclears is Dictionary:
		sector_clears.merge(raw_sclears, true)
	for code in NEXT_SECTOR:
		if int(sector_clears[code]) > 0:
			unlock_from_clear(code)
	var raw_sbest: Variant = file.get_value("meta", "sector_best", {})
	sector_best = INITIAL_BEST.duplicate()
	if raw_sbest is Dictionary:
		sector_best.merge(raw_sbest, true)

	var raw_shop: Variant = file.get_value("meta", "shop_stock", [])
	if raw_shop is Array and not raw_shop.is_empty():
		shop_stock.clear()
		for s in raw_shop:
			if s is Dictionary:
				shop_stock.append(s.duplicate())
	ensure_shop_initialized()

func alloc_uid() -> String:
	var id := "p_%d" % next_uid
	next_uid += 1
	return id

func find_stash_index(uid: String) -> int:
	if uid.is_empty():
		return -1
	for i in range(stash.size()):
		if stash[i].get("uid", "") == uid:
			return i
	return -1

func get_stash_item(uid: String) -> Dictionary:
	var idx := find_stash_index(uid)
	return stash[idx] if idx >= 0 else {}

func is_uid_equipped(uid: String) -> bool:
	if uid.is_empty():
		return false
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		if loadout.get(slot, "") == uid:
			return true
	return false

func equipped_slot_of(uid: String) -> String:
	if uid.is_empty():
		return ""
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		if loadout.get(slot, "") == uid:
			return slot
	return ""

func resolved_loadout() -> Dictionary:
	var out := {}
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		var uid: String = loadout.get(slot, "")
		out[slot] = get_stash_item(uid).duplicate(true) if not uid.is_empty() else {}
	return out

func has_any_custom_equipped() -> bool:
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		if find_stash_index(loadout.get(slot, "")) >= 0:
			return true
	return false

func add_part_to_stash(base_id: String, tier := 1, affixes: Array = []) -> Dictionary:
	if not ScrapLoadoutDB.has_part(base_id):
		return {}
	mark_seen(base_id)
	var item := ScrapLoadoutDB.make_item(alloc_uid(), base_id, tier, affixes)
	if stash.size() < stash_limit():
		stash.append(item)
	else:
		scrap += ScrapLoadoutDB.item_scrap_value(item)
	return item

func add_existing_item_to_stash(item_data: Dictionary) -> Dictionary:
	var base_id := str(item_data.get("base_id", ""))
	if not ScrapLoadoutDB.has_part(base_id):
		return {}
	mark_seen(base_id)
	var item := ScrapLoadoutDB.make_item(alloc_uid(), base_id, int(item_data.get("tier", 1)), item_data.get("affixes", []))
	if stash.size() < stash_limit():
		stash.append(item)
	else:
		scrap += ScrapLoadoutDB.item_scrap_value(item)
		return {}
	return item

func mark_seen(base_id: String) -> void:
	if ScrapLoadoutDB.has_part(base_id) and not seen_parts.has(base_id):
		if not bool(ScrapLoadoutDB.part_def(base_id).get("hybrid", false)):
			seen_parts.append(base_id)
	if ScrapCatalog.WEAPONS.has(base_id) and not unlocked.has(base_id):
		unlocked.append(base_id)

func equip_slot_uid(slot: String, uid: String) -> bool:
	if not ScrapLoadoutDB.EQUIP_SLOTS.has(slot):
		return false
	if uid.is_empty():
		loadout[slot] = ""
		sync_legacy_selected()
		save()
		return true
	var item := get_stash_item(uid)
	if item.is_empty() or not ScrapLoadoutDB.slot_accepts(slot, item["base_id"]):
		return false
	# Unequip from any other slot first (e.g. moving weapon from main_1 to main_2)
	for other in ScrapLoadoutDB.EQUIP_SLOTS:
		if loadout.get(other, "") == uid:
			loadout[other] = ""
	loadout[slot] = uid
	sync_legacy_selected()
	save()
	return true

func reset_to_default_rook() -> void:
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		loadout[slot] = ""
	selected = "pulse"
	save()

func sync_legacy_selected() -> void:
	var m1 := get_stash_item(loadout.get("main_1", ""))
	if not m1.is_empty() and ScrapCatalog.WEAPONS.has(m1["base_id"]):
		selected = m1["base_id"]

func salvage_stash_uid(uid: String) -> int:
	var idx := find_stash_index(uid)
	if idx < 0:
		return 0
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		if loadout.get(slot, "") == uid:
			loadout[slot] = ""
	var gained := ScrapLoadoutDB.item_scrap_value(stash[idx])
	stash.remove_at(idx)
	scrap += gained
	sync_legacy_selected()
	save()
	return gained

func synthesize_stash_items(uid_a: String, uid_b: String) -> Dictionary:
	var item_a := get_stash_item(uid_a)
	var item_b := get_stash_item(uid_b)
	var recipe := ScrapLoadoutDB.find_synthesis_match(item_a, item_b)
	if recipe.is_empty():
		return {}
	var cost := int(recipe["scrap_cost"])
	if scrap < cost:
		return {}
	scrap -= cost
	var slot_to_rebind := equipped_slot_of(uid_a)
	if slot_to_rebind.is_empty():
		slot_to_rebind = equipped_slot_of(uid_b)
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		if loadout.get(slot, "") in [uid_a, uid_b]:
			loadout[slot] = ""
	var idx_a := find_stash_index(uid_a)
	if idx_a >= 0:
		stash.remove_at(idx_a)
	var idx_b := find_stash_index(uid_b)
	if idx_b >= 0:
		stash.remove_at(idx_b)
	var affixes := ScrapLoadoutDB.roll_affixes(rng, int(recipe["affix_count"]))
	var created := ScrapLoadoutDB.make_item(alloc_uid(), recipe["out_base"], int(recipe["out_tier"]), affixes)
	stash.append(created)
	mark_seen(recipe["out_base"])
	var rec_id: String = recipe["recipe_id"]
	if not discovered_recipes.has(rec_id):
		discovered_recipes.append(rec_id)
	if not slot_to_rebind.is_empty() and ScrapLoadoutDB.slot_accepts(slot_to_rebind, created["base_id"]):
		loadout[slot_to_rebind] = created["uid"]
	sync_legacy_selected()
	save()
	return created

# Soulslike Death Rule:
# 1. Any unrecovered previous wreck is permanently lost (2연속 사망 시 이전 잔해 소멸).
# 2. Equipped non-default 10-slot parts are stripped from stash/loadout and recorded at death zone.
func record_sortie_death(sector_code: String, zone_index: int, active_loadout_override: Dictionary = {}) -> Dictionary:
	var previous_lost := bool(pending_wreck.get("active", false))
	pending_wreck = {}
	var lost_parts: Array[Dictionary] = []
	var tier_sum := 0

	# Strip items that were taken from Stash into this sortie
	var source := active_loadout_override if not active_loadout_override.is_empty() else resolved_loadout()
	var stripped_uids: Array[String] = []
	for slot in ScrapLoadoutDB.EQUIP_SLOTS:
		var uid: String = loadout.get(slot, "")
		if not uid.is_empty() and not stripped_uids.has(uid):
			stripped_uids.append(uid)
		loadout[slot] = ""
		var item: Dictionary = source.get(slot, {})
		if not item.is_empty():
			var copy := item.duplicate(true)
			copy["equip_slot"] = slot
			lost_parts.append(copy)
			tier_sum += int(copy.get("tier", 1))
	for uid in stripped_uids:
		var idx := find_stash_index(uid)
		if idx >= 0:
			stash.remove_at(idx)

	selected = "pulse"
	if not lost_parts.is_empty():
		pending_wreck = {
			"active": true,
			"sector": sector_code,
			"zone": maxi(0, zone_index),
			"parts": lost_parts,
			"tier_sum": tier_sum,
		}
	refresh_shop()
	save()
	return {"previous_lost": previous_lost, "wreck_created": not lost_parts.is_empty(), "parts_count": lost_parts.size()}

func extract_sortie(cargo_items: Array, earned_scrap: int, sector_code: String, duration: float,
		wreck_recovered: bool, final_equipped: Dictionary = {}, cleared_sector: bool = true) -> Dictionary:
	# A field welder or emergency airlock may draw on the vault after the carried scrap runs out.
	scrap = maxi(0, scrap + earned_scrap)
	var added: Array[Dictionary] = []

	var deployed: Dictionary = {}
	var returned: Dictionary = {}
	if not final_equipped.is_empty():
		# Deployed parts stayed in the saved stash during the sortie. Remove those
		# provisional entries, then bank only the items actually brought home.
		for slot: String in ScrapLoadoutDB.EQUIP_SLOTS:
			var uid: String = loadout.get(slot, "")
			var index: int = find_stash_index(uid)
			if index >= 0:
				deployed[uid] = stash[index]
				stash.remove_at(index)
			loadout[slot] = ""
		# Reserve space for surviving owned equipment before accepting loot.
		for owned: bool in [true, false]:
			for slot: String in ScrapLoadoutDB.EQUIP_SLOTS:
				var item: Dictionary = final_equipped.get(slot, {})
				if owned != deployed.has(item.get("uid", "")) or not ScrapLoadoutDB.slot_accepts(slot, item.get("base_id", "")):
					continue
				var stored: Dictionary = bank_return(item, deployed, returned, added)
				loadout[slot] = stored.get("uid", "")

	var packed_wreck: bool = false
	for item: Dictionary in cargo_items:
		if item.get("base_id") == "wreck_core":
			packed_wreck = true
		else:
			bank_return(item, deployed, returned, added)
	if wreck_recovered and bool(pending_wreck.get("active", false)):
		# Reboarded salvage already traveled on the frame or in cargo. Only
		# a packed wreck still needs its individual parts unpacked here.
		if packed_wreck or final_equipped.is_empty():
			for part: Dictionary in pending_wreck.get("parts", []):
				bank_return(part, deployed, returned, added)
		pending_wreck = {}

	if cleared_sector:
		record_sector_clear(sector_code, duration)
	refresh_shop()
	sync_legacy_selected()
	save()
	return {"added": added, "scrap_gained": earned_scrap}

func bank_return(item: Dictionary, deployed: Dictionary, returned: Dictionary, added: Array[Dictionary]) -> Dictionary:
	var uid: String = str(item.get("uid", ""))
	if not uid.is_empty():
		if returned.has(uid):
			return {}
		returned[uid] = true
		var docked: Dictionary = get_stash_item(uid)
		if not docked.is_empty():
			return docked
	if deployed.has(uid):
		var previous: Dictionary = deployed[uid]
		if stash.size() >= stash_limit():
			scrap += ScrapLoadoutDB.item_scrap_value(previous)
			return {}
		stash.append(previous)
		return previous
	var stored: Dictionary = add_existing_item_to_stash(item)
	if not stored.is_empty():
		added.append(stored)
	return stored

func record_sector_clear(sector_code: String, duration: float) -> void:
	sector_clears[sector_code] = int(sector_clears.get(sector_code, 0)) + 1
	var prev_best := float(sector_best.get(sector_code, 0.0))
	if prev_best <= 0.0 or duration < prev_best:
		sector_best[sector_code] = duration
	unlock_from_clear(sector_code)

func unlock_from_clear(sector_code: String) -> void:
	# Older pilots could reach SEC-02 by descent before unlocking it in the hangar.
	if INITIAL_CLEARS.has(sector_code) and not unlocked_sectors.has(sector_code):
		unlocked_sectors.append(sector_code)
	var next: String = NEXT_SECTOR.get(sector_code, "")
	if not next.is_empty() and not unlocked_sectors.has(next):
		unlocked_sectors.append(next)

func ensure_shop_initialized() -> void:
	if shop_stock.is_empty():
		refresh_shop()

func refresh_shop() -> void:
	shop_stock.clear()
	var pool: Array[String] = ["pulse", "blade", "cannon", "micro_missile", "rook_core", "rook_legs", "rook_booster"]
	for pid in seen_parts:
		if not pool.has(pid) and not bool(ScrapLoadoutDB.part_def(pid).get("hybrid", false)):
			pool.append(pid)
	var chosen: Array[String] = []
	var guard := 0
	while chosen.size() < mini(4, pool.size()) and guard < 40:
		guard += 1
		var candidate: String = pool[rng.randi_range(0, pool.size() - 1)]
		if not chosen.has(candidate):
			chosen.append(candidate)
	for base_id in chosen:
		shop_stock.append({
			"base_id": base_id,
			"price": ScrapLoadoutDB.shop_price(base_id),
			"sold": false,
		})

func buy_shop_item(index: int) -> Dictionary:
	if index < 0 or index >= shop_stock.size():
		return {}
	var offer: Dictionary = shop_stock[index]
	if bool(offer.get("sold", false)) or stash.size() >= stash_limit():
		return {}
	var price := int(offer.get("price", 35))
	if scrap < price:
		return {}
	scrap -= price
	offer["sold"] = true
	var item := add_part_to_stash(str(offer["base_id"]), 1, [])
	save()
	return item

func upgrade_cost(key: String) -> int:
	var lv := int(upgrades.get(key, 0))
	if lv >= 3:
		return -1
	return [55, 110, 185][lv]

func buy_upgrade(key: String) -> bool:
	if not upgrades.has(key):
		return false
	var cost := upgrade_cost(key)
	if cost < 0 or scrap < cost:
		return false
	scrap -= cost
	upgrades[key] = int(upgrades[key]) + 1
	save()
	return true

# Legacy API compatibility (preserves existing tests/run.gd, tests/sortie.gd, tests/sector_02.gd)
func equip(id: String) -> void:
	if unlocked.has(id):
		selected = id
		save()

func complete(cargo: Array[String], duration: float, record_foundry := true) -> Array[String]:
	var new_parts: Array[String] = []
	for id in cargo:
		if ScrapCatalog.WEAPONS.has(id) and not unlocked.has(id):
			unlocked.append(id)
			new_parts.append(id)
		if ScrapLoadoutDB.has_part(id):
			add_part_to_stash(id, 1, [])
	scrap += 30 if record_foundry else 20
	if record_foundry:
		clears += 1
		if best <= 0 or duration < best:
			best = duration
	refresh_shop()
	return new_parts

func save() -> Error:
	var file := ConfigFile.new()
	file.set_value("pilot", "unlocked", unlocked)
	file.set_value("pilot", "selected", selected)
	file.set_value("pilot", "clears", clears)
	file.set_value("pilot", "best", best)
	file.set_value("settings", "master", master)
	file.set_value("settings", "music", music)
	file.set_value("settings", "effects", effects)
	file.set_value("settings", "locale", locale)
	file.set_value("settings", "shake", shake)
	file.set_value("settings", "control_mode", control_mode)
	file.set_value("settings", "window_mode", window_mode)
	file.set_value("hangar", "scrap", scrap)
	file.set_value("hangar", "next_uid", next_uid)
	file.set_value("hangar", "stash", stash)
	file.set_value("hangar", "loadout", loadout)
	file.set_value("wreck", "pending", pending_wreck)
	file.set_value("meta", "recipes", discovered_recipes)
	file.set_value("meta", "seen_parts", seen_parts)
	file.set_value("meta", "upgrades", upgrades)
	file.set_value("meta", "unlocked_sectors", unlocked_sectors)
	file.set_value("meta", "sector_clears", sector_clears)
	file.set_value("meta", "sector_best", sector_best)
	file.set_value("meta", "shop_stock", shop_stock)
	var temporary := path + ".tmp"
	var error := file.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
	if error != OK:
		push_error("Could not write pilot profile (%s)." % error_string(error))
	return error
