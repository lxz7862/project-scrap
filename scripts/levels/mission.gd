class_name ScrapMission
extends Resource

@export var code: String
@export var length := 7616
@export var deck_y := 296
@export var sectors: Array[Dictionary]
@export var terrain: Array[Dictionary]
@export var biome := ""
@export var hazards: Array[Dictionary] = []
@export var district_number := 0
@export var field_theme := -1
@export var signs: Array[Dictionary]
@export var caches: Array[Dictionary]
@export var repair_points: Array[float]
@export var graph_repair_points: Array[Vector2] = []
@export var welder_points: Array[Vector2]
@export var emergency_exits: Array[Vector2]
@export var fast_relay := false
@export var is_procedural := false
@export var depth := 1
@export var is_room_graph: bool = false
@export var topology: String = ""
@export var elevators: Array[Dictionary] = []
@export var jump_pads: Array[Dictionary] = []
@export var destructibles: Array[Dictionary] = []
@export var warp_pylons: Array[Dictionary] = []

@export var conveyors: Array[Dictionary] = []
@export var wind_zones: Array[Dictionary] = []
@export var ice_spans: Array[Dictionary] = []
@export var laser_barriers: Array[Dictionary] = []
@export var low_grav_zones: Array[Dictionary] = []
@export var chasms: Array[Dictionary] = []

func contains_field(zones: Array[Dictionary], point: Vector2) -> bool:
	for field: Dictionary in zones:
		if Rect2(field["rect"]).has_point(point):
			return true
	return false

func gravity_scale_at(point: Vector2) -> float:
	for zone: Dictionary in low_grav_zones:
		if Rect2(zone["rect"]).has_point(point):
			return float(zone["gravity_scale"])
	return 1.0

func room_index_at(point: Vector2, previous: int = -1) -> int:
	if previous >= 0 and previous < sectors.size():
		var prior: Rect2 = sectors[previous]["rect"]
		if prior.grow(3.0).has_point(point):
			return previous
	var nearest: int = -1
	var shortest: float = INF
	for i in range(sectors.size()):
		var room: Rect2 = sectors[i]["rect"]
		if room.has_point(point):
			return i
		var distance: float = point.distance_squared_to(point.clamp(room.position, room.end))
		if distance < shortest:
			nearest = i
			shortest = distance
	return nearest
