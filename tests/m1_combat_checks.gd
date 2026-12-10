extends RefCounted

const NEW_CLIPS: Array[String] = [
	"slag_jet", "arc_discharge", "cryo_plume", "jump_burst", "warp_flash", "spawn_portal",
	"boss_slam", "boss_open", "shield_hit", "rail_flash", "cryo_impact", "laser_sweep_hit",
]

static func run(source: ScrapBattle, check: Callable) -> void:
	for key: String in NEW_CLIPS:
		var clip: Dictionary = ScrapBattle.FX.CLIPS.get(key, {})
		check.call(not clip.is_empty() and int(clip["frames"]) >= 8, "baked animation " + key)
	check.call(ScrapBattle.FX.CLIPS.size() >= 21, "all nine core and twelve new PixelFx clips")
	verify_equipment_art(source, check)
	for code: String in ["SEC-03", "SEC-04", "SEC-05"]:
		var arena: ScrapBattle = ScrapBattle.new()
		arena.audio = source.audio
		arena.extraction_mode = true
		arena.mission = ScrapProcedural.generate(code, 1, 911)
		source.add_child(arena)
		arena.set_physics_process(false)
		arena.player.set_physics_process(false)
		var room: Dictionary = arena.mission.sectors.back()
		arena.player.position = room["spawn"]
		arena.step_graph_encounter()
		var boss: ScrapHostile = arena.active_boss()
		if code == "SEC-03":
			check.call(boss != null and boss.kind == "helios", "Helios escort test has a live boss")
			if boss != null:
				verify_helios_escorts(arena, boss, check)
			arena.free()
			continue
		var convoy: bool = code == "SEC-04"
		check.call(boss != null and boss.kind == ("dreadnought" if convoy else "seraph"),
			code + " command chamber spawns its own boss")
		if boss != null:
			check.call(boss.max_hp == (1040 if convoy else 1200) and arena.latest == boss.boss_label() + "_in",
				code + " correct boss HP and arrival notice")
			check.call(boss.rig.chassis.core.texture.resource_path.ends_with(boss.kind + "_core.png"),
				code + " custom rig")
			check.call(count_fx(arena, "spawn_portal") > 0, code + " arrival portal")
			verify_patterns(arena, boss, check)
			if not convoy:
				verify_cleave_dodge(arena, boss, check)
		arena.free()
	source.camera.make_current()

static func verify_equipment_art(source: ScrapBattle, check: Callable) -> void:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	source.add_child(viewport)
	var arena := ScrapBattle.new()
	arena.audio = source.audio
	arena.mission = preload("res://resources/missions/foundry.tres")
	viewport.add_child(arena)
	var pilot := arena.player
	var main_cases := {
		"pulse": ["pulse_flash", "", "", 1], "cannon": ["cannon_flash", "", "", 1],
		"scatter": ["scatter_flash", "scatter_round", "", 4],
		"plasma_lance": ["plasma_flash", "plasma_round", "plasma_impact", 1],
		"cryo_lance": ["cryo_flash", "cryo_round", "cryo_impact", 1],
		"rail_repeater": ["rail_flash", "rail_round", "rail_impact", 1],
		"shock_blade": ["shock_slash", "shock_round", "", 1],
	}
	for id: String in main_cases:
		var specimen: Array = main_cases[id]
		var weapon := ScrapLoadoutDB.build_scrap_weapon({}, id)
		pilot.equip(weapon)
		for side: float in [-1.0, 1.0]:
			pilot.face = side
			arena.bullets.clear()
			arena.effects.clear()
			arena.player_weapon_fire(pilot, weapon, id, {}, 0, -.18)
			check.call(count_fx(arena, specimen[0]) == 1 and arena.bullets.size() == specimen[3],
				id + " uses its muzzle cue and fires the existing salvo")
			for dart: Dictionary in arena.bullets:
				check.call(dart["visual_clip"] == specimen[1] and dart["impact_clip"] == specimen[2]
					and float(dart["v"].x) * side > 0, id + " preserves aim and resolves its projectile art")
	var dorsal_cases := {
		"micro_missile": ["missile_launch", "missile_round", 3, true],
		"orbital_funnel": ["plasma_flash", "plasma_round", 4, true],
		"flak_burst": ["scatter_flash", "flak_round", 4, false],
		"mortar_pod": ["cannon_flash", "flak_round", 4, false],
		"back_rail": ["rail_flash", "rail_round", 1, false],
		"drake_siege": ["rail_flash", "rail_round", 3, false],
	}
	for id: String in dorsal_cases:
		var specimen: Array = dorsal_cases[id]
		arena.bullets.clear()
		arena.effects.clear()
		arena.player_dorsal_fire(pilot, id, {}, 0.0)
		check.call(count_fx(arena, specimen[0]) == 1 and arena.bullets.size() == specimen[2],
			id + " uses its muzzle cue and fires the existing salvo")
		if not arena.bullets.is_empty():
			check.call(arena.bullets[0]["visual_clip"] == specimen[1] and arena.bullets[0]["homing"] == specimen[3],
				id + " preserves its trajectory and uses its own ammunition art")
	viewport.free()

