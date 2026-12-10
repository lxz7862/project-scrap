extends RefCounted

const Devices = preload("res://scripts/levels/room_devices.gd")

class QuietBattle extends ScrapBattle:
	func sound(_key: String, _pitch: float = 1.0) -> void:
		pass

static func run(tree: SceneTree) -> void:
	var check: Callable = Callable(tree, "check")
	var viewport: SubViewport = SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = Vector2i(640, 360)
	tree.root.add_child(viewport)
	var arena: QuietBattle = QuietBattle.new()
	# This shaft has a lift to an unlocked upper landing, a deep pylon and a horizontal sabotage entrance.
	arena.mission = ScrapProcedural.generate("SEC-03", 1, 2)
	arena.extraction_mode = true
	for slot: String in ScrapLoadoutDB.EQUIP_SLOTS:
		arena.initial_slots[slot] = {}
	viewport.add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.player.set_physics_process(false)
	await tree.physics_frame
	await tree.physics_frame
	var devices: Devices = arena.terrain_devices
	var pad: Dictionary = arena.mission.jump_pads.front()
	arena.player.position = pad["at"]
	arena.player.velocity = Vector2.ZERO
	arena.player.air_left = 0
	devices.step(1.0 / 60.0)
	check.call(is_equal_approx(arena.player.velocity.y, -545) and arena.player.air_left == arena.player.max_air_dashes,
		"floor jump pad launches the stock pilot and restores its air dash")
	check.call(not arena.effects.is_empty() and arena.effects.back()["kind"] == "jump_burst"
		and not arena.effects.back()["clip"].is_empty(), "a jump pad emits the short baked launch cue at activation")
	var lift: Devices.Lift = devices.lifts.front()
	arena.player.position = lift.start - Vector2(0, 1)
	arena.player.velocity = Vector2.ZERO
	arena.player.set_physics_process(true)
	for i: int in range(108):
		lift.advance(1.0 / 60.0)
		await tree.physics_frame
	var traveled: float = lift.start.distance_to(lift.position)
	check.call(traveled > 35 and traveled < lift.start.distance_to(lift.finish), "physical elevator moves between landings")
	check.call(absf(arena.player.position.y - lift.position.y) < 3 and arena.player.is_on_floor(),
		"elevator carries stock ROOK on its collision surface")
	var top: Vector2 = lift.finish
	var upper_room: int = arena.mission.room_index_at(top - Vector2(0, 1))
	var source_room: int = arena.mission.elevators.front()["zone"]
	# Complete the physical ride through BOTH room shells, then step off
	# onto the upper deck while the platform pauses at its endpoint.
	var frames_left: int = ceili((lift.travel_time + 0.85) * 60)
	for i: int in range(frames_left):
		lift.advance(1.0 / 60.0)
		arena.step_encounter(1.0 / 60.0)
		for enemy: ScrapHostile in arena.live:
			enemy.set_physics_process(false)
		await tree.physics_frame
		if lift.position.distance_to(top) < 0.15:
			break
	check.call(source_room != upper_room and arena.mission.room_index_at(arena.player.position) == upper_room
		and arena.player.position.distance_to(top) < 2.5, "stock ROOK rides through the throat into the upper room")
	Input.action_press("walk_left")
	for i: int in range(36):
		lift.advance(1.0 / 60.0)
		await tree.physics_frame
	Input.action_release("walk_left")
	check.call(arena.player.is_on_floor() and arena.player.position.x < top.x - lift.width / 2 - 14
		and absf(arena.field.surface_below(arena.player.position, 12) - arena.player.position.y) < 2,
		"stock ROOK walks off the moving lift onto the upper room's permanent deck")
	arena.player.set_physics_process(false)
	var sabotage: int = -1
	var elite_zone: int = -1
	for i: int in range(arena.mission.sectors.size()):
		var kind: String = arena.mission.sectors[i]["kind"]
		if kind == "SABOTAGE":
			sabotage = i
		elif kind == "ELITE_HUNT":
			elite_zone = i
	var room: Dictionary = arena.mission.sectors[sabotage]
	arena.player.position = room["spawn"]
	arena.step_encounter(0)
	check.call(arena.visited_rooms.has(sabotage) and arena.sector == sabotage and arena.locked_gate(),
		"entering sabotage sets the 2D room and locks its apertures")
	check.call(not devices.barriers.is_empty() and devices.barriers.size() == room["gates"].size(),
		"all sabotage doorways have physical energy gate bodies")
	await tree.physics_frame
	for i: int in range(devices.sealed.size()):
		var gate: Rect2 = devices.sealed[i]
		var offset: Vector2 = Vector2(12, 0) if gate.size.y > gate.size.x else Vector2(0, 12)
		var middle: Vector2 = gate.get_center() + (Vector2(32,0) if offset.y != 0 else Vector2.ZERO)
		var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(middle + offset, middle - offset, ScrapField.SOLID)
		var hit: Dictionary = viewport.world_2d.direct_space_state.intersect_ray(ray)
		check.call(hit.get("collider") == devices.barriers[i], "locked gate blocks a crossing ray at its aperture")
	var defender: ScrapHostile
	for foe: ScrapHostile in arena.live:
		foe.set_physics_process(false)
		if foe.room_index == sabotage:
			defender = foe
	var door: Rect2 = devices.sealed[0]
	var gate_at: Vector2 = door.get_center()
	var toward: float = signf(Rect2(room["rect"]).get_center().x - gate_at.x)
	defender.position = gate_at + Vector2(34 * toward, defender.body_height * 0.5)
	var original_hp: float = defender.hp
	arena.fire(gate_at - Vector2(44 * toward, 0), Vector2(toward, 0), 720, 80, 1, "pulse", .2)
	arena.step_projectiles(.2)
	check.call(defender.hp == original_hp and arena.bullets.is_empty(), "a dispatched round stops at the sealed doorway before hitting its defender")
	var cores: Array[Devices.Breakable] = []
	var wall: Devices.Breakable
	var crate: Devices.Breakable
	for obj: Devices.Breakable in devices.objects:
		match obj.kind:
			"power_core": cores.append(obj)
			"fragile_wall": wall = obj
			"scrap_crate", "cover_barricade": crate = obj
	check.call(cores.size() >= 2 and cores.size() <= 3 and cores[0].hp == 110, "two or three live 110-HP sabotage objectives")
	# Move frozen guards out of the firing lane. Shots originate from the pilot's
	# own weapon and use the same swept wall collision query as live combat.
	for foe: ScrapHostile in arena.live:
		foe.position = Vector2(room["spawn"]) - Vector2(0, 120)
	var pulse: ScrapWeapon = ScrapCatalog.weapon("pulse")
	for core: Devices.Breakable in cores:
		arena.player.face = 1
		arena.player.position = Vector2(core.position.x - 65, core.box.end.y - 1)
		for i: int in range(15):
			if core.hp <= 0:
				break
			arena.player_weapon_fire(arena.player, pulse, "pulse", {}, 0, 0.0)
			arena.step_projectiles(0.17)
		check.call(core.hp == 0 and not devices.objects.has(core), "player weapon fire shatters a physical sub-core")
	arena.step_encounter(0)
	check.call(not arena.locked_gate() and devices.barriers.is_empty() and arena.cleared_rooms.has(sabotage)
		and arena.scrap_earned >= 20, "final overload awards scrap and opens every gate")
	var blade: ScrapWeapon = ScrapCatalog.weapon("blade")
	arena.player.position = Vector2(wall.box.position.x - 48, wall.box.end.y - 1)
	arena.player.velocity = Vector2.ZERO
	arena.player.set_physics_process(true)
	Input.action_press("walk_right")
	for i: int in range(38):
		await tree.physics_frame
	Input.action_release("walk_right")
	arena.player.set_physics_process(false)
	check.call(arena.player.is_on_wall() and arena.player.position.x < wall.box.position.x
		and arena.player.position.x > wall.box.position.x - 16, "collision body physically blocks stock ROOK at the sealed vault")
	arena.player.face = 1
	arena.player.rig.pose_l = "shoot"
	var health_before: int = wall.hp
	arena.player_weapon_fire(arena.player, pulse, "pulse", {}, 0, 0)
	check.call(wall.hp < health_before and arena.bullets.is_empty(), "a physical muzzle extending past the wall deals point-blank damage")
	var attack_from: Vector2 = wall.position - Vector2(34, -37)
	if wall.box.size.x > wall.box.size.y:
		attack_from = wall.position + Vector2(0, 65)
	arena.player.position = attack_from
	arena.player.face = 1
	for i: int in range(6):
		if wall.hp <= 0:
			break
		arena.player_weapon_fire(arena.player, blade, "blade", {}, 1, 0.0)
	check.call(wall.hp == 0 and not devices.objects.has(wall), "successive blade hits shatter the fragile vault wall")
	var previous_scrap: int = arena.scrap_earned
	devices.damage_object(crate, crate.hp)
	check.call(arena.scrap_earned - previous_scrap in range(8, 15), "destroyed cover gives 8–14 scrap")
	arena.player.position = arena.mission.sectors[elite_zone]["spawn"]
	arena.step_encounter(0)
	var commander: ScrapHostile
	for foe: ScrapHostile in arena.live:
		if foe.is_elite:
			commander = foe
	check.call(commander != null, "elite hunt spawns a commander")
	if commander != null:
		check.call(is_equal_approx(commander.size, float(ScrapHostile.BODY_SCALE[commander.kind]) * 1.28)
			and commander.max_hp == roundf(float(ScrapHostile.HEALTH[commander.kind]) * 2.1), "elite HP and size multipliers")
		var drop_count: int = arena.drops.size()
		commander.damage(9999, 0, commander.position.x, true)
		var dropped: Dictionary = arena.drops.back()["item"]
		check.call(arena.drops.size() == drop_count + 1 and dropped["tier"] >= 2 and not dropped["affixes"].is_empty(),
			"commander guarantees an affixed Mk.II-or-higher drop")
	for k: int in range(5):
		for foe: ScrapHostile in arena.live.duplicate():
			if foe.room_index == elite_zone:
				foe.damage(9999, 0, foe.position.x, true)
		arena.step_encounter(0)
	check.call(not arena.locked_gate(), "defeating the elite and its reinforcements opens the room")
	var pylon: Dictionary = arena.mission.warp_pylons[0]
	arena.player.position = arena.mission.sectors[pylon["target_zone"]]["spawn"]
	arena.step_encounter(0)
	if arena.locked_gate():
		# Enforce the same room objective clearance the player needs to unlock its pylon.
		for k: int in range(5):
			for foe: ScrapHostile in arena.live.duplicate():
				if foe.room_index == arena.sector:
					foe.damage(9999, 0, foe.position.x, true)
			arena.step_encounter(0)
	arena.player.position = pylon["at"]
	arena.step_encounter(0)
	check.call(arena.near_warp_pylon() >= 0, "explored junction unlocks the branch return pylon")
	arena.freeze_left = 0
	arena.set_physics_process(true)
	Input.action_press("interact")
	await tree.physics_frame
	await tree.physics_frame
	Input.action_release("interact")
	arena.set_physics_process(false)
	check.call(arena.player.position.distance_to(pylon["target"]) < 3 and arena.sector == pylon["target_zone"],
		"the field interaction warps to the paired junction floor and updates discovery")
	check.call(arena.player.position.y > ScrapField.FALL_LIMIT, "test junction is beneath the legacy fall plane")
	var old_falls: int = arena.fall_count
	var recovery: Vector2 = arena.player.position
	arena.freeze_left = 0
	arena._physics_process(1.0 / 60.0)
	check.call(arena.fall_count == old_falls, "walking below the classic fall plane preserves HP and location")
	arena.player.position.y = arena.fall_limit(arena.sector) + 5
	arena._physics_process(1.0 / 60.0)
	check.call(arena.fall_count == old_falls + 1 and arena.player.position.distance_to(recovery) < 2,
		"falling below the graph room returns to its last safe floor")
	var rect: Rect2 = arena.mission.sectors[arena.sector]["rect"]
	for i: int in range(90):
		arena._process(1.0 / 60.0)
	check.call(rect.grow(1).encloses(Rect2(arena.camera.position - Vector2(320, 180), Vector2(640, 360))),
		"graph camera settles completely inside the active room on both axes")
	var stations: Array[Vector2] = arena.mission.graph_repair_points
	check.call(stations.size() == 1, "service sanctuary supplies a field repair station")
	if stations.size() == 1:
		var station: Vector2 = stations[0]
		arena.player.position = station - Vector2(0,1)
		arena.step_encounter(0)
		check.call(arena.mission.sectors[arena.sector]["kind"] == "SANCTUARY"
			and not is_equal_approx(station.y, arena.mission.sectors[0]["floor_y"]),
			"repair station is located in the service room on its own floor")
		var upgraded: ScrapProfile = ScrapProfile.new()
		upgraded.upgrades["repair_lv"] = 2
		arena.repair_amount = upgraded.repair_bonus_hp()
		arena.player.hp = 10.0
		arena.player.energy = 3.0
		var hud: ScrapInterface = ScrapInterface.new()
		hud.game = preload("res://scripts/game.gd").new()
		for locale: String in ["ko", "en"]:
			hud.game.profile.locale = locale
			var prompt: String = hud._compute_prompt(arena, arena.player, arena.sector, locale == "ko")
			check.call(prompt == ("[F] 수리" if locale == "ko" else "[F] REPAIR"),
				"service repair interaction prompt matches keyboard binding in " + locale)
		hud.game.free()
		hud.free()
		check.call(arena.near_repair() and arena.try_terminal_interaction(), "field interaction activates at the sanctuary station")
		check.call(arena.player.hp == 96.0 and arena.player.energy == arena.player.max_energy,
			"level-two repair station restores 86 HP and refills energy")
		check.call(not arena.near_repair() and not arena.try_terminal_interaction() and arena.player.hp == 96.0,
			"consumed repair station cannot grant a second heal")
	viewport.queue_free()
	await tree.process_frame

	await check_sector_physics(tree, check)

