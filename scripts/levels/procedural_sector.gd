class_name ScrapProcedural
extends RefCounted

const BIOMES: Dictionary = {"SEC-01": "foundry", "SEC-02": "viaduct", "SEC-03": "cryo", "SEC-04": "convoy", "SEC-05": "orbital"}
const BOSSES: Dictionary = {"foundry": "warden", "viaduct": "valkyrie", "cryo": "helios", "convoy": "dreadnought", "orbital": "seraph"}
const HAZARDS: Dictionary = {"foundry": "slag_vent", "viaduct": "arc_pylon", "cryo": "cryo_geyser", "orbital": "orbital_column"}
const ROSTERS: Dictionary = {
	"convoy": [["bulwark", "aegis_guard"], ["mortar", "sentry"], ["rivet", "kite", "stalker"]],
	"orbital": [["aegis_guard", "kite"], ["wasp", "sentry"], ["stalker", "mortar", "wasp"]],
	"foundry": [["rivet", "stalker", "bulwark"], ["sentry", "mortar"], ["wasp", "stalker", "rivet"]],
	"viaduct": [["stalker", "aegis_guard"], ["kite", "sentry", "mortar"], ["wasp", "kite", "stalker"]],
	"cryo": [["aegis_guard", "stalker", "bulwark"], ["mortar", "sentry"], ["wasp", "aegis_guard", "stalker"]],
}
const RARE_CACHE: Array = ["plasma_lance", "dragon_booster", "back_rail", "micro_missile", "scatter", "kite_booster", "bulwark_core"]
const ADVANCED_CACHE: Array = ["stalker_legs", "aegis_arms", "mortar_pod", "valkyrie_booster", "helios_core", "cryo_lance"]
const ROOM_HEIGHT: float = 416.0
const FLOOR_THICKNESS: float = 16.0
const DOOR_HEIGHT: float = 112.0
const SHAFT_WIDTH: float = 208.0

# Step weights are east, up, down and west. West can turn a corner after a
# change of level. Grid coordinates and world origins remain independent.
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]
const BIASES: Dictionary = {
	"foundry": [5, 4, 4, 3], "viaduct": [12, 3, 3, 2], "cryo": [3, 5, 12, 2],
	"convoy": [10, 3, 3, 3], "orbital": [3, 15, 1, 2],
}
# Each column lists the deck tiers it carries, in units of one stock jump.
const LAYOUTS: Dictionary = {
	"twin_overpass": [[1], [2], [2,4], [2,4], [2], [1]],
	"sunken_bridges": [[1,3], [2,3], [3], [1], [2], [1,3]],
	"pyramid": [[1], [2], [3], [4], [3], [2], [1]],
	"sniper_nests": [[1,4], [2,3], [1], [2,4], [3,4]],
	"split_catwalk": [[1,3], [2,4], [1,4], [1,3], [2,3]],
	"central_island": [[1], [2], [3,5], [3,5], [2], [1]],
	"shuttle_docks": [[1,2], [2], [3], [1,3], [2,4]],
	"twin_towers": [[1,3,5], [2,4], [1], [2,4], [1,3,5]],
	"freight_maze": [[1], [1,2], [3], [1,2], [2,3], [1]],
	"reactor_hex": [[2,4], [1,3], [2,5], [2,5], [1,3], [2,4]],
	"crane_walk": [[1], [2,4], [3,4], [4], [2,4], [1]],
	"switchyard": [[2], [1,2], [1,3], [2], [3], [2,4]],
	"spillway": [[1,4], [3], [2], [1], [2], [1,3]],
	"tender_gantry": [[1,3], [2,4], [3,4], [4], [3], [2]],
	"signal_loft": [[1], [2], [1,3], [2,4], [1,5], [2,4]],
	"prism_gallery": [[1,3], [2,4], [3,5], [2,4], [1,3]],
	"coolant_vault": [[1,2], [3], [2,4], [1,4], [2,3]],
	"cargo_balconies": [[1,3], [2], [1,2], [3], [2,4], [1]],
}

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var mission: ScrapMission = ScrapMission.new()
var widths: Array[float] = []
var origins: Array[float] = []
var first_column: int = 0

