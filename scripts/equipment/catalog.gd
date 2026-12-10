class_name ScrapCatalog
extends RefCounted

const WEAPONS := {
	"pulse": preload("res://resources/equipment/pulse.tres"),
	"blade": preload("res://resources/equipment/blade.tres"),
	"cannon": preload("res://resources/equipment/cannon.tres"),
}

static func weapon(id: String) -> ScrapWeapon:
	return WEAPONS.get(id, WEAPONS["pulse"]) as ScrapWeapon
