class_name ScrapField
extends Node2D

const SOLID := 1
const GRATE := 2
const TERRAIN := SOLID | GRATE
const FRAME := Vector2(640, 360)
const FALL_LIMIT := 419.0
const SKY = preload("res://assets/backgrounds/sky.png")
const CITY = preload("res://assets/backgrounds/city.png")
const WORKS = preload("res://assets/backgrounds/works.png")
const MATERIAL = preload("res://assets/tiles/foundry.png")
const FURNACE: Texture2D = preload("res://assets/backgrounds/sec01_furnace_far.png")
const STORM: Array[Texture2D] = [
	preload("res://assets/backgrounds/sec02_storm_sky.png"),
	preload("res://assets/backgrounds/sec02_suspension_mid.png"),
	preload("res://assets/backgrounds/sec02_overpass_near.png"),
]
const CRYO: Array[Texture2D] = [
	preload("res://assets/backgrounds/sec03_abyss_sky.png"),
	preload("res://assets/backgrounds/sec03_turbine_mid.png"),
	preload("res://assets/backgrounds/sec03_conduit_near.png"),
]
const CONVOY: Array[Texture2D] = [
	preload("res://assets/backgrounds/sec04_sunset_sky.png"),
	preload("res://assets/backgrounds/sec04_rail_mountains.png"),
	preload("res://assets/backgrounds/sec04_convoy_near.png"),
]
const ORBITAL: Array[Texture2D] = [
	preload("res://assets/backgrounds/sec05_orbit_stars.png"),
	preload("res://assets/backgrounds/sec05_earth_horizon.png"),
	preload("res://assets/backgrounds/sec05_spire_near.png"),
]
const BIOME_TILES: Dictionary = {
	"convoy": preload("res://assets/tiles/sec04_convoy.png"),
	"orbital": preload("res://assets/tiles/sec05_orbital.png"),
	"foundry": MATERIAL,
	"viaduct": preload("res://assets/tiles/sec02_viaduct.png"),
	"cryo": preload("res://assets/tiles/sec03_cryo.png"),
}
const FACADES := [
	preload("res://assets/backgrounds/foundry_1.png"),
	preload("res://assets/backgrounds/foundry_2.png"),
	preload("res://assets/backgrounds/foundry_3.png"),
	preload("res://assets/backgrounds/foundry_4.png"),
	preload("res://assets/backgrounds/foundry_5.png"),
]
const LIGHT := [
	Color("#edf0f1"), Color("#dcebf2"), Color("#d6bda0"),
	Color("#b2badd"), Color("#dcac9b"),
]
const MATERIAL_ROW := {"deck": 0, "grate": 1, "viaduct": 2, "roof": 3, "container": 4, "rubble": 5}

var mission: ScrapMission
var view := Vector2(320, 214)
var zone := 0
var previous_zone := 0
var facade_mix := 1.0
var light := Color.WHITE
var clock := 0.0
var deck_gaps: Array[Vector2] = []

func _ready() -> void:
	z_index = -2
	var decks: Array[Rect2] = []
	for entry in mission.terrain:
		var solid_deck: bool = not entry.get("upper", false) or (
			entry.get("style", "") == "viaduct" and (entry.has("pylons") or entry["rect"].size.x >= 175)
		)
		build_platform(entry["rect"], entry.get("upper", false), solid_deck)
		if not mission.is_room_graph and entry["style"] == "deck":
			decks.append(entry["rect"])
	for belt: Dictionary in mission.conveyors:
		build_platform(belt["rect"], false, true, float(belt["speed"]))
	decks.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	for i in range(1, decks.size()):
		if decks[i - 1].end.x < decks[i].position.x:
			deck_gaps.append(Vector2(decks[i - 1].end.x, decks[i].position.x))

func build_platform(rect: Rect2, upper: bool, solid_deck: bool = true, belt_speed: float = 0.0) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = SOLID if solid_deck else GRATE
	body.collision_mask = 0
	body.constant_linear_velocity.x = belt_speed
	body.position = rect.get_center()
	var box := RectangleShape2D.new()
	box.size = rect.size
	var shape := CollisionShape2D.new()
	shape.shape = box
	shape.one_way_collision = upper
	body.add_child(shape)
	add_child(body)

func zone_at(x: float) -> int:
	var index := 0
	for i in range(1, mission.sectors.size()):
		var bounds: Vector2 = mission.sectors[i]["bounds"]
		if x < bounds.x - 19:
			break
		index = i
	return index