static func count_fx(arena: ScrapBattle, clip: String) -> int:
	var count: int = 0
	for fx: Dictionary in arena.effects:
		if fx["kind"] == clip:
			count += 1
	return count

static func verify_patterns(arena: ScrapBattle, boss: ScrapHostile, check: Callable) -> void:
	var convoy: bool = boss.kind == "dreadnought"
	var deck: float = arena.room_floor(arena.sector)
	var pilot: ScrapPilot = arena.player
	for pattern: int in range(4):
		var center_x: float = (boss.patrol.x + boss.patrol.y) * .5
		boss.position = Vector2(center_x - 120, deck - (0 if convoy else 72))
		boss.velocity = Vector2.ZERO
		boss.cooldown = 0
		arena.effects.clear()
		arena.bullets.clear()
		pilot.position = Vector2(center_x + 50, deck)
		pilot.immunity = 0.0
		pilot.hp = pilot.max_hp
		boss.boss_update(1.0 / 60, pilot.position - boss.position)
		check.call(boss.state == "tell" and boss.pattern == pattern, boss.kind + " enters telegraph %d" % pattern)
		if not convoy and pattern == 0:
			check.call(is_equal_approx(boss.pattern_time, .78) and count_fx(arena, "warp_flash") == 2
				and absf(pilot.position.x - boss.position.x) <= 76, "Seraph blink and .78 s tell")
		if pattern == 1:
			check.call(boss.pattern_marks.size() == 4, boss.kind + " marks four lanes")
		boss.timer = 0
		boss.boss_update(1.0 / 60, pilot.position - boss.position)
		check.call(boss.state == "action", boss.kind + " attack begins")
		for tick: int in range(125):
			var dt: float = 1.0 / 60
			boss.boss_update(dt, pilot.position - boss.position)
			boss.position += boss.velocity * dt
			if boss.state != "action":
				break
		if convoy:
			match pattern:
				0:
					var traces: Array[Vector2] = []
					for fx: Dictionary in arena.effects:
						if fx["kind"] == "rail_flash":
							traces.append(fx["p"])
					check.call(traces.size() == 3 and pilot.hp < pilot.max_hp,
						"Dreadnought sweep hits the pilot across the rail barrage")
					for i: int in range(traces.size()):
						var tip: Vector2 = boss.mounted_tip(boss.rig.rail_sweep_frame(i * .5), "rail_sweep")
						check.call(traces[i].is_equal_approx(tip), "rail beam begins on its articulated barrel")
					if traces.size() == 3:
						check.call(traces[0].y - traces[2].y > 40, "siege barrel sweeps three deck heights")
				1:
					var shells: int = 0
					for round_data: Dictionary in arena.bullets:
						if round_data.get("gravity", 0) == ScrapHostile.SHELL_GRAVITY and round_data["visual_clip"] == "hostile_shell":
							shells += 1
					check.call(shells == 4, "Dreadnought drops four ballistic mortars")
				2:
					check.call(count_fx(arena, "boss_slam") == 1 and not boss.live_track.is_empty()
						and boss.position.x > center_x, "Dreadnought ram leaves live track behind")
					for track: Dictionary in boss.live_track:
						var area: Rect2 = ScrapHostile.LATE_BOSSES.track_bounds(track["at"])
						check.call(area.size == Vector2(40, 27) and area.end.y == deck
							and track["life"] > 0 and track["life"] <= ScrapHostile.LATE_BOSSES.TRACK_LIFE,
							"Dreadnought live-track discharge uses the damage volume and lifetime")
		else:
			match pattern:
				0:
					check.call(count_fx(arena, "alloy_cleave") == 2 and arena.bullets.size() == 2
						and pilot.hp < pilot.max_hp, "Seraph cross cleave and both shockwaves")
					for blade: Dictionary in arena.bullets:
						check.call(blade["visual_clip"] == "hostile_wave", "Seraph uses separate travelling waves")
				1:
					check.call(count_fx(arena, "orbital_strike") == 4 and count_fx(arena, "laser_sweep_hit") == 4
						and pilot.hp < pilot.max_hp, "Seraph fires along each marked lane")
					for fx: Dictionary in arena.effects:
						if fx["kind"] == "orbital_strike":
							var room: Rect2 = arena.mission.sectors[boss.room_index]["rect"]
							check.call(Vector2(fx["stretch"]) * Vector2(64, 96) ==
								Vector2(ScrapHostile.LATE_BOSSES.COLUMN_WIDTH, deck - room.position.y),
								"Seraph beam maps to the damaging lane at its original size")
				2:
					var homing: int = 0
					for bolt: Dictionary in arena.bullets:
						if bolt.get("homing", false) and bolt["visual_clip"] == "hostile_missile":
							homing += 1
					check.call(arena.bullets.size() == 10 and homing == 2 and arena.live.size() == 3,
						"Seraph's eight-way nova, two homing lances and two live escort bits")
		if pattern == 3:
			check.call(boss.state == "recover" and is_equal_approx(boss.timer, 1.70 if convoy else 1.75)
				and count_fx(arena, "boss_open") == 1 and is_equal_approx(boss.position.y, deck),
				boss.kind + " lands in its timed armor-open window")
			var armor: float = boss.hp
			boss.damage(10, 0, pilot.position.x)
			check.call(is_equal_approx(armor - boss.hp, 14.5), boss.kind + " open armor takes 1.45x damage")
		else:
			check.call(boss.state == "track", boss.kind + " finishes attack %d" % pattern)

