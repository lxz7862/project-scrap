extends Node2D

const FX_PLAYER = preload("res://scripts/combat/pixelfx_player.gd")
const FRAME: Color = Color("#12222d")
const STEEL: Color = Color("#526b79")
const LIGHT: Color = Color("#acc1c4")
const AMBER: Color = Color("#ffc36e")
const TEAL: Color = Color("#62e8e1")
const MAGENTA: Color = Color("#ee6cb6")

class Lift extends AnimatableBody2D:
	var start: Vector2
	var finish: Vector2
	var width: float
	var age: float = 0.0
	var travel_time: float
	var accent: Color

	func configure(data: Dictionary, tint: Color) -> void:
		start = data["from"]
		finish = data["to"]
		width = data.get("width", 112)
		travel_time = maxf(1, start.distance_to(finish) / 102.0)
		accent = tint
		position = start
		sync_to_physics = true
		collision_layer = ScrapField.SOLID
		collision_mask = 0
		var box: RectangleShape2D = RectangleShape2D.new()
		box.size = Vector2(width, 16)
		var shape: CollisionShape2D = CollisionShape2D.new()
		shape.position.y = 8
		shape.shape = box
		shape.one_way_collision = true
		add_child(shape)

	func advance(delta: float) -> void:
		age += delta
		var leg: float = travel_time + 0.65
		var t: float = fmod(age, leg * 2.0)
		var progress: float = clampf((fmod(t, leg) - 0.65) / travel_time, 0, 1)
		progress = smoothstep(0.0, 1.0, progress)
		position = start.lerp(finish, progress if t < leg else 1.0 - progress)

	func _draw() -> void:
		draw_rect(Rect2(-width / 2, 0, width, 16), FRAME)
		draw_rect(Rect2(-width / 2 + 1, 0, width - 2, 3), LIGHT)
		draw_rect(Rect2(-width / 2 + 5, 4, width - 10, 7), STEEL)
		draw_rect(Rect2(-width / 2 + 11, 13, width - 22, 2), accent.darkened(0.45))
		for x: int in range(-int(width / 2) + 10, int(width / 2) - 6, 14):
			draw_line(Vector2(x, 9), Vector2(x + 4, 5), accent, 2)
			draw_line(Vector2(x + 4, 5), Vector2(x + 8, 9), accent, 2)

class Breakable extends StaticBody2D:
	var kind: String
	var zone: int
	var hp: int
	var max_hp: int
	var box: Rect2
	var pulse: float = 0
	var local_box: Rect2

	func configure(data: Dictionary) -> void:
		kind = data["kind"]
		zone = data["zone"]
		hp = data["hp"]
		max_hp = hp
		box = data["rect"]
		position = box.get_center()
		local_box = Rect2(-box.size * 0.5, box.size)
		collision_layer = ScrapField.SOLID
		collision_mask = 0
		var block: RectangleShape2D = RectangleShape2D.new()
		block.size = box.size
		var collider: CollisionShape2D = CollisionShape2D.new()
		collider.shape = block
		add_child(collider)

	func _draw() -> void:
		draw_rect(local_box, FRAME)
		draw_rect(local_box.grow(-2), STEEL.darkened(0.35))
		draw_rect(local_box.grow(-3), STEEL, false, 1)
		var top: Vector2 = local_box.position
		var end: Vector2 = local_box.end
		if kind == "power_core":
			var w: float = minf(box.size.x - 12, 22)
			var glow: Color = MAGENTA.lerp(AMBER, 0.22 + 0.2 * sin(pulse * 5.0))
			draw_rect(Rect2(-w * 0.5 - 2, top.y + 7, w + 4, box.size.y - 14), FRAME)
			draw_rect(Rect2(-w * 0.5, top.y + 9, w, box.size.y - 18), glow.darkened(0.56))
			for y: int in range(int(top.y) + 11, int(end.y) - 6, 5):
				draw_rect(Rect2(-w * 0.5 + 2, y, w - 4, 2), glow)
			draw_line(Vector2(top.x + 7, top.y + 5), Vector2(end.x - 7, top.y + 5), LIGHT, 2)
			draw_rect(Rect2(-14, top.y - 6, 28, 3), FRAME)
			draw_rect(Rect2(-13, top.y - 5, floorf(26.0 * hp / max_hp), 1), AMBER)
			draw_polyline(PackedVector2Array([Vector2(-3,top.y-13),Vector2(0,top.y-10),Vector2(3,top.y-13)]), AMBER, 2)
		elif kind == "fragile_wall":
			for y: int in range(int(top.y) + 4, int(end.y), 14):
				draw_line(Vector2(top.x + 2, y), Vector2(end.x - 2, y), FRAME, 2)
			draw_polyline(PackedVector2Array([Vector2(-1,top.y),Vector2(4,top.y*0.62),Vector2(-4,top.y*0.28),Vector2(3,2),Vector2(-3,end.y*0.55),Vector2(1,end.y)]), AMBER, 2)
		else:
			draw_line(top + Vector2(4,4), end - Vector2(4,4), STEEL, 3)
			draw_line(Vector2(top.x+4,end.y-4), Vector2(end.x-4,top.y+4), STEEL, 3)
			draw_rect(Rect2(top.x + 6, top.y + 4, minf(14, box.size.x - 12), 3), AMBER)