func theme_at(index: int) -> int:
	return mission.field_theme if mission.field_theme >= 0 else index

func surface_below(point: Vector2, padding := 0.0) -> float:
	var best := INF
	for entry in mission.terrain:
		var area: Rect2 = entry["rect"]
		if point.x < area.position.x + padding or point.x > area.end.x - padding:
			continue
		if area.position.y >= point.y - 3:
			best = minf(best, area.position.y)
	return best

func drop_surface(point: Vector2) -> Vector2:
	var y := surface_below(point, 7)
	if y != INF:
		return Vector2(point.x, y)
	# A frame can break above an empty shaft. Use the closest solid landing.
	for dist in range(12, 181, 12):
		for side in [-1, 1]:
			var x := point.x + float(side * dist)
			y = surface_below(Vector2(x, point.y - 48), 8)
			if y != INF:
				return Vector2(x, y)
	return Vector2(point.x, mission.deck_y)

func update_view(center: Vector2, player_x: float, delta: float, player_position: Vector2 = Vector2.ZERO) -> void:
	view = center
	var target_zone: int = mission.room_index_at(player_position, zone) if mission.is_room_graph else zone_at(player_x)
	if target_zone != zone:
		previous_zone = zone
		zone = target_zone
		facade_mix = 0.0
	facade_mix = minf(1.0, facade_mix + delta * 3.2)
	var target_light: Color = Color.WHITE if mission.is_room_graph else LIGHT[theme_at(zone)]
	light = light.lerp(target_light, 1 - exp(-5 * delta))
	clock += delta
	queue_redraw()

func _draw() -> void:
	var top_left := (view - FRAME * .5).floor()
	var visible := Rect2(top_left - Vector2(15, 15), FRAME + Vector2(30, 30))
	if mission.biome.is_empty():
		draw_industrial_sky(top_left, visible)
		draw_shafts(visible)
	else:
		draw_sector_backdrop(top_left)
		if mission.is_room_graph:
			draw_room_enclosures(visible)
	for entry in mission.terrain:
		if entry.has("pylons"):
			draw_viaduct(entry["rect"], entry["pylons"], visible)
	for entry in mission.terrain:
		var area: Rect2 = entry["rect"]
		if not visible.intersects(area):
			continue
		if mission.biome.is_empty():
			draw_platform(area, entry["style"], visible)
		else:
			draw_sector_platform(area, entry["style"], visible)
		if entry.get("lit_edge", false):
			draw_rect(Rect2(area.position, Vector2(area.size.x, 2)), Color("#9dd3c4"))
			for edge in [area.position.x, area.end.x - 13]:
				draw_rect(Rect2(edge, area.position.y, 13, 3), Color("#f1af6e"))
		if not mission.biome.is_empty():
			draw_biome_edges(area, entry["style"], visible)
	draw_floor_devices(visible)
	for signboard in mission.signs:
		if visible.grow(48).has_point(signboard["at"]):
			draw_marker(signboard["at"], signboard["text"], signboard.get("amber", false))

func draw_floor_devices(visible: Rect2) -> void:
	for belt: Dictionary in mission.conveyors:
		var strip: Rect2 = belt["rect"]
		if not visible.intersects(strip):
			continue
		draw_rect(strip, Color("#293239"))
		draw_line(strip.position, Vector2(strip.end.x, strip.position.y), Color("#dfbb87"), 1)
		var speed: float = belt["speed"]
		var phase: int = floori(fposmod(clock * speed, 14))
		for x: int in range(int(strip.position.x) + phase + 4, int(strip.end.x) - 4, 14):
			var nose: float = x + signf(speed) * 3
			var y: float = strip.position.y + 2
			draw_polyline(PackedVector2Array([Vector2(x,y), Vector2(nose,y+2), Vector2(x,y+4)]), Color("#d59c5f"), 2)
	for ice: Dictionary in mission.ice_spans:
		var strip: Rect2 = ice["rect"]
		if not visible.intersects(strip):
			continue
		strip.position.y += 3
		draw_rect(strip, Color("#568f9d"))
		draw_line(strip.position, Vector2(strip.end.x, strip.position.y), Color("#d2f9fb"), 2)
		for x: int in range(int(strip.position.x)+4, int(strip.end.x)-14, 21):
			var y: float = strip.position.y + 5
			draw_polyline(PackedVector2Array([Vector2(x,y), Vector2(x+7,y), Vector2(x+10,y-2)]), Color("#95d9e4"), 1)

