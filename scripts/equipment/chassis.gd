class_name ScrapChassis
extends Resource

@export var head: ScrapPart
@export var core: ScrapPart
@export var arm: ScrapPart
@export var leg: ScrapPart
@export var booster: ScrapPart
@export var shoulder: ScrapPart

# World pixels per skeleton unit. This scales joint translations only.
@export var rig_unit_scale := 1.0

@export var shin: Texture2D
@export var pelvis: Texture2D

# Populated on runtime extraction assemblies. Authored single-weapon rigs keep their original joints.
var dual_rig: bool = false
var arm_l: ScrapPart
var arm_r: ScrapPart
var shoulder_l: ScrapPart
var shoulder_r: ScrapPart
var weapon_l: ScrapWeapon
var weapon_r: ScrapWeapon
var dorsal_l: ScrapPart
var dorsal_r: ScrapPart

@export var dorsal: ScrapPart
@export var dorsal_mount := Vector2(-13, -26)
@export var head_mount := Vector2(4, -27)
@export var arm_mount := Vector2(10, -18)
@export var hand_offset := Vector2(0, 16)
@export var shin_pivot := Vector2(8, 3)
@export var pelvis_pivot := Vector2(12, 6)

@export var silhouette: StringName
