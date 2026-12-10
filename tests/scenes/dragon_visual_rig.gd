extends ScrapRig
## Dragon v001 preview only. Joint coordinates and crops share the reference's pixel grid.

const ART := "res://assets/variants/dragon/v001/refit/"
const LAYOUT := ART + "layout.json"

var _layout: Dictionary
var _mirror: Node2D
var _body: Node2D
var _neck: Node2D
var _dorsal: Node2D
var _shoulder: Node2D
var _elbow: Node2D
var _wrist: Node2D
var _legs: Array[Dictionary] = []
var _grip: Node2D
var _gun: Sprite2D
var _muzzle: Marker2D
var _joint_nodes: Dictionary

func _ready() -> void:
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mirror = _axis(self, "Facing", Vector2.ZERO)
	_body = _axis(_mirror, "PelvisPivot", _point("body") - _point("frame"))
	_joint_nodes["body"] = _body
	_art(_body, "core", chassis.core.texture, chassis.core.pivot)
	_art(_body, "pelvis", chassis.pelvis, chassis.pelvis_pivot)
	_neck = _joint(_body, "neck", "body")
	_art(_neck, "head", chassis.head.texture, chassis.head.pivot)
	_dorsal = _joint(_body, "dorsal", "body")
	_art(_dorsal, "dorsal", chassis.dorsal.texture, chassis.dorsal.pivot)
	_art(_mount("booster"), "booster", chassis.booster.texture, chassis.booster.pivot)
	_art(_mount("shoulder"), "shoulder", chassis.shoulder.texture, chassis.shoulder.pivot)
	_shoulder = _joint(_body, "shoulder", "body")
	_art(_shoulder, "arm", chassis.arm.texture, chassis.arm.pivot)
	_elbow = _joint(_shoulder, "elbow", "shoulder")
	_art(_elbow, "forearm")
	_wrist = _joint(_elbow, "wrist", "elbow")
	_art(_wrist, "hand")
	_grip = _joint(_wrist, "grip", "wrist")
	_gun = _art(_grip, "pulse", weapon.sprite, weapon.grip)
	_muzzle = Marker2D.new()
	_muzzle.name = "Muzzle"
	_grip.add_child(_muzzle)
	_joint_nodes["muzzle"] = _muzzle
	_add_leg("rear", "rear_leg", "rear_shin", "rear_foot")
	_add_leg("front", "leg", "shin", "foot")
	apply_pose("idle", 0.0, 1.0)

func _process(delta: float) -> void:
	super._process(delta)
	apply_pose(pose, phase, facing)

func _draw() -> void:
	pass

func firing_tip(direction: float, recoil: float) -> Vector2:
	apply_pose("shoot", recoil, direction)
	return to_local(_muzzle.global_position)

func landmarks() -> Dictionary:
	var points := {}
	for key in _joint_nodes:
		var joint_node: Node2D = _joint_nodes[key]
		points[key] = to_local(joint_node.global_position)
	return points

func _vec(values: Array) -> Vector2:
	return Vector2(values[0], values[1])

func _point(key: String) -> Vector2:
	return _vec(_layout.frame_origin if key == "frame" else _layout.joint_positions[key])

func _axis(parent: Node2D, label: String, offset: Vector2) -> Node2D:
	var axis := Node2D.new()
	axis.name = label
	axis.position = offset
	parent.add_child(axis)
	return axis

func _joint(parent: Node2D, label: String, anchor: String) -> Node2D:
	var axis := _axis(parent, label.to_pascal_case(), _point(label) - _point(anchor))
	_joint_nodes[label] = axis
	return axis

func _mount(part: String) -> Node2D:
	return _axis(_body, part.to_pascal_case() + "ArmorMount",
		_vec(_layout.parts[part].reference_point) - _point("body"))