static func check_sector_physics(tree: SceneTree, check: Callable) -> void:
	for code: String in ScrapProcedural.BIOMES:
		var viewport: SubViewport = SubViewport.new()
		viewport.world_2d = World2D.new()
		tree.root.add_child(viewport)
		var arena: QuietBattle = QuietBattle.new()
		arena.mission = ScrapProcedural.generate(code, 1, 4)
		viewport.add_child(arena)
		arena.set_physics_process(false)
		arena.set_process(false)
		var pilot: ScrapPilot = arena.player
		pilot.set_physics_process(false)
		await tree.physics_frame
		await tree.physics_frame
		match code:
			"SEC-01":
				var belt: Dictionary = arena.mission.conveyors[0]
				var strip: Rect2 = belt["rect"]
				var foot: Vector2 = Vector2(strip.get_center().x, strip.position.y - 0.1)
				pilot.position = foot
				arena.spawn_squad([["rivet", foot + Vector2(42,0), ""]], Vector2(strip.position.x, strip.end.x))
				var foe: ScrapHostile = arena.live[0]
				foe.set_physics_process(false)
				for i: int in range(32):
					await tree.physics_frame
					pilot._physics_process(1.0/60.0)
					foe.velocity = Vector2.DOWN * 32
					foe.move_and_slide()
				var travel: float = float(belt["speed"]) * 0.5
				check.call(absf(pilot.position.x - foot.x - travel) < 4 and pilot.is_on_floor(), "belt carries a stationary stock ROOK at 68 px/s")
				check.call(absf(foe.position.x - foot.x - 42 - travel) < 4 and foe.is_on_floor(), "same belt carries a grounded enemy")
			"SEC-02":
				var wind: Rect2 = arena.mission.wind_zones[0]["rect"]
				pilot.position = wind.get_center()
				pilot.air_left = 0
				pilot.velocity = Vector2(0, 65)
				pilot._physics_process(1.0/60.0)
				check.call(is_equal_approx(pilot.velocity.y, 52.0) and pilot.air_left == 1, "updraft reverses airborne descent and restores an air dash")
				var gap: Rect2 = arena.mission.chasms[0]["rect"]
				arena.sector = arena.mission.chasms[0]["zone"]
				pilot.position = Vector2(gap.get_center().x, gap.position.y + 50)
				arena._physics_process(1.0/60.0)
				check.call(arena.fall_count == 1 and pilot.position.distance_to(arena.safe_position) < 2, "bottomless viaduct gap recovers the pilot")
			"SEC-03":
				var strip: Rect2 = arena.mission.ice_spans[0]["rect"]
				pilot.position = Vector2(strip.get_center().x, strip.position.y + 3)
				pilot.velocity = Vector2.DOWN * 40
				pilot.move_and_slide()
				pilot.velocity.x = 120.0
				pilot._physics_process(1.0/60.0)
				check.call(pilot.is_on_floor() and is_equal_approx(pilot.velocity.x, 116.75), "frosted deck retains ground momentum when input is released")
				var gate: Dictionary = arena.mission.laser_barriers[0]
				pilot.position = gate["at"]
				var hp: float = pilot.hp
				arena.step_hazards()
				check.call(is_equal_approx(hp - pilot.hp, 16.0 * (1.0 - pilot.armor_mitigation)), "powered cryo security barrier burns for 16 damage")
				for obj: Devices.Breakable in arena.terrain_devices.objects.duplicate():
					if obj.kind == "power_core" and obj.zone == gate["zone"]:
						arena.terrain_devices.damage_object(obj, obj.hp)
				pilot.immunity = 0
				hp = pilot.hp
				arena.step_hazards()
				check.call(pilot.hp == hp, "linked cores deactivate laser damage")
			"SEC-04":
				for hazard: Dictionary in arena.mission.hazards:
					var kind: String = hazard["kind"]
					if hazard["zone"] != 0:
						continue
					var time: float = hazard["period"] - 0.45 - float(hazard["phase"])
					var region: Rect2 = arena.HAZARDS.bounds_at(hazard, time)
					pilot.position = region.get_center() + Vector2(0,18)
					var hp: float = pilot.hp
					pilot.immunity = 0
					arena.HAZARDS.step([hazard], time, pilot)
					check.call(pilot.hp < hp, "live freight hazard damages on contact: " + kind)
					if kind == "gantry_sweep":
						var later: Rect2 = arena.HAZARDS.bounds_at(hazard, time + 0.24)
						check.call(later.position.x > region.position.x + 20, "gantry beam travels across decks during discharge")
						var start: Rect2 = arena.HAZARDS.bounds_at(hazard, time - .90)
						var display: Rect2 = arena.HAZARDS.warning_bounds(hazard, start)
						var finish := Rect2(start.position + Vector2(hazard["sweep_distance"], 0), start.size)
						check.call(display.encloses(start) and display.encloses(finish) and display.encloses(later),
							"gantry warning covers the full damaging sweep")
			"SEC-05":
				var flux: Rect2 = arena.mission.low_grav_zones[0]["rect"]
				pilot.position = Vector2(flux.get_center().x, flux.position.y + 64)
				pilot.velocity = Vector2.ZERO
				pilot._physics_process(1.0/60.0)
				check.call(is_equal_approx(pilot.velocity.y, 925.0 * 0.58 / 60.0), "orbital flux scales falling acceleration to 0.58")
		viewport.queue_free()
		await tree.process_frame
