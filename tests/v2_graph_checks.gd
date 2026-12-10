extends RefCounted

# Check the generated collision geometry as well as the abstract room graph.
# ROOK's 60 Hz step integrates gravity before move_and_slide, as in pilot.gd.
static func stock_jump_height() -> float:
	var y: float = 0.0
	var peak: float = 0.0
	var speed: float = -float(ScrapLoadoutDB.part_def("rook_legs")["jump_speed"])
	while speed < 0:
		speed += 925.0 / 60.0
		y += speed / 60.0
		peak = minf(peak, y)
	return -peak

static func run(check: Callable) -> void:
	var layouts: Dictionary = {}
	var event_kinds: Dictionary = {}
	var min_rooms: int = 100
	var max_rooms: int = 0
	var doors: int = 0
	var climbs: int = 0
	var jump: float = stock_jump_height()
	for code: String in ScrapProcedural.BIOMES:
		var graphs: Dictionary = {}
		for seed_value in range(1, 17):
			var m: ScrapMission = ScrapProcedural.generate(code, 1 + seed_value % 2, seed_value)
			var desc: String = "%s seed %d " % [code, seed_value]
			var size: int = m.sectors.size()
			min_rooms = mini(min_rooms, size)
			max_rooms = maxi(max_rooms, size)
			var fingerprint: Array[String] = []
			for room: Dictionary in m.sectors:
				fingerprint.append("%s:%s" % [room["grid"],room["neighbors"]])
			graphs[str(fingerprint)] = true
			check.call(m.is_room_graph and size >= 9 and size <= 11, desc + "room count")
			var seen: Dictionary = {0: true}
			var queue: Array[int] = [0]
			var kinds: Array[String] = []
			var levels: Dictionary = {}
			while not queue.is_empty():
				var i: int = queue.pop_back()
				var room: Dictionary = m.sectors[i]
				var rect: Rect2 = room["rect"]
				kinds.append(room["kind"])
				if room["kind"] in ["VAULT", "SANCTUARY", "SMUGGLER", "TRIAL"]:
					check.call(room["neighbors"].size() == 1, desc + "dead-end branch")
				if room["kind"] in ["SMUGGLER", "TRIAL"]:
					event_kinds[room["kind"]] = true
					for dx: float in [-112, 0, 52, 112]:
						check.call(has_footing(m, Vector2(room["event_at"]) + Vector2(dx,0)), desc + "safe event fixture and wave placement")
				if room["kind"] not in ["SMUGGLER", "SANCTUARY", "BOSS", "VAULT"]:
					layouts[room["layout"]] = true
					var shelves: int = 0
					var tiers: Dictionary = {}
					for piece: Dictionary in m.terrain:
						if piece["zone"] == i and piece["upper"] and not piece.get("shaft_step", false):
							shelves += 1
							tiers[Rect2(piece["rect"]).position.y] = true
					check.call(shelves >= 4 and tiers.size() >= 2, desc + "multiple interiors decks and elevations")
				levels[room["grid_y"]] = true
				check.call(m.room_index_at(room["spawn"]) == i and has_footing(m, room["spawn"]), desc + "room spawn")
				for j in range(i):
					check.call(not rect.intersects(m.sectors[j]["rect"]), desc + "room interiors disjoint")
				check.call(room["neighbors"].size() == room["gates"].size(), desc + "one gate per link")
				for n in range(room["neighbors"].size()):
					var other_index: int = room["neighbors"][n]
					var next: Dictionary = m.sectors[other_index]
					var gate: Rect2 = room["gates"][n]
					var direction: Vector2i = Vector2i(next["grid"]) - Vector2i(room["grid"])
					var reverse: int = next["neighbors"].find(i)
					check.call(direction.length_squared() == 1 and reverse >= 0 and next["gates"][reverse] == gate,
						desc + "reciprocal cardinal aperture")
					if not seen.has(other_index):
						seen[other_index] = true
						queue.append(other_index)
					if other_index > i:
						doors += 1
						if direction.y != 0:
							climbs += 1
							check_climb(m, room, next, gate, jump, check, desc)
						else:
							check_door(m, room, gate, check, desc)
				check_perches(m, i, jump, check, desc)
			check.call(seen.size() == size and levels.size() > 1, desc + "every room reached across elevations")
			for required: String in ["VAULT", "SANCTUARY", "SABOTAGE", "ELITE_HUNT", "BOSS"]:
				check.call(kinds.count(required) == 1, desc + required)
			check.call(m.sectors.front()["kind"] == "ENTRY" and m.sectors.back()["kind"] == "BOSS", desc + "entry and boss")
			check_objects(m, check, desc)
			check_sector_geometry(m, check, desc)
			check.call(kinds.count("TRIAL") + kinds.count("SMUGGLER") == 1, desc + "one optional event")
			if seed_value == 10:
				check.call(graphs.size() == 10, code + " ten successive seeds have ten distinct room geometries")
	# In seed 353, two nominal positions fall next to the same shaft lip.
	check_objects(ScrapProcedural.generate("SEC-03", 1, 353), check, "SEC-03 seed 353 ")
	check.call(layouts.size() >= 16 and event_kinds.size() == 2, "sixteen architectures and both optional events generated")
	print("ROOM GRAPH: 80 sector/seed combinations, ", min_rooms, "–", max_rooms,
		" rooms, ", doors, " paired doorways, ", climbs, " vertical transitions, ", layouts.size(), " interior layouts")