var arena: ScrapBattle
var lifts: Array[Lift] = []
var objects: Array[Breakable] = []
var barriers: Array[StaticBody2D] = []
var sealed: Array[Rect2] = []
var pad_cooldown: float = 0

func _ready() -> void:
	var accent: Color = TEAL if arena.mission.biome == "cryo" else AMBER
	for data: Dictionary in arena.mission.elevators:
		var lift: Lift = Lift.new()
		lift.configure(data, accent)
		lifts.append(lift)
		add_child(lift)
	for data: Dictionary in arena.mission.destructibles:
		var obj: Breakable = Breakable.new()
		obj.configure(data)
		objects.append(obj)
		add_child(obj)

func seal_doors(gates: Array) -> void:
	open_doors()
	for gate: Rect2 in gates:
		var body: StaticBody2D = StaticBody2D.new()
		body.position = gate.get_center()
		body.collision_layer = ScrapField.SOLID
		body.collision_mask = 0
		var box: RectangleShape2D = RectangleShape2D.new()
		box.size = gate.size
		var shape: CollisionShape2D = CollisionShape2D.new()
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		sealed.append(gate)
		barriers.append(body)

func open_doors() -> void:
	for barrier: StaticBody2D in barriers:
		barrier.collision_layer = 0
		barrier.queue_free()
	barriers.clear()
	sealed.clear()

func step(delta: float) -> void:
	for lift: Lift in lifts:
		lift.advance(delta)
	pad_cooldown = maxf(0, pad_cooldown - delta)
	var pilot: ScrapPilot = arena.player
	if pad_cooldown <= 0 and pilot.velocity.y >= 0:
		for pad: Dictionary in arena.mission.jump_pads:
			var at: Vector2 = pad["at"]
			if arena.near_point(at, float(pad["width"]) * 0.5, 5):
				pilot.velocity.y = -545.0
				pilot.air_left = pilot.max_air_dashes
				pilot.dash_left = 0.0
				pad_cooldown = 0.24
				arena.effect(at, "jump_burst", pilot.face)
				arena.sound("jumppad")
				break
	for obj: Breakable in objects:
		if obj.kind == "power_core" and obj.zone == arena.sector:
			obj.pulse = arena.elapsed
			obj.queue_redraw()
	queue_redraw()

func near_pylon() -> int:
	if arena.locked_gate():
		return -1
	for i: int in range(arena.mission.warp_pylons.size()):
		var pylon: Dictionary = arena.mission.warp_pylons[i]
		if arena.near_point(pylon["at"], 35, 36) and arena.visited_rooms.has(pylon["target_zone"]):
			return i
	return -1

func warp() -> bool:
	var index: int = near_pylon()
	if index < 0:
		return false
	var target: Vector2 = arena.mission.warp_pylons[index]["target"]
	arena.effect(arena.player.position, "warp_flash", 1)
	arena.player.position = target - Vector2(0, 1)
	arena.player.velocity = Vector2.ZERO
	arena.player.dash_left = 0
	arena.safe_position = arena.player.position
	arena.effect(target, "warp_flash", 1)
	arena.sound("warp")
	arena.step_encounter(0.0)
	return true

