extends RefCounted

const FX = preload("res://scripts/combat/pixelfx_clips.gd")

# Progress selects a baked key. The local origin always stays on the artist's pivot.
static func draw_frame(canvas: Node2D, clip: Dictionary, at: Vector2, progress: float,
		stretch: Vector2 = Vector2.ONE, rotation: float = 0.0, tint: Color = Color.WHITE) -> void:
	var cell: Vector2i = clip["cell"]
	var columns: int = clip["columns"]
	var frame: int = clampi(floori(progress * int(clip["frames"])), 0, int(clip["frames"]) - 1)
	var tile: Vector2i = Vector2i(frame % columns, floori(float(frame) / columns)) * cell
	canvas.draw_set_transform(at.round(), rotation, stretch)
	canvas.draw_texture_rect_region(clip["texture"], Rect2(-Vector2(clip["pivot"]), Vector2(cell)),
		Rect2(Vector2(tile), Vector2(cell)), tint)
	canvas.draw_set_transform(Vector2.ZERO)

static func loop(canvas: Node2D, key: String, at: Vector2, clock: float, stretch: Vector2,
		tint: Color = Color.WHITE, rotation: float = 0.0) -> void:
	var clip: Dictionary = FX.CLIPS[key]
	draw_frame(canvas, clip, at, fposmod(clock / float(clip["life"]), 1.0), stretch, rotation, tint)

static func draw_lock(canvas: Node2D, gate: Rect2, clock: float, tint := Color.WHITE) -> void:
	var vertical: bool = gate.size.y > gate.size.x
	var start: Vector2 = Vector2(gate.get_center().x, gate.end.y) if vertical else Vector2(gate.position.x, gate.get_center().y)
	var length: float = maxf(gate.size.x, gate.size.y)
	var thickness: float = minf(gate.size.x, gate.size.y)
	loop(canvas, "barrier_field", start, clock, Vector2(length / 96.0, thickness / 10.0), tint, -PI * .5 if vertical else 0.0)

static func draw_zone(canvas: Node2D, area: Rect2, phase: float, tint: Color) -> void:
	if area.has_area():
		draw_frame(canvas, FX.CLIPS["hazard_marker"], area.position, phase, area.size / Vector2(64, 40), 0, tint)

static func draw_trace(canvas: Node2D, from: Vector2, to: Vector2, tint: Color, thickness := 1.0) -> void:
	var direction := to - from
	if not direction.is_zero_approx():
		draw_frame(canvas, FX.CLIPS["aim_track"], from, 0, Vector2(direction.length() / 96.0, thickness), direction.angle(), tint)

static func draw_floor_volume(canvas: Node2D, key: String, area: Rect2, clock: float, tint := Color.WHITE) -> void:
	var floor_anchor := Vector2(area.get_center().x, area.end.y)
	loop(canvas, key, floor_anchor, clock, area.size / Vector2(64, 96), tint)