static func check_sector_geometry(m: ScrapMission, check: Callable, desc: String) -> void:
	var hazards: Dictionary = {}
	for item: Dictionary in m.hazards:
		hazards[item["kind"]] = true
	match m.biome:
		"foundry":
			check.call(not m.conveyors.is_empty() and absf(m.conveyors[0]["speed"]) == 68, desc + "powered conveyor")
		"viaduct":
			var roof: bool = false
			for piece: Dictionary in m.terrain:
				roof = roof or piece["style"] == "roof"
			check.call(not roof and not m.chasms.is_empty() and not m.wind_zones.is_empty(), desc + "roofless sky spans")
			for pit: Dictionary in m.chasms:
				var gap: Rect2 = pit["rect"]
				var center: Vector2 = Vector2(gap.get_center().x, gap.position.y)
				check.call(not has_footing(m, center) and open_space(m, Rect2(center - Vector2(13,1), Vector2(26,66))),
					desc + "true void between deck segments")
				var shuttle: bool = false
				for lift: Dictionary in m.elevators:
					if Vector2(lift["from"]).x < gap.position.x and Vector2(lift["to"]).x > gap.end.x and lift["zone"] == pit["zone"]:
						shuttle = true
				check.call(shuttle and m.contains_field(m.wind_zones, center - Vector2(0,72)), desc + "shuttle and wind cross the chasm")
		"cryo":
			check.call(not m.ice_spans.is_empty() and m.laser_barriers.size() == 1
				and m.sectors[m.laser_barriers[0]["zone"]]["kind"] == "SABOTAGE", desc + "ice and core-controlled gates")
		"convoy":
			check.call(hazards.has("gantry_sweep") and hazards.has("live_rail") and not m.chasms.is_empty(),
				desc + "live couplings and sweeping signal gantry")
		"orbital":
			var summit_y: int = m.sectors.back()["grid_y"]
			check.call(summit_y < 0, desc + "orbital boss is above entry")
			for room: Dictionary in m.sectors:
				if room["kind"] not in ["TRIAL", "SMUGGLER", "SANCTUARY", "VAULT"]:
					check.call(room["grid_y"] >= summit_y and Rect2(room["rect"]).size.y >= 512, desc + "tall chambers ascend to the apex")
			check.call(hazards.has("orbital_column") and not m.low_grav_zones.is_empty()
				and is_equal_approx(m.low_grav_zones[0]["gravity_scale"], 0.58), desc + "orbital laser and gravity fields")


static func has_footing(m: ScrapMission, at: Vector2) -> bool:
	for surface: Dictionary in m.terrain:
		var rect: Rect2 = surface["rect"]
		if surface["style"] == "deck" and at.x >= rect.position.x + 13.5 and at.x <= rect.end.x - 13.5 and absf(at.y - rect.position.y) <= 2:
			return true
	return false

