class_name ScrapWeapon
extends Resource

enum Mode { PULSE, BLADE, CANNON }

@export var id: String
@export var mode: Mode
@export var sprite: Texture2D
@export var icon: Texture2D
@export var grip := Vector2(5, 8)
@export var muzzle := Vector2(-1, -1)
@export var damage: int
@export var recovery: float
@export var windup: float
@export var energy: float
@export var reach: float
@export var projectile_speed: float
@export var stagger: float
