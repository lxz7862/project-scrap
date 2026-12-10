extends RefCounted

class RangeArena extends ScrapBattle:
	func clear_shot(_from: Vector2, _to: Vector2) -> bool:
		return true

	func sound(_key: String, _pitch: float = 1.0) -> void:
		pass

class PracticeTarget extends ScrapHostile:
	var last_damage: int = 0

	func damage(amount: int, _stagger_seconds: float, _origin_x: float, _bypass_shield: bool = false) -> void:
		last_damage = amount

static func run(game: Node, check: Callable) -> void:
	var original: ScrapProfile = game.profile
	var profile: ScrapProfile = ScrapProfile.new()
	profile.path = "user://v2-asymmetric-%d.cfg" % OS.get_process_id()
	var config: ConfigFile = ConfigFile.new()
	config.set_value("hangar", "stash", [ScrapLoadoutDB.make_item("legacy", "rivet_arms", 2, ["cool_12"])])
	config.set_value("hangar", "loadout", {"arms": "legacy"})
	check.call(config.save(profile.path) == OK, "legacy assembly save fixture writes")
	profile.load_profile()
	check.call(profile.loadout.size() == 10 and profile.loadout.get("arms_l") == "legacy"
		and profile.loadout.get("arms_r") == "", "legacy UID migrates to one anatomical left arm")
	var stock: Dictionary = ScrapLoadoutDB.compute_assembly({})
	check.call(stock["equipped_weight"] == 64.0 and stock["weight_limit"] == 72.0, "stock ROOK weighs 64/72 kg")
	var parts: Dictionary = {"arms_r": "sentry_arms", "main_1": "pulse", "main_2": "pulse",
		"dorsal_1": "micro_missile", "dorsal_2": "back_rail"}
	for slot: String in parts:
		var item: Dictionary = profile.add_part_to_stash(parts[slot])
		check.call(profile.equip_slot_uid(slot, item["uid"]), "equips independent " + slot)
	check.call(ScrapLoadoutDB.compute_assembly({}, 0, "cannon")["equipped_weight"] == 70.5,
		"free starter cannon counts its actual mass")
	var bare: ScrapChassis = ScrapLoadoutDB.build_visual_chassis({})
	check.call(bare.weapon_l.id == "pulse" and bare.weapon_r == null and bare.dorsal_r == null,
		"stock has a single starter rifle and two empty dorsal sockets")
	var right_only: ScrapChassis = ScrapLoadoutDB.build_visual_chassis({"main_2": {"base_id": "cannon"}})
	check.call(right_only.weapon_l == null and right_only.weapon_r.id == "cannon", "right-only build leaves left hand empty")
	var resolved: Dictionary = profile.resolved_loadout()
	var stats: Dictionary = ScrapLoadoutDB.compute_assembly(resolved)
	check.call(is_equal_approx(stats["reload_mult_l"], 1.0 + 0.06 * 1.16 + 0.12)
		and is_equal_approx(stats["reload_mult_r"], 1.32), "arm reloads include tier and global cooling")
	check.call(stats["melee_mult_l"] > stats["melee_mult_r"] and is_equal_approx(stats["melee_mult"],
		0.5 * (stats["melee_mult_l"] + stats["melee_mult_r"])), "independent arm strength and legacy average")
	check.call(is_equal_approx(stats["parry_window"], 0.18) and is_equal_approx(stats["guard_cost_mult"], 0.96),
		"guard costs and parry windows average both arms")
	check_firing(game, resolved, check)
	check_field_returns(check)
	game.profile = profile
	var old_view: int = game.hangar_view_dir
	game.hangar_view_dir = 0
	for language: String in ["ko", "en"]:
		profile.locale = language
		game.set_hangar_tab("assembly")
		var labels: Array = ["우측면", "좌측면"] if language == "ko" else ["RIGHT", "LEFT"]
		for direction: int in range(2):
			var caption: Label = game.ui.canvas.get_node("ViewDirection")
			var clip: Control = game.ui.canvas.get_node("Turntable")
			var rig: ScrapRig = clip.get_child(0)
			check.call(game.hangar_view_dir == direction and caption.text == labels[direction]
				and rig.view_dir == direction and rig.facing == (1.0 if direction == 0 else -1.0)
				and rig.near_side() == ("r" if direction == 0 else "l"), "turntable direction and caption " + labels[direction])
			for i: int in range(10):
				var row: Button = game.ui.focus_targets["slot_" + ScrapLoadoutDB.EQUIP_SLOTS[i]]
				check.call(row.get_rect() == Rect2(16, 73 + i * 24, 178, 22), "equip row bounds " + str(i))
			check.call(clip.get_rect() == Rect2(450, 97, 172, 102)
				and not caption.get_rect().intersects(clip.get_rect()), "turntable clip clears direction controls")
			var previous: Button = game.ui.focus_targets["turn_left"]
			var next: Button = game.ui.focus_targets["turn_right"]
			check.call(previous.get_rect() == Rect2(454, 78, 26, 18) and next.get_rect() == Rect2(592, 78, 26, 18)
				and not caption.get_rect().intersects(previous.get_rect()) and not caption.get_rect().intersects(next.get_rect()),
				"turntable controls fit beside the localized label")
			next.pressed.emit()
	game.hangar_view_dir = old_view
	game.profile = original
	game.set_hangar_tab("assembly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))

static func check_field_returns(check: Callable) -> void:
	var profile: ScrapProfile = ScrapProfile.new()
	profile.path = "user://v2-returns-%d.cfg" % OS.get_process_id()
	var original: Dictionary = profile.add_part_to_stash("rivet_arms")
	var right: Dictionary = profile.add_part_to_stash("sentry_arms")
	profile.equip_slot_uid("arms_l", original["uid"])
	profile.equip_slot_uid("arms_r", right["uid"])
	var loadout: Dictionary = profile.resolved_loadout()
	loadout["arms_l"] = ScrapLoadoutDB.make_item("field_left", "bulwark_arms", 2, ["cool_12"])
	var summary: Dictionary = profile.extract_sortie([original], 0, "SEC-01", 30, false, loadout)
	var first_return: Dictionary = profile.resolved_loadout()["arms_l"]
	check.call(profile.stash.size() == 3 and summary["added"].size() == 1
		and first_return.get("base_id") == "bulwark_arms" and profile.get_stash_item(original["uid"]) == original
		and profile.loadout["arms_r"] == right["uid"], "field swap deposits displaced arm once with its original UID")
	loadout = profile.resolved_loadout()
	loadout["arms_l"] = ScrapLoadoutDB.make_item("later_arm", "dragon_arms")
	profile.extract_sortie([], 8, "SEC-01", 30, false, loadout)
	check.call(profile.stash.size() == 3 and profile.find_stash_index(first_return["uid"]) < 0,
		"dismantled deployed arm does not reappear after return")
	while profile.stash.size() < profile.stash_limit():
		profile.add_part_to_stash("rook_head")
	loadout = profile.resolved_loadout()
	var displaced: Dictionary = loadout["arms_l"]
	loadout["arms_l"] = ScrapLoadoutDB.make_item("last_arm", "rivet_arms", 3)
	# One displaced slot makes room for the new left arm. Cargo and extra
	# equipment follow the normal overflow conversion when the vault is full.
	loadout["dorsal_2"] = ScrapLoadoutDB.make_item("last_pack", "back_rail")
	var expected_gain: int = ScrapLoadoutDB.item_scrap_value(displaced) + ScrapLoadoutDB.item_scrap_value(loadout["dorsal_2"])
	var before: int = profile.scrap
	profile.extract_sortie([displaced], 0, "SEC-01", 30, false, loadout)
	check.call(profile.stash.size() == profile.stash_limit() and profile.scrap == before + expected_gain
		and profile.find_stash_index(displaced["uid"]) < 0 and profile.loadout["dorsal_2"] == ""
		and profile.resolved_loadout()["arms_l"].get("tier") == 3 and profile.loadout["arms_r"] == right["uid"],
		"full stash keeps surviving equipped UIDs and sells overflow without dangling bindings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.path))

static func check_firing(game: Node, slots: Dictionary, check: Callable) -> void:
	var arena: RangeArena = RangeArena.new()
	arena.add_child(arena.foreground)
	var pilot: ScrapPilot = ScrapPilot.new()
	pilot.arena = arena
	pilot.configure_loadout(slots)
	game.add_child(pilot)
	var rig: ScrapRig = pilot.rig
	for face_dir: float in [1.0, -1.0]:
		pilot.face = face_dir
		pilot.update_rig()
		check.call(rig.near_side() == ("r" if face_dir > 0 else "l"), "foreground side follows facing")
		for slot: String in ["main_1", "main_2"]:
			pilot.gun_states[slot]["fire_cd"] = 0.0
			check.call(pilot.try_queue_main(slot), "queue independently " + slot)
			if slot == "main_1" and face_dir > 0:
				check.call(rig.pose_l == "shoot" and rig.pose_r == "idle", "left trigger leaves right arm resting")
		check.call(rig.pose_l == "shoot" and rig.pose_r == "shoot", "both arms hold independent attack poses")
		pilot.handle_weapons(0.30)
		check.call(arena.bullets.size() == 2, "both main slots discharge during the same tick")
		if arena.bullets.size() == 2:
			var l: Vector2 = arena.bullets[0]["p"]
			var r: Vector2 = arena.bullets[1]["p"]
			var expected_spacing: Vector2 = Vector2(5, -2) * Vector2(face_dir, 1) * (1 if face_dir > 0 else -1)
			check.call((l - r).is_equal_approx(expected_spacing), "physical opposite muzzle origins swap depth")
			check.call(l.is_equal_approx(arena.effects[0]["p"]) and r.is_equal_approx(arena.effects[1]["p"]),
				"both flashes coincide with the physical projectile starts")
		arena.bullets.clear()
		arena.effects.clear()
		var dorsal_l: Vector2 = rig.dorsal_origin("l", face_dir)
		var dorsal_r: Vector2 = rig.dorsal_origin("r", face_dir)
		check.call(is_equal_approx(dorsal_l.distance_to(dorsal_r), Vector2(4,-2).length()),
			"separate dorsal sockets as pilot turns")
		pilot.gun_states["dorsal_1"]["reload_left"] = 0.0
		pilot.gun_states["dorsal_2"]["reload_left"] = 0.0
		pilot.gun_states["dorsal_1"]["fire_cd"] = 0.0
		pilot.gun_states["dorsal_2"]["fire_cd"] = 0.0
		if pilot.try_fire_dorsal("dorsal_1") and pilot.try_fire_dorsal("dorsal_2") and arena.bullets.size() == 4:
			check.call(Vector2(arena.bullets[0]["p"]).is_equal_approx(pilot.position + dorsal_l)
				and Vector2(arena.bullets[3]["p"]).is_equal_approx(pilot.position + dorsal_r + Vector2(14 * face_dir, 2)),
				"missile and rail use their own mounted origins")
		else:
			check.call(false, "two independent dorsal weapon volleys")
		arena.bullets.clear()
		arena.effects.clear()
	pilot.gun_states["main_1"]["reload_left"] = 1.0
	pilot.gun_states["main_2"]["reload_left"] = 1.0
	pilot.step_gun_timers(0.25)
	check.call(pilot.gun_states["main_1"]["reload_left"] > pilot.gun_states["main_2"]["reload_left"],
		"live weapon reload timers use the corresponding arm")
	var blades: Dictionary = slots.duplicate(true)
	blades["main_1"] = {"base_id": "blade"}
	blades["main_2"] = {"base_id": "blade"}
	pilot.configure_loadout(blades)
	pilot.face = 1.0
	pilot.update_rig()
	var target: PracticeTarget = PracticeTarget.new()
	target.position.x = 32
	arena.live.append(target)
	for slot: String in ["main_1", "main_2"]:
		pilot.combo_time = 0.0
		check.call(pilot.try_queue_main(slot), "queue blade on " + slot)
		pilot.handle_weapons(0.30)
		check.call(target.last_damage == roundi(42 * pilot.slot_melee_power(slot)), "strike damage uses " + slot)
		check.call(Vector2(arena.effects.back()["p"]).is_equal_approx(pilot.shot_flash_position(slot)),
			"blade flash follows the striking arm tip")
		target.last_damage = 0
	var heavy: Dictionary = slots.duplicate(true)
	heavy["main_2"] = {"base_id": "cannon"}
	pilot.configure_loadout(heavy)
	check.call(pilot.try_queue_main("main_2") and pilot.winding_up_cannon(), "secondary cannon windup applies movement penalty")
	pilot.handle_weapons(0.3)
	check.call(not pilot.winding_up_cannon(), "cannon recoil releases the movement penalty")
	var signature: Dictionary = {"arms_r": {"base_id": "dreadnought_arms"}, "booster": {"base_id": "seraph_wings"},
		"main_2": {"base_id": "rail_repeater"}, "dorsal_2": {"base_id": "orbital_funnel"}}
	pilot.configure_loadout(signature)
	arena.bullets.clear()
	check.call(rig.chassis.arm_r.texture.resource_path.ends_with("/dreadnought_arm.png")
		and rig.chassis.shoulder_r.texture.resource_path.ends_with("/dreadnought_shoulder.png")
		and rig.chassis.booster.texture.resource_path.ends_with("/seraph_wings.png")
		and rig.chassis.weapon_r.sprite.resource_path.ends_with("/rail_repeater.png")
		and rig.chassis.dorsal_r.texture.resource_path.ends_with("/orbital_funnel.png"),
		"late-sector signatures use their own fitted textures")
	check.call(pilot.try_queue_main("main_2"), "rail repeater queues on the equipped arm")
	pilot.handle_weapons(0.3)
	check.call(arena.bullets.size() == 1 and arena.bullets[0].get("pierce", false),
		"rail repeater fires a piercing round")
	arena.bullets.clear()
	check.call(pilot.try_fire_dorsal("dorsal_2") and arena.bullets.size() == 4,
		"orbital funnel launches its four-shot salvo from the right dorsal")
	for bolt: Dictionary in arena.bullets:
		check.call(bolt["homing"], "orbital funnel bolt homes on enemies")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9410
	for boss: String in ["dreadnought", "seraph"]:
		var dropped: Array[String] = []
		for roll: int in range(64):
			var loot: Dictionary = ScrapLoadoutDB.roll_enemy_drop(rng, boss, 1)
			dropped.append(loot["base_id"])
		var frame_part: String = "dreadnought_arms" if boss == "dreadnought" else "seraph_wings"
		var weapon_id: String = "rail_repeater" if boss == "dreadnought" else "orbital_funnel"
		check.call(dropped.has(frame_part) and dropped.has(weapon_id), boss + " drops both signature parts")
	target.free()
	pilot.free()
	arena.free()
