class_name ScrapRig
extends Node2D

const KITE_JET = preload("res://assets/parts/kite_jet.png")

var chassis: ScrapChassis
var weapon: ScrapWeapon
var elite_crest: Texture2D
# Dreadnought and Seraph use a physical weapon mount for attacks. Its joints
# animate in combat units, independently of the native body's proportions.
var weapon_mount_scale := 0.0
# Ranged enemies with a fixed projectile origin store it in right-facing world pixels.
var fixed_muzzle := Vector2.ZERO
var dual_rig: bool:
	get: return chassis != null and chassis.dual_rig
var view_dir: int = 0:
	set(value):
		view_dir = posmod(value, 2)
		facing = 1.0 if view_dir == 0 else -1.0
		queue_redraw()
var pose_l: String = "idle"
var pose_r: String = "idle"
var phase_l: float = 0.0
var phase_r: float = 0.0
var aim_angle := 0.0
var facing := 1.0
var motion := 0.0
var pose := "idle"
var phase := 0.0
var gait := 0.0
var flash := 0.0
var clock := 0.0

func _process(delta: float) -> void:
	clock += delta
	gait += absf(motion) * delta * 0.079
	flash = maxf(0, flash - delta)
	queue_redraw()

func _draw() -> void:
	if chassis == null:
		return
	var frame: Dictionary = pose_frame()
	var stride: float = frame["stride"]
	var body_y: float = frame["height"]
	var tilt: float = frame["tilt"]
	var arms: float = frame["arms"]
	var dist: float = frame["dist"]
	var spread: Vector2 = frame["spread"]
	var shade: Color = frame["shade"]
	if chassis.shin != null:
		draw_articulated(stride, body_y, tilt, arms, dist, spread, shade)
		return
	var mirror := Transform2D(Vector2(facing, 0), Vector2(0, 1), Vector2.ZERO)
	segment(mirror, chassis.leg.texture, Vector2(-7, -24) - spread, Vector2(-7, -1), -stride, shade * Color("#a4b0bb"))
	segment(mirror, chassis.leg.texture, Vector2(3, -25) + spread, Vector2(-7, -1), stride, shade)
	var torso := mirror * Transform2D(tilt, Vector2(dist, roundf(body_y)))
	if chassis.silhouette == &"kite" and pose != "break":
		var flicker := 0.87 + sin(clock * 34) * .12
		segment(torso, KITE_JET, Vector2(-18, -29), Vector2(-6, -1), .12, shade * Color(1, 1, 1, flicker))
		segment(torso, KITE_JET, Vector2(9, -27), Vector2(-6, -1), -.12, shade * Color(1, 1, 1, flicker))
		segment(torso, chassis.booster.texture, Vector2(10, -35), Vector2(-9, -12), -.12, shade)
	segment(torso, chassis.booster.texture, Vector2(-12, -38) - spread, Vector2(-14, -12), -0.05, shade)
	segment(torso, chassis.arm.texture, Vector2(-8, -35), Vector2(-7, -4), arms * 0.41, shade * Color("#8497a6"))
	segment(torso, chassis.core.texture, Vector2(0, -34), Vector2(-16, -17), 0, shade)
	segment(torso, chassis.head.texture, Vector2(3, -51) - spread, Vector2(-11, -9), -tilt * 0.6, shade)
	var wide := chassis.silhouette in [&"bulwark", &"warden"]
	if wide:
		segment(torso, chassis.shoulder.texture, Vector2(-15, -41) - spread,
			Vector2(-15, -11), -.21, shade * Color("#9aabb2"))
	else:
		segment(torso, chassis.shoulder.texture, Vector2(-6, -44) + spread, Vector2(-11, -7), tilt * 0.35, shade)
	var arm := torso * Transform2D(arms, Vector2(10, -37) + spread)
	segment(arm, chassis.arm.texture, Vector2.ZERO, Vector2(-6, -4), 0, shade)
	if wide:
		segment(arm, chassis.shoulder.texture, Vector2(0, -2), Vector2(-13, -9), -arms * .77, shade)
	draw_weapon(arm, arms, shade, Vector2(0, 15))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func rail_sweep_frame(elevation: float) -> Dictionary:
	return {"stride": .18, "height": 8.0, "tilt": 0.0, "arms": lerpf(-.12, -2.90, elevation),
		"dist": 0.0, "spread": Vector2.ZERO, "shade": Color.WHITE if flash <= 0 else Color(1.9, 1.65, 1.35)}