func _art(parent: Node2D, part: String, texture: Texture2D = null, pivot := Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = part.to_pascal_case() + "Sprite"
	sprite.centered = false
	sprite.texture = texture if texture else load(ART + part + ".png")
	sprite.offset = -pivot if texture else -_vec(_layout.parts[part].pivot)
	sprite.z_index = int(_layout.parts[part].z)
	parent.add_child(sprite)
	return sprite

func _add_leg(side: String, thigh_art: String, shin_art: String, boot_art: String) -> void:
	var hip := _joint(_body, side + "_hip", "body")
	var knee := _joint(hip, side + "_knee", side + "_hip")
	var ankle := _joint(knee, side + "_ankle", side + "_knee")
	if side == "front":
		_art(hip, thigh_art, chassis.leg.texture, chassis.leg.pivot)
		_art(knee, shin_art, chassis.shin, chassis.shin_pivot)
	else:
		_art(hip, thigh_art)
		_art(knee, shin_art)
	_art(ankle, boot_art)
	_joint(ankle, side + "_sole", side + "_ankle")
	_legs.append({"hip": hip, "knee": knee, "ankle": ankle,
		"rest_hip": _point(side + "_hip") - _point("frame"),
		"rest_ankle": _point(side + "_ankle") - _point("frame")})

func apply_pose(state: String, amount: float, direction: float) -> void:
	if _mirror == null:
		return
	_mirror.transform = Transform2D(Vector2(direction, 0), Vector2(0, 1), Vector2.ZERO)
	_body.position = _point("body") - _point("frame")
	_body.rotation = 0
	_neck.rotation = 0
	_dorsal.rotation = 0
	_shoulder.rotation = 0
	_elbow.rotation = 0
	_wrist.rotation = 0
	_grip.rotation = 0
	var rear_step := Vector2.ZERO
	var front_step := Vector2.ZERO
	var track_ground := true
	match state:
		"walk":
			var step := sin(gait) * clampf(absf(motion) / 170.0, 0.0, 1.0)
			var lift := cos(gait) * 5.0
			_body.position.y += roundf(1.5 * absf(step))
			rear_step = Vector2(roundf(-step * 5.0), minf(0.0, roundf(lift)))
			front_step = Vector2(roundf(step * 6.0), minf(0.0, roundf(-lift)))
			_shoulder.rotation = step * .085
			_elbow.rotation = -step * .055
		"jump", "fall":
			_body.rotation = -.07 if state == "jump" else .04
			_shoulder.rotation = .12
			rear_step = Vector2(1, -4)
			front_step = Vector2(-4, -8) if state == "jump" else Vector2(2, -2)
			track_ground = false
		"land":
			_body.position.y += roundf(4.0 * amount)
			_shoulder.rotation = -.08 * amount
		"dash":
			_body.position += Vector2(3, -3)
			_body.rotation = .13
			_neck.rotation = -.13
			_dorsal.rotation = -.065
			_shoulder.rotation = -.22
			_elbow.rotation = .12
			rear_step = Vector2(-5, -3)
			front_step = Vector2(-5, 0)
		"shoot":
			_shoulder.rotation = amount * .13
			_elbow.rotation = -amount * .15
			_grip.rotation = -_shoulder.rotation - _elbow.rotation
		"slash":
			_shoulder.rotation = lerpf(-1.61, .41, amount)
			_elbow.rotation = lerpf(-.55, .48, amount)
			_wrist.rotation = -.24
		"guard":
			_body.position.y += 2
			_shoulder.rotation = -.25
			_elbow.rotation = -.38
		"swap":
			_shoulder.rotation = -.29 * sin(amount * PI)
			_elbow.rotation = -.45 * sin(amount * PI)
		"hurt":
			_body.position.x -= roundf(2.0 * amount)
			_body.rotation = -.06 * amount
		"break":
			_body.position.y += roundf(amount * 10)
			_body.rotation = .24 * amount
			track_ground = false
	for i in range(_legs.size()):
		if state == "idle":
			_reset_leg(_legs[i])
		else:
			_place_leg(_legs[i], rear_step if i == 0 else front_step, track_ground)
	_gun.texture = weapon.sprite
	_gun.offset = -weapon.grip
	_muzzle.position = weapon.muzzle - weapon.grip
	var shade := Color.WHITE if flash <= 0 else Color(1.9, 1.65, 1.35)
	shade.a = 1.0 - amount if state == "break" else 1.0
	_mirror.modulate = shade

func _reset_leg(leg: Dictionary) -> void:
	leg.hip.rotation = 0
	leg.knee.rotation = 0
	leg.ankle.rotation = 0

func _place_leg(leg: Dictionary, offset: Vector2, flat: bool) -> void:
	var hip: Node2D = leg.hip
	var knee: Node2D = leg.knee
	var ankle: Node2D = leg.ankle
	var target: Vector2 = leg.rest_ankle + offset
	var goal := _body.transform.affine_inverse() * target - hip.position
	var upper := knee.position
	var lower := ankle.position
	var a := upper.length()
	var b := lower.length()
	var distance := clampf(goal.length(), absf(a - b) + .01, a + b - .01)
	var bend := signf(angle_difference((upper + lower).angle(), upper.angle()))
	var angle := goal.angle() + bend * acos(clampf((a * a + distance * distance - b * b) / (2 * a * distance), -1, 1))
	var first := Vector2.from_angle(angle) * a
	var second := Vector2.from_angle(goal.angle()) * distance - first
	hip.rotation = angle_difference(upper.angle(), angle)
	knee.rotation = angle_difference(lower.angle(), second.angle()) - hip.rotation
	ankle.rotation = -(_body.rotation + hip.rotation + knee.rotation) if flat else -knee.rotation * .4
