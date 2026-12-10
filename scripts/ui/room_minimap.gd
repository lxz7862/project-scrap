extends Control

# Five-pixel glyphs stay legible at the native HUD resolution.
const ICONS: Dictionary = {
	"VAULT": [5, 5, 5, 5, 2], "SANCTUARY": [0, 2, 7, 2, 0],
	"TRIAL": [7, 2, 2, 2, 2], "SMUGGLER": [3, 4, 2, 1, 6],
	"BOSS": [6, 5, 6, 5, 6], "WRECK": [2, 2, 2, 0, 2],
}
const INKS: Dictionary = {
	"VAULT": Color("#ffd17d"), "SANCTUARY": Color("#a5f1b7"),
	"TRIAL": Color("#ed9378"), "SMUGGLER": Color("#bdacff"),
	"BOSS": Color("#ff8d81"), "WRECK": Color("#e9a1ef"),
}

var rooms: Array[Dictionary]
var centers: Array[Vector2] = []
var known_rooms: Dictionary = {}
var visited: Dictionary = {}
var node_size: Vector2 = Vector2(15, 9)
var current: int = -1
var wreck: int = -1

func configure(sectors: Array[Dictionary]) -> void:
	rooms = sectors
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var low: Vector2i = rooms[0]["grid"]
	var high: Vector2i = low
	for room: Dictionary in rooms:
		var grid: Vector2i = room["grid"]
		low = low.min(grid)
		high = high.max(grid)
	var span: Vector2 = Vector2(high - low)
	var spacing: Vector2 = Vector2(26, 13).min((size - Vector2(18, 12)) / span.max(Vector2.ONE))
	node_size = Vector2(15, 9).min((spacing - Vector2(2, 1)).floor()).max(Vector2(3, 3))
	var start: Vector2 = (size - span * spacing) * 0.5
	centers.clear()
	for room: Dictionary in rooms:
		centers.append((start + Vector2(Vector2i(room["grid"]) - low) * spacing).round())

func discover(zone: int, explored: Dictionary, wreck_zone: int) -> void:
	if current == zone and wreck == wreck_zone and visited == explored:
		return
	current = zone
	wreck = wreck_zone
	visited = explored.duplicate()
	known_rooms = visited.duplicate()
	known_rooms[current] = true
	for index: int in visited:
		for adjacent: int in rooms[index]["neighbors"]:
			known_rooms[adjacent] = true
	for adjacent: int in rooms[current]["neighbors"]:
		known_rooms[adjacent] = true
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101c26e8"))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("#405864"), false, 1)
	for index: int in known_rooms:
		for neighbor: int in rooms[index]["neighbors"]:
			if neighbor > index and known_rooms.has(neighbor):
				draw_line(centers[index], centers[neighbor], Color("#759492"), 1)
	for index: int in known_rooms:
		var pos: Vector2 = centers[index]
		var edge: Color = Color("#63817f") if visited.has(index) else Color("#4a5d6a")
		if index == current:
			edge = Color("#ffd08a")
		var box: Rect2 = Rect2(pos - (node_size * 0.5).floor(), node_size)
		draw_rect(box, edge)
		draw_rect(box.grow(-1), Color("#1a2b35"))
		var kind: String = "WRECK" if index == wreck else str(rooms[index]["kind"])
		if node_size.y < 7 or node_size.x < 5:
			draw_rect(box.grow(-1), INKS.get(kind, edge.darkened(.4)))
		elif ICONS.has(kind):
			var rows: Array = ICONS[kind]
			for y: int in range(5):
				for x: int in range(3):
					if int(rows[y]) & (4 >> x):
						draw_rect(Rect2(pos + Vector2(x - 1, y - 2), Vector2.ONE), INKS[kind])
		else:
			draw_rect(Rect2(pos - Vector2(2, 1), Vector2(5, 3)), edge)
