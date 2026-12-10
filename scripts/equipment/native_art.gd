extends RefCounted
## Native sprite pivots are measured in texture pixels. Rig joints use the
## original ROOK skeleton's units so every frame can reuse its poses and IK.

const DIRECTORY := "res://assets/variants/hd1x/v001/"
const ROOK := DIRECTORY + "rook_hd_"
const LAYOUT := preload("res://assets/variants/hd1x/v001/layout.json")

static func layout(frame: String) -> Dictionary:
	return LAYOUT.data[frame]

static func point(coords: Array) -> Vector2:
	return Vector2(coords[0], coords[1])

static func pivot(frame: String, slot: StringName) -> Vector2:
	return point(layout(frame)["pivots"][slot])

static func texture(frame: String, slot: StringName) -> Texture2D:
	return load(DIRECTORY + frame + "_" + slot + ".png") as Texture2D

static func chassis(frame: String) -> ScrapChassis:
	var model := ScrapChassis.new()
	model.silhouette = frame
	model.rig_unit_scale = float(layout(frame)["unit"])
	for slot: StringName in [&"head", &"core", &"leg", &"booster", &"arm", &"shoulder"]:
		var part := ScrapPart.new()
		part.slot = slot
		part.texture = texture(frame, slot)
		part.pivot = pivot(frame, slot)
		model.set(slot, part)
	model.pelvis = texture(frame, &"pelvis")
	model.pelvis_pivot = pivot(frame, &"pelvis")
	model.shin = texture(frame, &"shin")
	model.shin_pivot = pivot(frame, &"shin")
	return model