static func generate(sector_code: String, depth: int = 1, seed_override: int = 0) -> ScrapMission:
	var builder: ScrapProcedural = ScrapProcedural.new()
	if seed_override == 0:
		builder.rng.randomize()
	else:
		builder.rng.seed = seed_override
	return builder.build(sector_code, depth)

func build(sector_code: String, depth: int) -> ScrapMission:
	mission.code = sector_code
	mission.biome = BIOMES.get(sector_code, "foundry")
	mission.district_number = BIOMES.keys().find(sector_code) + 1
	mission.field_theme = 1 if mission.biome == "viaduct" else -1
	mission.fast_relay = true
	mission.is_procedural = true
	mission.is_room_graph = true
	mission.depth = maxi(1, depth)
	var path: Array[Vector2i] = []
	var branches: Array[Dictionary] = []
	while branches.size() < 3:
		path = grow_path(rng.randi_range(6, 8))
		branches = grow_branches(path)
	var cells: Array[Vector2i] = path.duplicate()
	var last_column: int = 0
	for branch: Dictionary in branches:
		cells.append(branch["grid"])
	for grid: Vector2i in cells:
		first_column = mini(first_column, grid.x)
		last_column = maxi(last_column, grid.x)
	var extent: float = 0.0
	for column: int in range(first_column, last_column + 1):
		origins.append(extent)
		var width: float = rng.randi_range(64, 76) * 16.0
		if mission.biome in ["convoy", "viaduct"]:
			width += 160
		widths.append(width)
		extent += width
	mission.length = roundi(extent)
	var objective_kinds: Array[String] = ["SABOTAGE", "ELITE_HUNT"]
	if rng.randi() % 2:
		objective_kinds.reverse()
	for i: int in range(path.size() - 1):
		var kind: String = "BRIDGE"
		if i == 0:
			kind = "ENTRY"
		elif i == 2 or i == path.size() - 2:
			kind = objective_kinds[0 if i == 2 else 1]
		elif i == branches[0]["junction"]:
			kind = "HUB"
		elif path[i-1].y != path[i].y or path[i+1].y != path[i].y:
			kind = "SHAFT"
		make_room(path[i], kind)
	var branch_kinds: Array[String] = ["VAULT", "SANCTUARY", pick(["SMUGGLER", "TRIAL"])]
	for i: int in range(branches.size()):
		make_room(branches[i]["grid"], branch_kinds[i])
	make_room(path.back(), "BOSS")
	for i: int in range(path.size() - 2):
		connect_rooms(i, i + 1)
	connect_rooms(path.size() - 2, mission.sectors.size() - 1)
	for i: int in range(branches.size()):
		connect_rooms(branches[i]["junction"], path.size() - 1 + i)
	if mission.biome == "foundry":
		for i: int in range(1, path.size() - 3):
			for j: int in range(i + 2, path.size() - 1):
				if (path[i] - path[j]).length_squared() == 1 and rng.randf() < 0.5:
					connect_rooms(i, j)
	var signature: PackedStringArray = []
	for room: Dictionary in mission.sectors:
		signature.append("%s/%s" % [room["grid"], room["neighbors"]])
	mission.topology = "|".join(signature)
	for i: int in range(mission.sectors.size()):
		build_room(i)
	for i: int in range(branches.size()):
		link_pylons(path.size() - 1 + i, branches[i]["junction"], i)
	return mission