func draw_industrial_sky(top_left: Vector2, visible: Rect2) -> void:
	draw_rect(visible, Color("#142029"))
	draw_texture_rect(SKY, visible, false, light.darkened(.06))
	draw_depth(CITY, top_left, .21, .16, light.darkened(.10))
	draw_depth(WORKS, top_left, .41, .34, light.darkened(.12))
	var old_theme := theme_at(previous_zone)
	var theme := theme_at(zone)
	var interior := lerpf(0.71 if old_theme in [2, 4] else 0.0,
		0.71 if theme in [2, 4] else 0.0, facade_mix)
	if interior > 0:
		draw_rect(visible, Color(.063, .09, .106, interior))
	var facade_tone := light.darkened(.14)
	if old_theme != theme and facade_mix < 1:
		facade_tone.a = 1 - facade_mix
		draw_depth(FACADES[old_theme], top_left, .64, .52, facade_tone)
	facade_tone.a = facade_mix if old_theme != theme else 1.0
	draw_depth(FACADES[theme], top_left, .64, .52, facade_tone)

func draw_sector_backdrop(top_left: Vector2) -> void:
	match mission.biome:
		"foundry":
			draw_texture_rect(SKY, Rect2(top_left, FRAME), false, Color("#9b8c83"))
			draw_panorama(CITY, top_left, 0.16, Color("#99969b"))
			draw_panorama(WORKS, top_left, 0.34, Color("#ac9890"))
			draw_panorama(FURNACE, top_left, 0.54, Color.WHITE)
		"viaduct":
			draw_panorama(STORM[0], top_left, 0.09, Color.WHITE)
			draw_panorama(STORM[1], top_left, 0.31, Color.WHITE)
			draw_panorama(STORM[2], top_left, 0.58, Color.WHITE)
		"cryo":
			draw_panorama(CRYO[0], top_left, 0.11, Color.WHITE)
			draw_panorama(CRYO[1], top_left, 0.34, Color.WHITE)
			draw_panorama(CRYO[2], top_left, 0.60, Color.WHITE)

		"convoy":
			draw_texture(CONVOY[0], top_left)
			draw_panorama(CONVOY[1], top_left, 0.29, Color.WHITE, 21)
			draw_panorama(CONVOY[2], top_left, 0.58, Color.WHITE, 68)
		"orbital":
			draw_texture(ORBITAL[0], top_left)
			draw_panorama(ORBITAL[1], top_left, 0.19, Color.WHITE)
			draw_panorama(ORBITAL[2], top_left, 0.50, Color.WHITE)

func draw_panorama(texture: Texture2D, top_left: Vector2, ratio: float, tint: Color, drift: float = 0.0) -> void:
	# Preserve the horizon across stacked rooms. The clamped vertical offset
	# reveals more of the distant vault or sky while ascending a lift.
	var shift: float = roundf(clampf(top_left.y * ratio * 0.15, -18.0, 18.0))
	var x0: float = top_left.x - floorf(fposmod(top_left.x * ratio + clock * drift, FRAME.x))
	for copy in range(2):
		var at: Vector2 = Vector2(x0 + copy * FRAME.x, top_left.y - shift)
		draw_texture(texture, at, tint)
		if shift < 0:
			draw_texture_rect_region(texture, Rect2(at.x, top_left.y, FRAME.x, -shift),
				Rect2(0, 0, FRAME.x, 1), tint)
		elif shift > 0:
			draw_texture_rect_region(texture, Rect2(at.x, at.y + FRAME.y, FRAME.x, shift),
				Rect2(0, FRAME.y - 1, FRAME.x, 1), tint)

func draw_room_enclosures(visible: Rect2) -> void:
	var metal: Color = Color("#284450") if mission.biome == "cryo" else Color("#36434d")
	var trim: Color = Color("#5d9190") if mission.biome == "cryo" else Color("#837b71")
	for room: Dictionary in mission.sectors:
		var rect: Rect2 = room["rect"]
		if not rect.intersects(visible):
			continue
		for x: float in [rect.position.x + 9.0, rect.end.x - 19.0]:
			for y in range(int(rect.position.y + 20), int(rect.end.y - 146), 46):
				draw_rect(Rect2(x, y, 9, 42), metal)
				draw_rect(Rect2(x + 1, y + 2, 2, 4), trim)
				draw_line(Vector2(x + 2, y + 28), Vector2(x + 8, y + 22), trim)
		for gate: Rect2 in room["gates"]:
			if gate.get_center().y != rect.position.y:
				continue
			var anchor: Vector2 = Vector2(gate.get_center().x - 45, rect.position.y)
			for dx: float in [-30.0, 30.0]:
				var x: float = anchor.x + dx
				draw_rect(Rect2(x - 3, anchor.y, 6, rect.size.y - 16), metal)
				draw_rect(Rect2(x - 1, anchor.y, 1, rect.size.y - 16), trim)
			for y in range(int(rect.position.y + 24), int(rect.end.y - 30), 48):
				draw_rect(Rect2(anchor.x - 32, y, 64, 3), metal)
				draw_rect(Rect2(anchor.x + 29, y - 2, 4, 2), trim)