func pose_frame() -> Dictionary:
	if pose == "rail_sweep":
		return rail_sweep_frame(phase)
	var stride := 0.0
	var body_y := roundf(sin(clock * 3.0))
	var tilt := 0.0
	var arms := -0.22
	var dist := 0.0
	var spread := Vector2.ZERO
	var shade := Color.WHITE if flash <= 0 else Color(1.9, 1.65, 1.35)
	match pose:
		"walk":
			stride = sin(gait) * clampf(absf(motion) / 175.0, 0, 1) * 0.61
			body_y = -roundf(absf(sin(gait)) * 3)
		"jump":
			stride = 0.55
			body_y = -3
			tilt = -0.08
		"fall":
			stride = -0.40
			body_y = -1
		"land", "land_fire":
			body_y = 5 * phase
			stride = 0.31 * phase
		"dash", "dash_fire":
			tilt = 0.34
			stride = -0.54
			dist = 4
		"shoot":
			arms = -1.38 - phase * 0.09
			dist = -phase * 3
		"slash":
			arms = lerpf(-2.9, -0.37, phase)
			dist = sin(phase * PI) * 6
		"guard":
			arms = -1.04
			tilt = -0.10
			body_y = 2
		"hurt":
			tilt = -0.22 * phase
			dist = -4
		"swap":
			arms = -2.4 * sin(phase * PI)
			tilt = 0.1
		"warn":
			arms = -1.40
			tilt = -0.11
			body_y = 2
		"hover":
			body_y = roundf(sin(clock * 10.0) * 2)
			stride = -0.36
			tilt = 0.12
		"break":
			spread = Vector2(phase * 23, phase * 19)
			tilt = phase * 0.6
			shade.a = 1 - phase
	return {"stride": stride, "height": body_y, "tilt": tilt, "arms": arms,
		"dist": dist, "spread": spread, "shade": shade}

func draw_articulated(stride: float, height: float, tilt: float, arms: float, dist: float, spread: Vector2, shade: Color) -> void:
	var mirror := Transform2D(Vector2(facing, 0), Vector2(0, 1), Vector2.ZERO)
	var body := articulated_body(mirror, height, tilt, dist)
	var back := Vector2(-10 - stride * 18, 0)
	var front := Vector2(8 + stride * 18, 0)
	match pose:
		"walk":
			back.y = -roundf(maxf(0, sin(gait + .55)) * 5.0)
			front.y = -roundf(maxf(0, -sin(gait + .55)) * 5.0)
		"jump":
			back = Vector2(-15, -8)
			front = Vector2(14, -14)
		"fall":
			back = Vector2(-12, -6)
			front = Vector2(13, -5)
		"dash", "dash_fire":
			back = Vector2(-28, -10)
			front = Vector2(-7, -11)
		"land", "land_fire":
			back.x -= 4 * phase
			front.x += 4 * phase
		"guard":
			back.x -= 3
			front.x += 3
		"slash":
			front.x += roundf(sin(phase * PI) * 8)
	draw_leg(body, mirror, Vector2(-8, 0) - spread, back - spread, shade * Color("#9ba9b5"))
	draw_leg(body, mirror, Vector2(5, 0) + spread, front + spread, shade)
	if dual_rig:
		var near: String = near_side()
		var far: String = "l" if near == "r" else "r"
		draw_side_dorsal(body, far, true, spread, shade * Color("#7d91a0"))
		draw_side_arm(body, far, true, spread, shade * Color("#8497a6"))
		draw_part(body, chassis.booster, Vector2(-11, -14) - spread, Vector2(-13, -15), -0.08, shade)
		segment(body, chassis.pelvis, Vector2(0, -1), -chassis.pelvis_pivot, 0, shade)
		draw_part(body, chassis.core, Vector2(0, -13), Vector2(-16, -14), 0, shade)
		draw_head(body, spread, tilt, shade)
		draw_side_dorsal(body, near, false, spread, shade)
		draw_side_arm(body, near, false, spread, shade)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	if chassis.dorsal != null:
		draw_part(body, chassis.dorsal, chassis.dorsal_mount - spread, Vector2(-9, -21), 0, shade)
	draw_part(body, chassis.booster, Vector2(-11, -14) - spread, Vector2(-13, -15), -0.08, shade)
	draw_part(body, chassis.arm, Vector2(-9, -17), Vector2(-8, -4), arms * .32, shade * Color("#8497a6"))
	segment(body, chassis.pelvis, Vector2(0, -1), -chassis.pelvis_pivot, 0, shade)
	draw_part(body, chassis.core, Vector2(0, -13), Vector2(-16, -14), 0, shade)
	draw_head(body, spread, tilt, shade)
	if fixed_muzzle != Vector2.ZERO and pose in ["warn", "shoot", "dash_fire", "land_fire"]:
		draw_aimed_arm(body, shade)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var arm := articulated_arm(body, arms, spread)
	var hand := chassis.hand_offset
	var hand_unit := 1.0
	if weapon_mount_scale > 0:
		hand_unit = weapon_mount_scale / chassis.rig_unit_scale
		arm = mounted_arm(facing, dist, height, tilt, arms, spread)
		arm.origin *= hand_unit
		hand = Vector2(0, 15) * hand_unit
	draw_part(arm, chassis.arm, Vector2.ZERO, Vector2(-8, -4), 0, shade)
	draw_part(arm, chassis.shoulder, Vector2(-2, 0), Vector2(-12, -8), -arms * .76, shade)
	draw_weapon(arm, arms, shade, hand, hand_unit)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func aimed_weapon_joint(direction: float) -> Transform2D:
	var mirror := Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)
	var barrel := (weapon.muzzle - weapon.grip).rotated(aim_angle)
	return mirror * Transform2D(aim_angle, (fixed_muzzle - barrel) / chassis.rig_unit_scale)