func grow_path(length: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = [Vector2i.ZERO]
	var bias: Array = BIASES[mission.biome]
	var changed_row: bool = false
	for i: int in range(1, length):
		var directions: Array[Vector2i] = []
		var weights: PackedFloat32Array = []
		var current: Vector2i = path.back()
		for d: int in range(DIRECTIONS.size()):
			var direction: Vector2i = DIRECTIONS[d]
			var next: Vector2i = current + direction
			if mission.biome in ["viaduct", "convoy"] and next == Vector2i.DOWN:
				continue
			if path.has(next) or (direction == Vector2i.LEFT and (i < 3 or path[i-2].y == current.y)):
				continue
			if i == length - 1 and not changed_row and direction.y == 0:
				continue
			directions.append(direction)
			weights.append(bias[d])
		if directions.is_empty():
			return []
		var step: Vector2i = directions[rng.rand_weighted(weights)]
		changed_row = changed_row or step.y != 0
		path.append(current + step)
	if mission.biome == "orbital":
		var apex: Vector2i = path.back()
		if apex.y >= 0:
			return []
		for cell: Vector2i in path:
			if cell.y < apex.y:
				return []
	return path

func grow_branches(path: Array[Vector2i]) -> Array[Dictionary]:
	var used: Array[Vector2i] = path.duplicate()
	var result: Array[Dictionary] = []
	var remaining: Array[int] = []
	for i: int in range(1, path.size() - 1):
		remaining.append(i)
	while not remaining.is_empty() and result.size() < 3:
		var junction: int = remaining.pop_at(rng.randi_range(0, remaining.size() - 1))
		var options: Array[Vector2i] = []
		for direction: Vector2i in DIRECTIONS:
			var candidate: Vector2i = path[junction] + direction
			if mission.biome in ["viaduct", "convoy"] and candidate == Vector2i.DOWN:
				continue
			if not used.has(candidate):
				options.append(candidate)
		if options.is_empty():
			continue
		var cell: Vector2i = options[rng.randi_range(0, options.size() - 1)]
		used.append(cell)
		result.append({"grid": cell, "junction": junction})
	return result

func pick(options: Array) -> String:
	return str(options[rng.randi_range(0, options.size() - 1)])

func make_room(grid: Vector2i, kind: String) -> void:
	var height: float = 512.0 if mission.biome == "orbital" else ROOM_HEIGHT
	var top: float = mission.deck_y + FLOOR_THICKNESS + (grid.y - 1) * height
	var rect: Rect2 = Rect2(origins[grid.x - first_column], top, widths[grid.x - first_column], height)
	var floor_y: float = rect.end.y - FLOOR_THICKNESS
	mission.sectors.append({"rect": rect, "grid": grid, "grid_x": grid.x, "grid_y": grid.y,
		"kind": kind, "label": "room_" + kind.to_lower(), "floor_y": floor_y,
		"bounds": Vector2(rect.position.x + 16, rect.end.x - 16),
		"spawn": Vector2(rect.position.x + 72, floor_y - 1),
		"neighbors": [], "gates": [], "squads": [], "locked": kind in ["SABOTAGE","ELITE_HUNT","BOSS"]})

func connect_rooms(a: int, b: int) -> void:
	var room: Dictionary = mission.sectors[a]
	var next: Dictionary = mission.sectors[b]
	var rect: Rect2 = room["rect"]
	var other: Rect2 = next["rect"]
	var gate: Rect2
	if rect.position.y == other.position.y:
		gate = Rect2(maxf(rect.position.x, other.position.x) - 8, float(room["floor_y"]) - DOOR_HEIGHT, 16, DOOR_HEIGHT)
	else:
		# Offset successive throats so lifts always start over a solid landing.
		var lower: Dictionary = room if rect.position.y > other.position.y else next
		var boundary_y: float = maxf(rect.position.y, other.position.y)
		var x: float = rect.get_center().x + (-120 if posmod(lower["grid_y"], 2) == 0 else 120)
		gate = Rect2(x - SHAFT_WIDTH * 0.5, boundary_y - 8, SHAFT_WIDTH, 16)
	room["neighbors"].append(b)
	next["neighbors"].append(a)
	room["gates"].append(gate)
	next["gates"].append(gate)

func surface(zone: int, rect: Rect2, style: String, upper: bool = false) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	mission.terrain.append({"zone": zone, "rect": rect, "style": style, "upper": upper})

func build_room(zone: int) -> void:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	var kind: String = room["kind"]
	var gap: Rect2 = Rect2()
	if mission.biome in ["viaduct", "convoy"] and kind not in ["BOSS", "VAULT", "SANCTUARY", "SMUGGLER", "TRIAL"]:
		gap = deck_gap(zone)
	for top: bool in [false, true]:
		var boundary: float = rect.position.y if top else rect.end.y
		var holes: Array[Rect2] = []
		for gate: Rect2 in room["gates"]:
			if gate.size.x <= gate.size.y or not is_equal_approx(gate.get_center().y, boundary):
				continue
			holes.append(gate)
			if top:
				build_shaft(zone, gate, floor_y)
		if top and mission.biome == "viaduct":
			continue
		if not top and gap.has_area():
			holes.append(gap)
		holes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
		var cursor: float = rect.position.x
		var y: float = boundary if top else floor_y
		for opening: Rect2 in holes:
			surface(zone, Rect2(cursor, y, opening.position.x - cursor, FLOOR_THICKNESS), "roof" if top else "deck")
			cursor = opening.end.x
		surface(zone, Rect2(cursor, y, rect.end.x - cursor, FLOOR_THICKNESS), "roof" if top else "deck")
	for west in [true, false]:
		var boundary: float = rect.position.x if west else rect.end.x
		var end_y: float = floor_y
		for gate: Rect2 in room["gates"]:
			if gate.size.x < gate.size.y and is_equal_approx(gate.get_center().x, boundary):
				end_y = gate.position.y
		surface(zone, Rect2(boundary if west else boundary - 8, rect.position.y + 16, 8, end_y - rect.position.y - 16), "wall")
	if kind == "BOSS":
		boss_room(zone)
		if mission.biome == "orbital":
			add_flux_field(zone, rect, floor_y)
		return
	if kind in ["VAULT", "SANCTUARY"]:
		branch_room(zone)
		return
	if kind != "SMUGGLER":
		build_interior(zone)
	if kind in ["TRIAL", "SMUGGLER"]:
		# Reserve one uninterrupted floor segment for the console, cache and both waves.
		var platform: Rect2 = Rect2()
		for piece: Dictionary in mission.terrain:
			var bounds: Rect2 = piece["rect"]
			if piece["zone"] == zone and piece["style"] == "deck" and bounds.size.x > platform.size.x:
				platform = bounds
		room["event_at"] = Vector2(platform.get_center().x, floor_y)
		return
	build_sector_devices(zone, gap)
	if kind == "SABOTAGE":
		var core_count: int = rng.randi_range(2, 3)
		var throats: int = 0
		for gate: Rect2 in room["gates"]:
			if gate.size.x > gate.size.y:
				throats += 1
		if throats > 1:
			core_count = 2
		for i in range(core_count):
			var offset: float = 120 + i * (rect.size.x - 240) / (core_count - 1)
			add_destructible(zone, "power_core", free_device_x(zone, offset), Vector2(26, 50), 110)
	if kind != "SABOTAGE":
		var at: float = clear_floor_x(zone, rect.size.x - 140)
		add_destructible(zone, pick(["scrap_crate", "cover_barricade"]), at, Vector2(38, 32), 55)
	if zone <= 2 and mission.biome in ["foundry", "viaduct", "cryo"]:
		add_hazard(zone, HAZARDS[mission.biome], Vector2(free_device_x(zone, 214), floor_y), Vector2(52,76), 3.8)
	if zone == 0:
		sign_at(Vector2(rect.position.x + 120, floor_y), "%s  DEPTH %d" % [mission.code, mission.depth])
	room["squads"] = squads_for(zone)

# Leave both lift lanes, both door aprons and their step-off space clear.
func interior_bays(zone: int) -> Array[Vector2]:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var shafts: Array[Rect2] = []
	for gate: Rect2 in room["gates"]:
		if gate.size.x > gate.size.y:
			shafts.append(gate)
	shafts.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	var result: Array[Vector2] = []
	var cursor: float = rect.position.x + 54
	for shaft: Rect2 in shafts:
		if shaft.position.x - 38 - cursor >= 115:
			result.append(Vector2(cursor, shaft.position.x - 38))
		cursor = maxf(cursor, shaft.end.x + 38)
	if rect.end.x - 54 - cursor >= 115:
		result.append(Vector2(cursor, rect.end.x - 54))
	return result

func deck_gap(zone: int) -> Rect2:
	var room: Dictionary = mission.sectors[zone]
	# A sky gap may only open onto empty sky. Never let a pit bypass a
	# locked objective or masquerade as a route into another room below.
	for other: Dictionary in mission.sectors:
		if other["grid"] == Vector2i(room["grid"]) + Vector2i.DOWN:
			return Rect2()
	var bays: Array[Vector2] = interior_bays(zone)
	if bays.is_empty():
		return Rect2()
	var best: Vector2 = bays[0]
	for bay: Vector2 in bays:
		if bay.y - bay.x > best.y - best.x:
			best = bay
	var width: float = 104.0 if mission.biome == "viaduct" else 74.0
	if best.y - best.x < width + 160:
		return Rect2()
	var x: float = roundf(lerpf(best.x + 74, best.y - width - 74, rng.randf_range(0.32, 0.68)))
	var gap: Rect2 = Rect2(x, room["floor_y"], width, 80)
	room["gap"] = gap
	mission.chasms.append({"zone": zone, "rect": gap})
	return gap

func build_interior(zone: int) -> void:
	var room: Dictionary = mission.sectors[zone]
	var floor_y: float = room["floor_y"]
	var layout: String = pick(LAYOUTS.keys())
	var columns: Array = LAYOUTS[layout].duplicate()
	if rng.randi() % 2:
		columns.reverse()
	room["layout"] = layout
	var step_height: float = rng.randi_range(38, 47)
	for span: Vector2 in interior_bays(zone):
		var count: int = mini(columns.size(), maxi(2, floori((span.y - span.x) / 78.0)))
		var spacing: float = (span.y - span.x) / count
		var previous: Array = []
		for i: int in range(count):
			var index: int = roundi(i * (columns.size() - 1.0) / (count - 1))
			if count <= 3 and i == count - 1:
				index = floori(columns.size() * 0.5)
			var column: Array = columns[index]
			var center: float = span.x + spacing * (i + 0.5) + rng.randi_range(-3, 3)
			var width: float = spacing - rng.randi_range(8, 18)
			var last: int = 0
			for tier: int in column:
				# A small service stair under an isolated high shelf guarantees
				# that even a partial layout in a narrow shaft bay is playable.
				for level: int in range(last + 1, tier):
					if previous.has(level):
						continue
					var side: float = -1.0 if level % 2 == 1 else 1.0
					var stair_x: float = center - width * 0.12 if previous.has(level - 1) else center + side * width * 0.12
					surface(zone, Rect2(roundf(stair_x - width * 0.39), floor_y - level * step_height, roundf(width * 0.78), 8), "grate", true)
				var style: String = "container" if mission.biome == "convoy" and tier <= 2 else "viaduct" if mission.biome == "viaduct" else "grate"
				var thickness: float = 25.0 if style == "container" else 10.0
				surface(zone, Rect2(roundf(center - width * 0.5), floor_y - tier * step_height, roundf(width), thickness), style, true)
				last = tier
			previous = column

func add_hazard(zone: int, kind: String, at: Vector2, size: Vector2, period: float) -> Dictionary:
	var data: Dictionary = {"zone": zone, "kind": kind, "at": at, "width": size.x, "height": size.y,
		"period": period, "phase": rng.randf() * period}
	mission.hazards.append(data)
	return data

func add_flux_field(zone: int, room_rect: Rect2, floor_y: float) -> void:
	var width: float = roundf(room_rect.size.x * 0.58)
	var area: Rect2 = Rect2(room_rect.get_center().x - width * 0.5, room_rect.position.y + 18, width, floor_y - room_rect.position.y - 16)
	mission.low_grav_zones.append({"zone": zone, "rect": area, "at": Vector2(area.get_center().x, floor_y), "gravity_scale": 0.58})

func build_sector_devices(zone: int, gap: Rect2) -> void:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	var deck: Rect2 = Rect2()
	for terrain: Dictionary in mission.terrain:
		if terrain["zone"] != zone or terrain["style"] != "deck":
			continue
		var area: Rect2 = terrain["rect"]
		if area.size.x > deck.size.x:
			deck = area
	var width: float = minf(240, deck.size.x - 80)
	var strip: Rect2 = Rect2(deck.get_center().x - width * 0.5, floor_y - 3, width, 8)
	match mission.biome:
		"foundry":
			var speed: float = 68.0 if rng.randi() % 2 else -68.0
			mission.conveyors.append({"zone": zone, "rect": strip, "speed": speed})
		"viaduct":
			var x: float = gap.get_center().x if gap.has_area() else deck.get_center().x
			var at: Vector2 = Vector2(x, floor_y)
			mission.wind_zones.append({"zone": zone, "at": at, "rect": Rect2(x - 42, floor_y - 180, 84, 180)})
			if gap.has_area():
				mission.jump_pads.append({"zone": zone, "at": Vector2(gap.position.x - 35, floor_y), "width": 38.0})
				mission.elevators.append({"zone": zone, "from": Vector2(gap.position.x - 28, floor_y - 10),
					"to": Vector2(gap.end.x + 28, floor_y - 10), "width": 84.0})
		"cryo":
			mission.ice_spans.append({"zone": zone, "rect": strip})
			if room["kind"] == "SABOTAGE":
				var x: float = free_device_x(zone, rect.size.x * 0.50)
				var at: Vector2 = Vector2(x, floor_y)
				mission.laser_barriers.append({"zone": zone, "rect": Rect2(x - 8, floor_y - 130, 16, 130),
					"kind": "laser_gate", "at": at, "width": 16.0, "height": 130.0,
					"period": 2.9, "phase": rng.randf() * 2.9})
		"convoy":
			if gap.has_area():
				var at: Vector2 = Vector2(gap.get_center().x, floor_y + 24)
				surface(zone, Rect2(gap.position.x, at.y, gap.size.x, 8), "viaduct", true)
				add_hazard(zone, "live_rail", at, Vector2(gap.size.x, 84), 3.6)
			var gantry: Dictionary = add_hazard(zone, "gantry_sweep", Vector2(deck.get_center().x - 76, floor_y),
				Vector2(22, 158), 5.6)
			gantry["sweep_distance"] = 152.0
		"orbital":
			add_flux_field(zone, rect, floor_y)
			add_hazard(zone, "orbital_column", Vector2(free_device_x(zone, rect.size.x * 0.7), floor_y), Vector2(40, 288), 4.4)

func build_shaft(zone: int, gate: Rect2, floor_y: float) -> void:
	var center: float = gate.get_center().x
	var upper_floor: float = gate.get_center().y - FLOOR_THICKNESS
	var lift_x: float = center - 45
	mission.elevators.append({"from": Vector2(lift_x, floor_y - 3), "to": Vector2(lift_x, upper_floor),
		"width": 100.0, "zone": zone})
	mission.jump_pads.append({"shaft": true, "at": Vector2(center + 48, floor_y), "width": 44.0, "zone": zone})
	var rise: float = floor_y - upper_floor
	var count: int = ceili(rise / 50.0)
	for step in range(1, count + 1):
		var x: float = center + (20 if step % 2 else 31)
		var height: float = roundf(floor_y - rise * step / count)
		surface(zone, Rect2(x, height, 70, 8), "grate", true)
		mission.terrain.back()["shaft_step"] = true

func sign_at(at: Vector2, label: String, amber: bool = false) -> void:
	mission.signs.append({"at": at, "text": label, "amber": amber})

func clear_floor_x(zone: int, offset: float) -> float:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var x: float = clampf(rect.position.x + offset, rect.position.x + 48, rect.end.x - 48)
	var candidates: Array[float] = [x]
	var exclusions: Array[Vector2] = []
	for gate: Rect2 in room["gates"]:
		if gate.size.x <= gate.size.y:
			continue
		var span: Vector2 = Vector2(gate.position.x - 36, gate.end.x + 36)
		candidates.append(span.x)
		candidates.append(span.y)
		exclusions.append(span)
	if room.has("gap"):
		var gap: Rect2 = room["gap"]
		var span: Vector2 = Vector2(gap.position.x - 36, gap.end.x + 36)
		exclusions.append(span)
		candidates.append(span.x)
		candidates.append(span.y)
	var best: float = rect.position.x + 48
	var nearest: float = INF
	for candidate: float in candidates:
		if candidate < rect.position.x + 48 or candidate > rect.end.x - 48:
			continue
		var available: bool = true
		for span: Vector2 in exclusions:
			if candidate > span.x and candidate < span.y:
				available = false
		if available and absf(candidate - x) < nearest:
			best = candidate
			nearest = absf(candidate - x)
	return best

func free_device_x(zone: int, offset: float) -> float:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	var best: float = clear_floor_x(zone, offset)
	var score: float = INF
	for x in range(int(rect.position.x + 48), int(rect.end.x - 47), 8):
		if absf(clear_floor_x(zone, x - rect.position.x) - x) > 0.1:
			continue
		var cost: float = absf(x - rect.position.x - offset)
		for obj: Dictionary in mission.destructibles:
			if obj["zone"] != zone:
				continue
			var obstacle: Rect2 = obj["rect"]
			var separation: float = absf(obstacle.get_center().x - x)
			cost += 12.0 * maxf(0.0, 96.0 - separation)
			if separation < obstacle.size.x / 2 + 27:
				cost += 10000
		for terminal: Vector2 in mission.welder_points + mission.emergency_exits + mission.graph_repair_points:
			if terminal.distance_to(Vector2(x, floor_y)) < 88:
				cost += 1000
		if room.has("event_at") and Vector2(room["event_at"]).distance_to(Vector2(x, floor_y)) < 100:
			cost += 10000
		for device: Dictionary in mission.warp_pylons + mission.hazards + mission.laser_barriers:
			var clearance: float = float(device.get("width", 52)) * 0.5 + 48 + absf(float(device.get("sweep_distance", 0)))
			if Vector2(device["at"]).distance_to(Vector2(x, floor_y)) < clearance:
				cost += 1000
		if cost < score:
			best = x
			score = cost
	return best

func add_destructible(zone: int, kind: String, x: float, size: Vector2, hp: int) -> void:
	var y: float = mission.sectors[zone]["floor_y"]
	mission.destructibles.append({"zone": zone, "kind": kind, "hp": hp,
		"rect": Rect2(Vector2(x - size.x / 2, y - size.y), size)})

func branch_room(zone: int) -> void:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	if room["kind"] == "VAULT":
		var pool: Array = RARE_CACHE.duplicate()
		if mission.biome != "foundry":
			pool.append_array(ADVANCED_CACHE)
		var gate: Rect2 = room["gates"][0]
		var cache_x: float = clear_floor_x(zone, rect.size.x * 0.75)
		if gate.size.x > gate.size.y:
			cache_x = rect.end.x - 72
			var wall_x: float = rect.end.x - 148
			surface(zone, Rect2(wall_x - 8, rect.position.y + 16, 16, floor_y - DOOR_HEIGHT - rect.position.y - 16), "wall")
			add_destructible(zone, "fragile_wall", wall_x, Vector2(16, DOOR_HEIGHT), 85)
		else:
			var x: float = gate.get_center().x + (26 if gate.get_center().x <= rect.position.x else -26)
			add_destructible(zone, "fragile_wall", x, Vector2(16, DOOR_HEIGHT), 85)
		var cache: Vector2 = Vector2(cache_x, floor_y - 2)
		mission.caches.append({"weapon": pick(pool), "tier": 2, "at": cache})
		sign_at(cache + Vector2(-50, 2), "RARE CACHE", true)
	else:
		var weld: Vector2 = Vector2(clear_floor_x(zone, 150), floor_y)
		var exit_at: Vector2 = Vector2(clear_floor_x(zone, rect.size.x - 140), floor_y)
		mission.welder_points.append(weld)
		mission.emergency_exits.append(exit_at)
		mission.graph_repair_points.append(Vector2(free_device_x(zone, rect.size.x * 0.56), floor_y))

func link_pylons(branch: int, junction: int, ordinal: int) -> void:
	var leaf: Dictionary = mission.sectors[branch]
	var hub: Dictionary = mission.sectors[junction]
	var a: Vector2 = Vector2(free_device_x(branch, 245), leaf["floor_y"])
	var b: Vector2 = Vector2(free_device_x(junction, 95 if ordinal == 0 else Rect2(hub["rect"]).size.x - 96), hub["floor_y"])
	mission.warp_pylons.append({"zone": branch, "at": a, "target_zone": junction, "target": b})
	mission.warp_pylons.append({"zone": junction, "at": b, "target_zone": branch, "target": a})

func squads_for(zone: int) -> Array:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var roster: Array = ROSTERS[mission.biome]
	var squads: Array = []
	var waves: int = rng.randi_range(2, 3)
	# Spawn a mixed squad across the available deck. Hazard/destructible
	# rectangles are excluded so a wave cannot spawn embedded in cover.
	for wave in range(waves):
		var members: Array = []
		var count: int = rng.randi_range(3, 4) + (1 if mission.depth > 1 and wave == 0 else 0)
		for j in range(count):
			var elite: bool = room["kind"] == "ELITE_HUNT" and wave == 0 and j == 0
			var kind: String = "aegis_guard" if elite else pick(roster[mini(j, 2)])
			var target_x: float = rect.position.x + rect.size.x * (j + 1.0) / (count + 1.0) + rng.randi_range(-22, 22)
			var at: Vector2 = ground_spawn(zone, target_x, members)
			if kind in ["kite", "wasp"]:
				at.y -= rng.randi_range(62, 88)
			members.append([kind, at, "", room["bounds"], elite])
		squads.append([rect.position.x + 96 + wave * 112, members])
	return squads

func ground_spawn(zone: int, target_x: float, members: Array) -> Vector2:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	var best: Vector2 = room["spawn"]
	var lowest: float = INF
	for x in range(int(rect.position.x + 60), int(rect.end.x - 59), 16):
		if absf(clear_floor_x(zone, x - rect.position.x) - x) > 1:
			continue
		var at: Vector2 = Vector2(x, floor_y - 1)
		var body: Rect2 = Rect2(x - 18, at.y - 62, 36, 62)
		var cost: float = absf(x - target_x)
		for item: Dictionary in mission.destructibles:
			if item["zone"] == zone and body.intersects(item["rect"]):
				cost += 10000
		for hazard: Dictionary in mission.hazards:
			if at.distance_to(hazard["at"]) < 50:
				cost += 8000
		for other: Array in members:
			if absf(Vector2(other[1]).x - at.x) < 40:
				cost += 1000
		for platform: Dictionary in mission.terrain:
			if platform["zone"] == zone and body.intersects(platform["rect"]):
				cost += 8000
		if cost < lowest:
			best = at
			lowest = cost
	return best

func boss_room(zone: int) -> void:
	var room: Dictionary = mission.sectors[zone]
	var rect: Rect2 = room["rect"]
	var floor_y: float = room["floor_y"]
	var boss_y: float = floor_y - 1
	if mission.biome in ["cryo", "viaduct", "convoy", "orbital"]:
		var cryo: bool = mission.biome == "cryo"
		for fraction: float in [0.29, 0.69]:
			var x: float = roundf(rect.position.x + rect.size.x * fraction)
			surface(zone, Rect2(x - 78, floor_y - (68 if cryo else 64), 156, 20), "container" if mission.biome == "convoy" else "grate", true)
			var step_x: float = x - 152 if fraction < 0.5 else x + 92
			surface(zone, Rect2(step_x, floor_y - 24, 60, 24), "container", true)
		boss_y = floor_y - (48 if cryo else 93) if mission.biome != "convoy" else floor_y - 1
	else:
		for fraction: float in [0.29, 0.7]:
			surface(zone, Rect2(rect.position.x + rect.size.x * fraction, floor_y - 32, 84, 32), "container", true)
	room["squads"] = [[rect.position.x + 110, [[BOSSES[mission.biome], Vector2(rect.get_center().x, boss_y), ""]]]]
	sign_at(Vector2(rect.end.x - 183, floor_y), "DEEP >>", true)
	sign_at(Vector2(rect.end.x - 95, floor_y), "EXTRACT")