static func open_space(m: ScrapMission, rect: Rect2) -> bool:
	for surface: Dictionary in m.terrain:
		if not surface["upper"] and rect.intersects(surface["rect"]):
			return false
	return true

static func check_door(m: ScrapMission, room: Dictionary, gate: Rect2, check: Callable, desc: String) -> void:
	var floor_y: float = room["floor_y"]
	var x: float = gate.get_center().x
	var corridor: Rect2 = Rect2(x - 24, floor_y - ScrapPilot.BODY_HEIGHT - 1, 48, ScrapPilot.BODY_HEIGHT)
	check.call(gate.size.y == 112 and open_space(m, corridor), desc + "unobstructed horizontal doorway at " + str(gate))
	check.call(has_footing(m, Vector2(x - 24, floor_y)) and has_footing(m, Vector2(x + 24, floor_y)),
		desc + "level floor on both sides of doorway")

static func check_climb(m: ScrapMission, a: Dictionary, b: Dictionary, gate: Rect2, jump: float, check: Callable, desc: String) -> void:
	var lower: Dictionary = a if float(a["floor_y"]) > float(b["floor_y"]) else b
	var upper: Dictionary = b if lower == a else a
	var floor_y: float = lower["floor_y"]
	var upper_y: float = upper["floor_y"]
	var lift: Dictionary = {}
	for item: Dictionary in m.elevators:
		var top: Vector2 = item["to"]
		if is_equal_approx(top.y, upper_y) and absf(top.x - gate.get_center().x) < gate.size.x * 0.5:
			lift = item
			break
	check.call(not lift.is_empty(), desc + "lift at upward exit")
	if lift.is_empty():
		return
	var base: Vector2 = lift["from"]
	var landing: Vector2 = lift["to"]
	var width: float = lift["width"]
	var sweep: Rect2 = Rect2(landing.x - 14, landing.y - ScrapPilot.BODY_HEIGHT,
		28, base.y - landing.y + ScrapPilot.BODY_HEIGHT)
	check.call(width >= 96 and width <= 128 and absf(base.y - floor_y) <= 4 and open_space(m, sweep),
		desc + "unobstructed continuous elevator and pilot clearance")
	check.call(absf(landing.x - gate.get_center().x) + width / 2 <= gate.size.x / 2 and has_footing(m, Vector2(base.x, floor_y)),
		desc + "lift fits throat and boards from a floor")
	var pads: Array = m.jump_pads.filter(func(pad: Dictionary) -> bool: return pad["zone"] == lift["zone"] and pad.get("shaft",false))
	check.call(pads.size() == 1 and has_footing(m, pads[0]["at"]), desc + "stock pilot can step onto pad")
	var steps: Array[Rect2] = []
	for item: Dictionary in m.terrain:
		var rect: Rect2 = item["rect"]
		if item.get("shaft_step", false) and item["zone"] == lift["zone"] and absf(rect.get_center().x - gate.get_center().x) < 100:
			steps.append(rect)
	steps.sort_custom(func(first: Rect2, second: Rect2) -> bool: return first.position.y > second.position.y)
	var previous: Rect2 = Rect2(gate.position.x, floor_y, gate.size.x, 1)
	for step: Rect2 in steps:
		var rise: float = previous.position.y - step.position.y
		var overlap: float = minf(previous.end.x, step.end.x) - maxf(previous.position.x, step.position.x)
		check.call(rise > 0 and rise <= minf(jump, 54) and overlap >= 27, desc + "reachable step spacing and full pilot footprint")
		previous = step
	check.call(not steps.is_empty() and is_equal_approx(previous.position.y, upper_y)
		and gate.end.x - previous.end.x <= 20, desc + "steps lead onto upper deck")
	# At the top stop, ROOK can cross the entire floor opening on the
	# parked lift and final stair, and step off on either side.
	var left_lip: float = landing.x - width * 0.5 - gate.position.x
	var middle_gap: float = previous.position.x - (landing.x + width * 0.5)
	check.call(left_lip <= 26 and middle_gap <= 26 and gate.end.x - previous.end.x <= 26
		and has_footing(m, Vector2(gate.position.x - 16, upper_y))
		and has_footing(m, Vector2(gate.end.x + 16, upper_y)), desc + "stock ROOK crosses both upper deck lips via the lift and last stair")