static func verify_cleave_dodge(arena: ScrapBattle, boss: ScrapHostile, check: Callable) -> void:
	var pilot: ScrapPilot = arena.player
	var deck: float = arena.room_floor(boss.room_index)
	boss.pattern = 0
	boss.face = -1
	boss.position = Vector2(boss.position.x, deck - 68)
	boss.state = "action"
	boss.shot = 0
	boss.action_clock = .03
	pilot.position = Vector2(boss.position.x - 65, deck)
	pilot.immunity = 0
	pilot.hp = pilot.max_hp
	boss.boss_update(.01, pilot.position - boss.position)
	check.call(pilot.hp == pilot.max_hp, "pilot dodges Seraph cleave by dropping below the perch")
	# The pilot clips the far edge of the warning while the foot origin is outside it.
	pilot.position = boss.position + Vector2(-140, 0)
	pilot.immunity = 0
	pilot.hp = pilot.max_hp
	boss.action_clock = .20
	boss.boss_update(.01, pilot.position - boss.position)
	check.call(pilot.hp < pilot.max_hp, "Seraph cleave catches the pilot hurtbox on the marked edge")

static func verify_helios_escorts(arena: ScrapBattle, boss: ScrapHostile, check: Callable) -> void:
	var room: Dictionary = arena.mission.sectors[0]
	arena.sector = 0
	arena.spawn_squad([["wasp", room["spawn"], ""], ["wasp", room["spawn"], ""]], room["bounds"])
	arena.sector = boss.room_index
	for attempt: int in range(3):
		boss.state = "action"
		boss.pattern = 2
		boss.action_clock = 0
		boss.shot = 0
		boss.boss_update(.01, arena.player.position - boss.position)
		var escorts: int = 0
		for foe: ScrapHostile in arena.live:
			if foe.kind == "wasp" and foe.room_index == boss.room_index:
				escorts += 1
		check.call(escorts == mini(2, attempt + 1), "Helios deploy counts only living escorts in the reactor")