func draw_aimed_arm(body: Transform2D, shade: Color) -> void:
	var grip := aimed_weapon_joint(facing)
	var socket := chassis.arm_mount
	var wrist := body.affine_inverse() * grip.origin
	var reach := wrist - socket
	var distance := maxf(reach.length(), .001)
	var forearm := chassis.hand_offset.length()
	# A sliding upper actuator lets a fixed-length forearm reach the wrist even
	# at steep mortar elevations. The elbow folds toward the body at close range.
	var upper := maxf(forearm * .7, absf(distance - forearm))
	var along := clampf((upper * upper + distance * distance - forearm * forearm) / (2 * distance), -upper, upper)
	var bend := sqrt(maxf(0, upper * upper - along * along))
	var axis := reach / distance
	var elbow := socket + axis * along + Vector2(-axis.y, axis.x) * bend
	var upper_angle := (elbow - socket).angle() - PI / 2
	draw_arm_actuator(body * Transform2D(upper_angle, socket), upper, shade)
	var angle := (wrist - elbow).angle() - PI / 2
	draw_part(body, chassis.arm, elbow, Vector2(-8, -4), angle, shade)
	draw_part(body, chassis.shoulder, socket + Vector2(-2, 0), Vector2(-12, -8), upper_angle * .18, shade)
	segment(grip, weapon.sprite, Vector2.ZERO, -weapon.grip, 0, shade)

func draw_arm_actuator(joint: Transform2D, length: float, shade: Color) -> void:
	var plate := chassis.arm
	var width := maxi(2, roundi(plate.texture.get_width() * .32))
	var pitch := maxi(2, roundi(4 * chassis.rig_unit_scale))
	var start := plate.pivot + Vector2(-floorf(width * .5), pitch)
	var pixels := ceili(length * chassis.rig_unit_scale)
	draw_set_transform_matrix(native_joint(joint))
	# Tile a strip from the native arm plating so each actuator texel stays 1×.
	for y: int in range(0, pixels, pitch):
		var band := Vector2(width, mini(pitch, pixels - y))
		draw_texture_rect_region(plate.texture, Rect2(-floorf(width * .5), y, band.x, band.y), Rect2(start, band), shade)

func draw_head(body: Transform2D, spread: Vector2, tilt: float, shade: Color) -> void:
	var anchor := chassis.head_mount - spread
	var angle := -tilt * .65
	if elite_crest != null:
		var head_joint := body * Transform2D(angle, anchor)
		var crown := Vector2(0, (2.0 - chassis.head.pivot.y) / chassis.rig_unit_scale)
		segment(head_joint, elite_crest, crown, Vector2(-8, -10), 0, shade)
	draw_part(body, chassis.head, anchor, Vector2(-11, -8), angle, shade)