static func check_perches(m: ScrapMission, zone: int, jump: float, check: Callable, desc: String) -> void:
	var platforms: Array[Rect2] = []
	var reachable: Array[Rect2] = []
	for item: Dictionary in m.terrain:
		if item["zone"] != zone:
			continue
		var rect: Rect2 = item["rect"]
		if item["style"] == "deck":
			reachable.append(rect)
		elif item["style"] in ["grate", "container", "viaduct"]:
			platforms.append(rect)
	var progressed: bool = true
	while progressed:
		progressed = false
		for target: Rect2 in platforms.duplicate():
			for origin: Rect2 in reachable:
				var rise: float = origin.position.y - target.position.y
				var gap: float = maxf(origin.position.x - target.end.x, target.position.x - origin.end.x)
				if rise >= -24 and rise <= minf(jump, 54) and gap <= 32:
					reachable.append(target)
					platforms.erase(target)
					progressed = true
					break
	check.call(platforms.is_empty(), desc + "every grate and refuge reachable with stock ROOK")

static func check_objects(m: ScrapMission, check: Callable, desc: String) -> void:
	var cores: int = 0
	var walls: int = 0
	var occupied_cores: Array[Rect2] = []
	for item: Dictionary in m.destructibles:
		var zone: int = item["zone"]
		var room: Dictionary = m.sectors[zone]
		var rect: Rect2 = item["rect"]
		check.call(Rect2(room["rect"]).encloses(rect), desc + "room contains destructible")
		if item["kind"] == "power_core":
			cores += 1
			check.call(room["kind"] == "SABOTAGE" and item["hp"] == 110, desc + "sabotage target")
			for prior: Rect2 in occupied_cores:
				check.call(not rect.grow(13).intersects(prior), desc + "separate cores with firing clearance")
			occupied_cores.append(rect)
			check.call(has_firing_lane(m, zone, rect), desc + "standing ROOK has a clear firing lane to each core")
		elif item["kind"] == "fragile_wall":
			walls += 1
	check.call(cores in [2, 3] and walls == 1 and m.warp_pylons.size() == 6, desc + "core, vault and pylon counts")
	for source: Dictionary in m.warp_pylons:
		var paired: bool = false
		for destination: Dictionary in m.warp_pylons:
			if destination["at"] == source["target"] and destination["target"] == source["at"]:
				paired = true
		var at: Vector2 = source["at"]
		var hull: Rect2 = Rect2(at - Vector2(14, 59), Vector2(28, 58))
		check.call(paired and has_footing(m, at) and open_space(m, hull), desc + "grounded return pylon pair")
		for device: Dictionary in m.destructibles:
			check.call(not Rect2(device["rect"]).intersects(hull), desc + "clear warp landing")
		for hazard: Dictionary in m.hazards:
			var plume: Rect2 = Rect2(Vector2(hazard["at"]) - Vector2(float(hazard["width"]) / 2, hazard["height"]),
				Vector2(hazard["width"], hazard["height"]))
			check.call(not plume.intersects(hull), desc + "warp landing outside hazard")

static func has_firing_lane(m: ScrapMission, zone: int, target: Rect2) -> bool:
	var floor_y: float = m.sectors[zone]["floor_y"]
	var bounds: Rect2 = m.sectors[zone]["rect"]
	for distance: float in [52.0, 80.0, 112.0]:
		for side: float in [-1.0, 1.0]:
			var x: float = target.get_center().x + side * distance
			var feet: Vector2 = Vector2(x, floor_y)
			var body: Rect2 = Rect2(x - 14, floor_y - 59, 28, 59)
			var shot: Rect2 = Rect2(minf(x, target.get_center().x), floor_y - 33, distance, 2)
			if not bounds.encloses(body) or not has_footing(m, feet) or not open_space(m, body) or not open_space(m, shot):
				continue
			var clear: bool = true
			for item: Dictionary in m.destructibles:
				var obstacle: Rect2 = item["rect"]
				if obstacle != target and (body.intersects(obstacle) or shot.intersects(obstacle)):
					clear = false
			if clear:
				return true
	return false