func draw_sector_platform(area: Rect2, style: String, visible: Rect2) -> void:
	var atlas: Texture2D = BIOME_TILES[mission.biome]
	var row: int = MATERIAL_ROW.get(style, 3)
	var x_min: int = maxi(0, floori((visible.position.x - area.position.x) / 16))
	var x_max: int = mini(ceili(area.size.x / 16), ceili((visible.end.x - area.position.x) / 16))
	var y_min: int = maxi(0, floori((visible.position.y - area.position.y) / 16))
	var y_max: int = mini(ceili(area.size.y / 16), ceili((visible.end.y - area.position.y) / 16))
	for y in range(y_min, y_max):
		for x in range(x_min, x_max):
			var at: Vector2 = area.position + Vector2(x, y) * 16
			var size: Vector2 = (area.end - at).min(Vector2(16, 16))
			var tile: int = posmod(x + 3 * y + floori(area.position.y), 4)
			draw_texture_rect_region(atlas, Rect2(at, size), Rect2(Vector2(tile, row) * 16, size))

func draw_biome_edges(area: Rect2, style: String, visible: Rect2) -> void:
	if mission.biome == "cryo":
		draw_rect(Rect2(area.position, Vector2(area.size.x, 2)), Color("#6bf2ff"))
		draw_rect(Rect2(area.position + Vector2(0, 2), Vector2(area.size.x, 2)), Color("#2a6778"))
	elif style == "deck" and mission.biome == "foundry":
		var start_i := maxi(0, floori((visible.position.x - area.position.x) / 64))
		var end_i := mini(ceili(area.size.x / 64), ceili((visible.end.x - area.position.x) / 64))
		for i in range(start_i, end_i):
			var x := area.position.x + i * 64
			draw_rect(Rect2(x, area.position.y + 6, minf(24, area.end.x - x), 2), Color("#db8b4c"))
	elif mission.biome == "viaduct" and style in ["grate", "viaduct"]:
		for x in [area.position.x + 4, area.end.x - 7]:
			var at := Vector2(x, area.position.y)
			draw_rect(Rect2(at - Vector2(0, 7), Vector2(3, 7)), Color("#455c72"))
			var beacon := Color("#ffc278") if sin(clock * 4.0 + x) > 0.0 else Color("#82ddd8")
			draw_rect(Rect2(at - Vector2(1, 8), Vector2(5, 3)), beacon)

func draw_depth(texture: Texture2D, top_left: Vector2, dx: float, dy: float, tint: Color) -> void:
	var left := top_left.x - floorf(fposmod(top_left.x * dx, FRAME.x))
	var top := floorf(top_left.y * (1.0 - dy)) - 24
	for copy in range(-1, 3):
		draw_texture(texture, Vector2(left + copy * FRAME.x, top), tint)

func draw_shafts(viewport_rect: Rect2) -> void:
	for span in deck_gaps:
		var area := Rect2(span.x, mission.deck_y, span.y - span.x, 144)
		if not viewport_rect.intersects(area):
			continue
		draw_rect(area, Color("#111b28"))
		for i in range(5):
			var y := mission.deck_y + 25 + 21 * i
			draw_line(Vector2(span.x, y), Vector2(span.y, y + (i % 2) * 6), Color("#23303f"), 2)
		for x in [span.x + 3, span.y - 4]:
			draw_line(Vector2(x, mission.deck_y + 1), Vector2(x, mission.deck_y + 126), Color("#a8754e"), 2)
			for i in range(3):
				if sin(clock * 5 - i) > -.6:
					draw_rect(Rect2(x - 2, mission.deck_y + 13 + i * 21, 4, 3), Color("#d08e53"))
		if mission.biome in ["foundry", "cryo"]:
			var slag := mission.biome == "foundry"
			var y := mission.deck_y + 48
			var accent := Color("#ffad56") if slag else Color("#73e9e8")
			var deep := Color("#84362a") if slag else Color("#195660")
			draw_rect(Rect2(span.x, y - 12, area.size.x, 18), Color(accent, .12))
			draw_rect(Rect2(span.x, y, area.size.x, 95), deep)
			draw_line(Vector2(span.x, y), Vector2(span.y, y), accent, 2)
			for j in range(2, int(area.size.x) - 12, 15):
				var ripple_y := y + 3 + floorf(fposmod(j * 7 + clock * 6, 13))
				var ripple_x := span.x + j + floorf(sin(clock * 2 + j) * 2)
				draw_rect(Rect2(ripple_x, ripple_y, 7, 1), accent)