func mounted_arm(direction: float, dist: float, height: float, tilt: float, arms: float, spread: Vector2) -> Transform2D:
	var mirror := Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)
	var body := mirror * Transform2D(tilt, Vector2(dist, roundf(height)))
	return body * Transform2D(arms, Vector2(10, -37) + spread)

func near_side() -> String:
	return "r" if facing >= 0 else "l"

func side_weapon(side: String) -> ScrapWeapon:
	return chassis.weapon_l if side == "l" else chassis.weapon_r

func side_action(side: String) -> String:
	var action: String = pose_l if side == "l" else pose_r
	if action != "idle":
		return action
	if pose in ["warn", "shoot", "slash"] and side != ("l" if chassis.weapon_l != null else "r"):
		return "idle"
	return pose

func side_phase(side: String) -> float:
	if side == "l" and pose_l != "idle":
		return phase_l
	if side == "r" and pose_r != "idle":
		return phase_r
	return phase

func side_arm_angle(action: String, progress: float) -> float:
	match action:
		"shoot": return -1.38 - progress * 0.09
		"slash": return lerpf(-2.9, -0.37, progress)
		"guard", "warn": return -1.04
		"swap": return -2.4 * sin(progress * PI)
	return -0.22

func side_arm(body: Transform2D, side: String, far: bool, spread: Vector2) -> Transform2D:
	var action: String = side_action(side)
	var progress: float = side_phase(side)
	var socket: Vector2 = chassis.arm_mount + spread + (Vector2(5, -2) if far else Vector2.ZERO)
	if action == "shoot":
		socket.x -= progress * 3.0
	return body * Transform2D(side_arm_angle(action, progress), socket)

func side_weapon_transform(arm: Transform2D, side: String) -> Transform2D:
	var action: String = side_action(side)
	var angle: float = side_arm_angle(action, side_phase(side))
	var grip: Transform2D = weapon_transform(arm, angle, chassis.hand_offset, action)
	# The idle blade is held tip-up so its edge clears the other hand's barrel.
	if action not in ["shoot", "warn", "slash"] and side_weapon(side).mode == ScrapWeapon.Mode.BLADE:
		grip = grip * Transform2D(-0.72, Vector2.ZERO)
	return grip

func draw_side_arm(body: Transform2D, side: String, far: bool, spread: Vector2, tint: Color) -> void:
	var arm: Transform2D = side_arm(body, side, far, spread)
	var angle: float = side_arm_angle(side_action(side), side_phase(side))
	draw_part(arm, chassis.arm_l if side == "l" else chassis.arm_r, Vector2.ZERO, Vector2(-8, -4), 0, tint)
	draw_part(arm, chassis.shoulder_l if side == "l" else chassis.shoulder_r,
		Vector2(-2, 0), Vector2(-12, -8), -angle * .76, tint)
	var equipped: ScrapWeapon = side_weapon(side)
	if equipped != null:
		segment(side_weapon_transform(arm, side), equipped.sprite, Vector2.ZERO, -equipped.grip, 0, tint)

func dorsal_socket(far: bool) -> Vector2:
	return chassis.dorsal_mount + (Vector2(4, -2) if far else Vector2.ZERO)

func draw_side_dorsal(body: Transform2D, side: String, far: bool, spread: Vector2, tint: Color) -> void:
	var dorsal: ScrapPart = chassis.dorsal_l if side == "l" else chassis.dorsal_r
	if dorsal != null:
		draw_part(body, dorsal, dorsal_socket(far) - spread, Vector2(-9, -21), 0, tint)

func current_body(direction: float) -> Transform2D:
	var frame: Dictionary = pose_frame()
	var mirror: Transform2D = Transform2D(Vector2(direction, 0), Vector2.DOWN, Vector2.ZERO)
	return articulated_body(mirror, frame["height"], frame["tilt"], frame["dist"])

func dorsal_origin(side: String, direction: float) -> Vector2:
	var far: bool = side != ("r" if direction >= 0 else "l")
	return (current_body(direction) * dorsal_socket(far)) * chassis.rig_unit_scale