func melee_hit(arc: Rect2, origin: Vector2, damage: int) -> bool:
	var struck: bool = false
	for obj: Breakable in objects.duplicate():
		if not arc.intersects(obj.box):
			continue
		var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(origin, obj.position, ScrapField.SOLID)
		ray.exclude = [obj.get_rid()]
		if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			damage_object(obj, damage)
			struck = true
	return struck

func damage_object(obj: Breakable, damage: int) -> void:
	if obj.hp <= 0:
		return
	obj.hp = maxi(0, obj.hp - damage)
	obj.queue_redraw()
	arena.effect(obj.position, "impact", 1)
	if obj.hp > 0:
		return
	objects.erase(obj)
	obj.collision_layer = 0
	obj.queue_free()
	arena.effect(obj.position, "blast", 1)
	arena.sound("core_break" if obj.kind == "power_core" else "explode", 1.18)
	if obj.kind in ["scrap_crate", "cover_barricade"]:
		var reward: int = arena.rng.randi_range(8, 14)
		arena.scrap_earned += reward
		arena.spawn_popup(obj.position, "+%d" % reward, TEAL)
	elif obj.kind == "power_core" and remaining_cores(obj.zone) == 0:
		arena.overload_cores(obj.zone, obj.position)

func remaining_cores(zone: int) -> int:
	var count: int = 0
	for obj: Breakable in objects:
		if obj.zone == zone and obj.kind == "power_core":
			count += 1
	return count

func _draw() -> void:
	var visible_area: Rect2 = Rect2(arena.view - Vector2(352, 212), Vector2(704, 424))
	for lift: Lift in lifts:
		var track: Rect2 = Rect2(lift.start, Vector2.ZERO).expand(lift.finish).grow(24)
		if not visible_area.intersects(track):
			continue
		for dx: int in [-20,20]:
			var offset: Vector2 = Vector2(dx, 5)
			draw_line(lift.start + offset, lift.finish + offset, FRAME, 5)
			draw_line(lift.start + offset, lift.finish + offset, STEEL, 1)
		var segments: int = maxi(1, int(lift.start.distance_to(lift.finish) / 28))
		for n: int in range(segments + 1):
			var pt: Vector2 = lift.start.lerp(lift.finish, float(n) / segments).round()
			draw_rect(Rect2(pt.x-22,pt.y,5,6), STEEL)
			draw_rect(Rect2(pt.x+18,pt.y,5,6), STEEL)
	for pylon: Dictionary in arena.mission.warp_pylons:
		var at: Vector2 = pylon["at"]
		if visible_area.has_point(at):
			var color: Color = TEAL if arena.visited_rooms.has(pylon["target_zone"]) and not arena.locked_gate() else STEEL
			draw_rect(Rect2(at.x-14,at.y-4,28,4), STEEL)
			draw_rect(Rect2(at.x-4,at.y-30,8,26), FRAME)
			draw_rect(Rect2(at.x-2,at.y-25,4,16), color)
			if color == TEAL:
				FX_PLAYER.draw_frame(self, FX_PLAYER.FX.CLIPS["warp_flash"], at,
					.22 + .12 * sin(arena.visual_time * 4), Vector2(.58, .45), 0, Color(1, 1, 1, .68))
	for gate: Rect2 in sealed:
		if visible_area.intersects(gate):
			FX_PLAYER.draw_lock(self, gate, arena.visual_time, Color("#ef9066"))

func draw_pads(canvas: Node2D, visible_area: Rect2) -> void:
	# A parked lift can cover the floor plate. Keep its launch marker readable.
	for pad: Dictionary in arena.mission.jump_pads:
		var at: Vector2 = pad["at"]
		if visible_area.has_point(at):
			FX_PLAYER.loop(canvas, "pad_ready", at, arena.visual_time, Vector2(float(pad["width"]) / 40.0, 1))