func draw_viaduct(area: Rect2, pylons: Array, visible: Rect2) -> void:
	if area.end.x < visible.position.x or area.position.x > visible.end.x:
		return
	var rail := Color("#334752")
	var beam := Color("#253a44")
	for i in range(18, int(area.size.x) - 16, 32):
		var x := area.position.x + i
		draw_line(Vector2(x, area.position.y - 19), Vector2(x, area.position.y), rail, 2)
	draw_line(area.position + Vector2(16, -18), Vector2(area.end.x - 16, area.position.y - 18), rail, 2)
	for offset in pylons:
		var x: float = area.position.x + offset
		var foot := float(mission.deck_y)
		draw_rect(Rect2(x - 8, area.end.y, 16, foot - area.end.y), beam)
		draw_line(Vector2(x + 5, area.end.y), Vector2(x + 5, foot), rail, 2)
		draw_line(Vector2(x, area.end.y + 23), Vector2(x - 27, area.end.y), rail, 3)
		draw_line(Vector2(x, area.end.y + 23), Vector2(x + 27, area.end.y), rail, 3)
		draw_rect(Rect2(x - 15, foot - 7, 30, 7), rail)

func draw_marker(at: Vector2, text: String, amber: bool) -> void:
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x) + 14
	var tint := Color("#f1af6e") if amber else Color("#87d8cb")
	draw_line(at + Vector2(5, 0), at - Vector2(-5, 24), Color("#4c6468"), 2)
	draw_rect(Rect2(at - Vector2(0, 31), Vector2(width, 18)), Color("#101c25"))
	draw_rect(Rect2(at - Vector2(0, 31), Vector2(width, 1)), tint)
	draw_string(font, at + Vector2(7, -18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tint)

func draw_platform(area: Rect2, style: String, visible: Rect2) -> void:
	var row: int = MATERIAL_ROW[style]
	var left := maxi(0, floori((visible.position.x - area.position.x) / 16))
	var right := mini(ceili(area.size.x / 16), ceili((visible.end.x - area.position.x) / 16))
	draw_rect(area.intersection(visible), Color("#19262e") if style == "deck" else Color("#26343a"))
	for index in range(left, right):
		var x := area.position.x + index * 16
		var width := minf(16, area.end.x - x)
		var tile := posmod(index * 11 + floori(area.position.y), 4)
		draw_texture_rect_region(MATERIAL, Rect2(x, area.position.y, width, 16),
			Rect2(tile * 16, row * 16, width, 16))
		if style == "container":
			var h := area.size.y - 16
			if h > 0:
				draw_texture_rect_region(MATERIAL, Rect2(x, area.position.y + 16, width, h),
					Rect2(tile * 16, row * 16 + 4, width, 10))
		if style == "viaduct":
			draw_rect(Rect2(x, area.position.y + 17, width, 2), Color("#555a55"))
	if style == "deck":
		for index in range(floori(float(left) / 6), ceili(float(right) / 6)):
			var x := area.position.x + index * 96
			var width := minf(88, area.end.x - x)
			draw_rect(Rect2(x, area.position.y + 24, width, 18), Color("#101c25"))
			for i in range(3):
				draw_line(Vector2(x + 4, area.position.y + 28 + i * 4),
					Vector2(x + width - 4, area.position.y + 28 + i * 4), Color("#354951"))
	elif style in ["viaduct", "grate"]:
		for x in [area.position.x + 14, area.end.x - 14]:
			draw_line(Vector2(x, area.end.y - 4), Vector2(x, area.end.y + 22), Color("#394850"), 3)
			var sign_x := 1 if x < area.get_center().x else -1
			draw_line(Vector2(x, area.end.y + 12), Vector2(x + 17 * sign_x, area.end.y - 4), Color("#526470"), 2)
