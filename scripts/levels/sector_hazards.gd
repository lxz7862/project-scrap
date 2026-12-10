extends RefCounted

const FRAMES = preload("res://scripts/combat/pixelfx_player.gd")
const WARNING_TIME: float = 0.85
const ACTIVE_TIME: float = 1.05
const CLIPS: Dictionary = {
	"slag_vent": "slag_jet", "arc_pylon": "arc_discharge", "cryo_geyser": "cryo_plume",
	"live_rail": "live_rail_arc", "orbital_column": "orbital_column"
}
const SOUNDS := {
	"cryo_geyser": "cryo", "arc_pylon": "arc", "live_rail": "arc",
	"gantry_sweep": "laser", "orbital_column": "laser",
}
const COLORS: Dictionary = {
	"slag_vent": Color("#ff9851"), "arc_pylon": Color("#a8b5ff"), "cryo_geyser": Color("#6bf2ff"),
	"live_rail": Color("#a8b5ff"), "gantry_sweep": Color("#ffbc79"), "orbital_column": Color("#c390ff")
}

static func remaining(hazard: Dictionary, elapsed: float) -> float:
	var period: float = hazard["period"]
	return period - fposmod(elapsed + float(hazard["phase"]), period)

static func bounds_at(hazard: Dictionary, elapsed: float) -> Rect2:
	var foot: Vector2 = hazard["at"]
	var extent: Vector2 = Vector2(hazard["width"], hazard["height"])
	if hazard["kind"] == "gantry_sweep":
		var progress: float = clampf(1.0 - remaining(hazard, elapsed) / ACTIVE_TIME, 0.0, 1.0)
		foot.x += float(hazard.get("sweep_distance", 0)) * progress
	return Rect2(foot - Vector2(extent.x * 0.5, extent.y), extent)

static func step(hazards: Array[Dictionary], elapsed: float, player: ScrapPilot, delta := 0.0) -> void:
	if player.destroyed:
		return
	for hazard: Dictionary in hazards:
		if remaining(hazard, elapsed) > ACTIVE_TIME:
			continue
		var volume: Rect2 = bounds_at(hazard, elapsed)
		var kind: String = hazard["kind"]
		if SOUNDS.has(kind) and remaining(hazard, elapsed - delta) > ACTIVE_TIME:
			if volume.grow(330).has_point(player.position):
				player.arena.sound(SOUNDS[kind])
		if player.immunity > 0.0 or not volume.intersects(player.hurtbox()):
			continue
		var damage: float = 16.0 if kind in ["gantry_sweep", "orbital_column"] else 15.0
		if player.damage(damage, volume.get_center().x):
			match kind:
				"cryo_geyser":
					player.energy = maxf(0.0, player.energy - 12.0)
					player.arena.effect(player.hurtbox().get_center(), "cryo_impact", player.face)
				"gantry_sweep", "orbital_column":
					player.arena.effect(player.hurtbox().get_center(), "laser_sweep_hit", player.face)
			return

static func draw_plumes(canvas: Node2D, hazards: Array[Dictionary], elapsed: float, view: Vector2) -> void:
	var screen: Rect2 = Rect2(view - Vector2(350, 206), Vector2(700, 412))
	for hazard: Dictionary in hazards:
		var volume: Rect2 = bounds_at(hazard, elapsed)
		var time_left: float = remaining(hazard, elapsed)
		var upcoming := time_left > ACTIVE_TIME and time_left <= WARNING_TIME + ACTIVE_TIME
		var marker := warning_bounds(hazard, volume) if upcoming else volume
		if not screen.intersects(marker.grow(10)):
			continue
		var kind: String = hazard["kind"]
		var tint: Color = COLORS[kind]
		FRAMES.draw_frame(canvas, FRAMES.FX.CLIPS["hazard_base"], Vector2(volume.get_center().x, volume.end.y),
			0, Vector2(volume.size.x / 64.0, 1), 0, tint)
		if upcoming:
			var progress: float = 1.0 - (time_left - ACTIVE_TIME) / WARNING_TIME
			FRAMES.draw_zone(canvas, marker, progress, Color(tint, .68 + progress * .32))
		elif time_left <= ACTIVE_TIME:
			draw_discharge(canvas, kind, volume, ACTIVE_TIME - time_left)

static func warning_bounds(hazard: Dictionary, volume: Rect2) -> Rect2:
	var destination := Rect2(volume.position + Vector2(hazard.get("sweep_distance", 0), 0), volume.size)
	return volume.merge(destination)

static func draw_discharge(canvas: Node2D, kind: String, area: Rect2, clock: float) -> void:
	if kind == "gantry_sweep":
		FRAMES.draw_lock(canvas, area, clock, COLORS[kind])
	else:
		FRAMES.draw_floor_volume(canvas, CLIPS[kind], area, clock)