func side_tip(side: String, direction: float) -> Vector2:
	var equipped: ScrapWeapon = side_weapon(side)
	var far: bool = side != ("r" if direction >= 0 else "l")
	var arm: Transform2D = side_arm(current_body(direction), side, far, Vector2.ZERO)
	if equipped == null:
		return (arm * chassis.hand_offset) * chassis.rig_unit_scale
	var tip: Vector2 = equipped.muzzle
	if tip.x < 0:
		tip = Vector2(equipped.sprite.get_width() - 1, 4 if equipped.mode == ScrapWeapon.Mode.BLADE else 7)
	return native_joint(side_weapon_transform(arm, side)) * (tip - equipped.grip)

func draw_leg(body: Transform2D, mirror: Transform2D, socket: Vector2, foot: Vector2, shade: Color) -> void:
	const THIGH_LENGTH := 16.0
	const SHIN_LENGTH := 18.0
	var reach := body.affine_inverse() * (mirror * foot) - socket
	var distance := clampf(reach.length(), 3.0, THIGH_LENGTH + SHIN_LENGTH - .02)
	var bend := acos(clampf((THIGH_LENGTH * THIGH_LENGTH + distance * distance - SHIN_LENGTH * SHIN_LENGTH)
		/ (2 * THIGH_LENGTH * distance), -1.0, 1.0))
	var upper_angle := reach.angle() - PI / 2.0 - bend
	var knee := socket + Vector2(0, THIGH_LENGTH).rotated(upper_angle)
	var shin_angle := (socket + reach.normalized() * distance - knee).angle() - PI / 2.0
	draw_part(body, chassis.leg, socket, Vector2(-7, -2), upper_angle, shade)
	segment(body, chassis.shin, knee, -chassis.shin_pivot, shin_angle, shade)

func articulated_body(mirror: Transform2D, height: float, tilt: float, dist: float) -> Transform2D:
	return mirror * Transform2D(tilt, Vector2(dist, -34 + roundf(height)))

func articulated_arm(body: Transform2D, arms: float, spread: Vector2) -> Transform2D:
	return body * Transform2D(arms, chassis.arm_mount + spread)

func weapon_transform(arm: Transform2D, arms: float, hand: Vector2, action: String, hand_unit := 1.0) -> Transform2D:
	var anchor := hand if action in ["shoot", "slash", "warn", "rail_sweep"] else hand + Vector2(-1, 1) * hand_unit
	var rotation_offset := aim_angle if action == "shoot" or action == "warn" else -0.11
	if action == "slash":
		rotation_offset = arms - 0.45
	elif action == "rail_sweep":
		rotation_offset = 0.0
	return arm * Transform2D(-arms + rotation_offset, anchor)

func firing_tip(direction: float, recoil: float) -> Vector2:
	if chassis.shin == null or weapon == null or weapon.muzzle.x < 0:
		return Vector2(53 * direction, -48)
	var mirror := Transform2D(Vector2(direction, 0), Vector2(0, 1), Vector2.ZERO)
	var body := articulated_body(mirror, sin(clock * 3.0), 0, -recoil * 3)
	var arms := -1.38 - recoil * 0.09
	var arm := articulated_arm(body, arms, Vector2.ZERO)
	return native_joint(weapon_transform(arm, arms, chassis.hand_offset, "shoot")) * (weapon.muzzle - weapon.grip)

func draw_weapon(arm: Transform2D, arms: float, shade: Color, hand: Vector2, hand_unit := 1.0) -> void:
	if weapon == null:
		return
	segment(weapon_transform(arm, arms, hand, pose, hand_unit), weapon.sprite, Vector2.ZERO, -weapon.grip, 0, shade)

func draw_part(parent: Transform2D, part: ScrapPart, anchor: Vector2, default_origin: Vector2,
		angle: float, shade: Color) -> void:
	var origin := -part.pivot if part.pivot.x >= 0 else default_origin
	segment(parent, part.texture, anchor, origin, angle, shade)

func native_joint(joint: Transform2D) -> Transform2D:
	joint.origin *= chassis.rig_unit_scale
	return joint

func segment(parent: Transform2D, picture: Texture2D, anchor: Vector2, origin: Vector2, angle: float, shade: Color) -> void:
	draw_set_transform_matrix(native_joint(parent * Transform2D(angle, anchor)))
	draw_texture(picture, origin, shade)
