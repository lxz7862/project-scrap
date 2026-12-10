extends RefCounted
## Optional branch encounters. Each instance belongs to one sortie floor.

const PRICE: int = 30
const DEALS: int = 2
const TIME_LIMIT: float = 25.0
const PRIZES: Array[String] = ["dragon_head", "kite_booster", "bulwark_core", "micro_missile", "back_rail", "scatter"]

var purchases: int = 0
var wave: int = 0
var time_left: float = 0.0
var trial_used: bool = false
var opponents: Array[ScrapHostile] = []

func near_console(arena: ScrapBattle, room: Dictionary) -> bool:
	return room.has("event_at") and arena.near_point(room["event_at"], 32, 45)

func interact(arena: ScrapBattle) -> bool:
	var room: Dictionary = arena.mission.sectors[arena.sector]
	if not near_console(arena, room):
		return false
	match room["kind"]:
		"SMUGGLER":
			if purchases >= DEALS:
				return false
			if arena.scrap_earned + arena.vault_scrap < PRICE:
				arena.notice("smuggle_short")
				return true
			var from_run: int = clampi(arena.scrap_earned, 0, PRICE)
			arena.scrap_earned -= from_run
			var from_reserve: int = PRICE - from_run
			arena.vault_scrap -= from_reserve
			if from_reserve > 0:
				arena.field_reserve_spent.emit(from_reserve)
			purchases += 1
			arena.player.hp = minf(arena.player.max_hp, arena.player.hp + 45)
			drop_prize(arena, room["event_at"], 2, 1)
			arena.notice("smuggle_done")
			return true
		"TRIAL":
			if trial_used:
				return false
			trial_used = true
			wave = 1
			time_left = TIME_LIMIT
			arena.terrain_devices.seal_doors(room["gates"])
			arena.safe_position = room["spawn"]
			arena.active = true
			arena.cleared_rooms.erase(arena.sector)
			var rect: Rect2 = room["rect"]
			arena.left_bound = rect.position.x + 15
			arena.right_bound = rect.end.x - 15
			deploy_wave(arena, room)
			return true
	return false

func deploy_wave(arena: ScrapBattle, room: Dictionary) -> void:
	var center: Vector2 = room["event_at"]
	var bounds: Vector2 = room["bounds"]
	var types: Array = ["stalker", "wasp"] if wave == 1 else ["aegis_guard", "wasp"]
	var squad: Array = []
	for i: int in types.size():
		var side: int = -1 if i == 0 else 1
		var target: Vector2 = Vector2(clampf(center.x + side * 112, bounds.x + 42, bounds.y - 42), center.y - 1)
		var point: Vector2 = arena.field.drop_surface(target)
		if types[i] == "wasp":
			point.y -= 74
		squad.append([types[i], point, "", bounds + Vector2(28, -28), i == 0])
	var first: int = arena.live.size()
	arena.spawn_squad(squad, bounds)
	opponents.assign(arena.live.slice(first))

func step(arena: ScrapBattle, room: Dictionary, delta: float) -> void:
	if wave == 0:
		return
	time_left = maxf(0, time_left - delta)
	for i: int in range(opponents.size() - 1, -1, -1):
		if not is_instance_valid(opponents[i]) or opponents[i].dead:
			opponents.remove_at(i)
	if time_left <= 0:
		for foe: ScrapHostile in opponents:
			arena.effect(foe.center(), "warp_flash", foe.face)
			arena.live.erase(foe)
			foe.queue_free()
		opponents.clear()
		arena.notice("trial_expired")
	elif not opponents.is_empty():
		return
	elif wave == 1:
		wave = 2
		deploy_wave(arena, room)
		return
	else:
		drop_prize(arena, cache_at(room), arena.rng.randi_range(2, 3), 2)
		arena.notice("trial_clear")
	wave = 0
	arena.cleared_rooms[arena.sector] = true
	arena.active = false
	arena.terrain_devices.open_doors()
	arena.left_bound = 12
	arena.right_bound = arena.mission.length - 12

func drop_prize(arena: ScrapBattle, point: Vector2, tier: int, affix_count: int) -> void:
	var base: String = PRIZES[arena.rng.randi_range(0, PRIZES.size() - 1)]
	var item: Dictionary = ScrapLoadoutDB.make_item("event_%d" % arena.rng.randi(), base, tier,
		ScrapLoadoutDB.roll_affixes(arena.rng, affix_count))
	arena.spawn_part_drop(item, point)
	arena.effect(point - Vector2(0, 20), "warp_flash", 1)
	arena.sound("smuggle")

func cache_at(room: Dictionary) -> Vector2:
	return Vector2(room["event_at"]) + Vector2(52, 0)

func prompt(arena: ScrapBattle, room: Dictionary, key: String, ko: bool) -> String:
	if wave > 0:
		return ("과부하 시련 %d/2 · %d초" if ko else "OVERLOAD TRIAL %d/2 · %ds") % [wave, ceili(time_left)]
	if not near_console(arena, room):
		return ""
	if room["kind"] == "SMUGGLER" and purchases < DEALS:
		return ("%s 거래 · 30 고철 → Mk.II + HP 45 · 잔여 %d" if ko else "%s TRADE · 30 SCRAP → Mk.II + 45 HP · %d LEFT") % [key, DEALS - purchases]
	if room["kind"] == "TRIAL" and not trial_used:
		return ("%s 과부하 시련 시작 · 2웨이브 / 25초" if ko else "%s START TRIAL · 2 WAVES / 25s") % key
	return ""
