extends RefCounted
## Orthographic chest, helmet, backpack and legs, shaded in the equipped families' colors.
## Each character is one world pixel. The textured shoulders, manipulators and weapons attach
## outside these plates, so their silhouette follows the equipment in both projections.

const HEAD_FRONT: Array[String] = [
	".....kk....kkkk....kk.....",
	".....kaakkkaaaakkkaak.....",
	".....klhaaalhhlaaahlk.....",
	"....kkahhhlhhhhhlhhakk....",
	"...kllaaaahhllhhaaaallk...",
	"...kaakkkkkkkkkkkkkkaak...",
	"..ksskgggGggggggGgggkssk..",
	"..kskkkggggkkkkggggkkksk..",
	"..ksskakkkkbllbkkkkakssk..",
	"...kkkaalakksskkalaakkk...",
	".....kkaalbsddsblaakk.....",
	".......kkkbkddkbkkk.......",
	".........kkksskkk.........",
	"...........kkkk...........",
]
const HEAD_BACK: Array[String] = [
	".....kk....kkkk....kk.....",
	".....kaakkkaaaakkkaak.....",
	".....klhaaalhhlaaahlk.....",
	"....kkahhhlhhhhhlhhakk....",
	"...kllaaabkkkkkkbaaallk...",
	"...kaaaabkaaaaakbaaaaak...",
	"..ksskbbbkalllakkbbbssk...",
	"..ksskllbkadddakbllkssk...",
	"..ksskbbbkadddakbbbkssk...",
	"...kkkaabkalllakbaakkk....",
	".....kkabkksdskkbakk......",
	".......kkksdddskkk........",
	".........kkksskkk.........",
	"...........kkkk...........",
]
const CORE_FRONT: Array[String] = [
	"......kkkkkk........kkkkkk......",
	"....kkhlllsskkkkkkkksslllhkk....",
	"..kkhhlllaaakskddkskaaalllhhkk..",
	".khllllaaabbaksssskabbaaallllhk.",
	"kllaaaaaaaabbksssskbbaaaaaaaallk",
	"klaaahhhlllaabksskbbaalllhhhaaak",
	"klaaaaaaallabbkkkkbbllaaaaaaaalk",
	"kbbaaaaakksskkddddkksskkaaaaabbk",
	".kbbaakksddkaaggggaakddskkaabbk.",
	".kkaakksdddkagGGGGgakdddskkaakk.",
	"..kskkkdsddkagGGGGgakddsddkkksk.",
	"..kssskdsddkaaggggaakddsddksssk.",
	"...kdsskkssskkddddkkssskkssddk..",
	"...kbbasssddsskkkkssddsssabbk...",
	"....kbbaaakksssssssskkkaabbk....",
	".....kkabbakdskkkksdkbabbkk.....",
	"......kssbaksddssddskabssk......",
	".......ksbbkksssssskkbbsk.......",
	"........kkddkkkkkkkkddkk........",
	".........kssssddddssssk........",
	"..........kkkkkkkkkkkk..........",
]
const CORE_BACK: Array[String] = [
	"....kkkkkkkk........kkkkkkkk....",
	"..kklllaaaaakkkkkkkkaaaaalllkk..",
	".klllaakksdskssssssksdskkaalllk.",
	"klhaaaakdddkkddddddkkdddkaaaahlk",
	"klaabbbksssksllllllskssskbbbaalk",
	"kbbksskdddkssddddddsskdddksskbbk",
	".kbksdkssskksssssssskkssskdskbk.",
	".ksksdkdddkssddddddsskdddksdksk.",
	".kksddkssskksssssssskkssskddskk.",
	"..kssddkddkssddddddsskddkddssk..",
	"..kbbssksskksssssssskksskssbbk..",
	"...kbbakddkssddddddsskddkabbk...",
	"....kbbksskksssssssskksskbbk....",
	".....kakdddksllllllskdddkak.....",
	".....kkksssskkkkkkkksssskkk.....",
	"......ksdddddssssssdddddsk......",
	".......kkksddssssssddskkk.......",
	".........kssskkddkksssk.........",
	"..........kkksssssskkk..........",
	".............kkkkkk.............",
]
const LEG_FRONT: Array[String] = [
	"...kkkkkkk...", "..kssdddssk..", "..kshlllhsk..", ".khhlllaaaak.",
	".klllaaaabbk.", ".klaaaaabbbk.", "..kaahaaabk..", "..kaallabbk..",
	"..kbbaabbbk..", "..kkbdddbkk..", "...ksssssk...", "..klllllask..",
	".khllaaabbsk.", ".klaaaaabbsk.", "..kbbbbbbsk..", "...ksddskk...",
	"..kkshllakk..", "..khllaaabk..", "..kllaaabbk..", "..kaaaaabbk..",
	"..kbaalabsk..", "..kbaaaabsk..", "..ksbbabbsk..", "..kssbbsssk..",
	"..kssddsssk..", ".kkllaaasskk.", ".klllaaabbbk.", "kllllaaabbbbk",
	"ksssddddddssk", "kkkkkkkkkkkkk",
]
const LEG_BACK: Array[String] = [
	"...kkkkkkk...", "..kssdddssk..", "..kssbbassk..", ".kbaabbbassk.",
	".kaabkdskabk.", ".kbbakdskbbk.", "..kbakdskbk..", "..kbakdskbk..",
	"..ksbkdsksk..", "..kkddddskk..", "...kssddsk...", "..ksddddssk..",
	".kssddssddsk.", ".kssddddddsk.", "..ksddddssk..", "...ksddskk...",
	"..kksddsskk..", "..kaldssabk..", "..kaldssabk..", "..kaldssabk..",
	"..kbldssbbk..", "..kbldssbbk..", "..ksddssbsk..", "..ksssddssk..",
	"..kssddsssk..", ".kkbaaaasskk.", ".kbaabbdsssk.", "kbbbbbdddsssk",
	"kssdddddddssk", "kkkkkkkkkkkkk",
]
const PACK: Array[String] = [
	".....kkkkkkkkkk.....",
	"..kkkkssllllsskkkk..",
	".ksllkssaaaasskllsk.",
	"kslaaksssssssskaalsk",
	"ksaaakssddddsskaaask",
	"ksabaksdssssdskabask",
	"ksbbaksddddddskabbsk",
	"kdssaksdssssdskassdk",
	"kdssaksddddddskassdk",
	"ksbbaksdssssdskabbsk",
	"ksbbakssddddsskabbsk",
	"ksbbakkkkkkkkkkabbsk",
	"kddssskssddssksssddk",
	"ksllskksddddskksllsk",
	"ksdddkksdsssdkkdddsk",
	"kshllskksssskksllhsk",
	"kssddsskkkkkkssddssk",
	"kskggksk....kskggksk",
	"kkgGGgkk....kkgGGgkk",
	".kggggk......kggggk.",
	"..kkkk........kkkk..",
]
# Dark armor, face, bevel, light-catching edge, emission. Swatches follow the side sprites.
const PALETTES: Dictionary = {
	"rook": ["744237","c27d49","d59557","e4a867","74eedb"],
	"rivet": ["603246","af4962","c26371","ee8792","ffbf91"],
	"sentry": ["374667","646997","929ad2","aba9e0","ff8197"],
	"bulwark": ["65573b","99804d","c2a064","dbb977","ff8a61"],
	"kite": ["345066","527986","879faf","adbbba","ffd47c"],
	"dragon": ["744237","a35132","cc713c","e99d53","74eedb"],
	"stalker": ["442a39","702d48","a33b53","e97977","e3a334"],
	"helios": ["293447","40436c","525782","7976a4","7aebf3"],
	"valkyrie": ["3c5170","496a93","a2a2be","d5dee8","7aebf3"],
}
static var plates: Dictionary = {}

static func family(part: ScrapPart) -> String:
	var path: String = part.texture.resource_path
	return "dragon" if "/dragon/" in path else path.get_file().get_slice("_", 0)

static func plate(rows: Array[String], part: ScrapPart, key: String) -> Texture2D:
	var name: String = family(part)
	var cache_key: String = key + "/" + name
	if plates.has(cache_key):
		return plates[cache_key]
	var swatches: Array = PALETTES.get(name, PALETTES["rook"])
	var colors: Dictionary = {"k": Color("#0a111a"), "d": Color("#273742"), "s": Color("#475962"),
		"b": Color(swatches[0]), "a": Color(swatches[1]), "l": Color(swatches[2]), "h": Color(swatches[3]),
		"g": Color(swatches[4]), "G": Color(swatches[4]).lightened(0.66)}
	var width: int = rows[0].length()
	var pixels: Image = Image.create_empty(width, rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in mini(width, row.length()):
			if row[x] != ".":
				pixels.set_pixel(x, y, colors[row[x]])
	var texture: Texture2D = ImageTexture.create_from_image(pixels)
	plates[cache_key] = texture
	return texture

static func armor(rig: Node2D, tex: Texture2D, at: Vector2, width: int, height: int, flip: bool = false) -> void:
	rig.draw_set_transform(at, 0, Vector2(-1 if flip else 1, 1))
	rig.draw_texture_rect(tex, Rect2(-floorf(width * 0.5), -height, width, height), false)
	rig.draw_set_transform_matrix(Transform2D.IDENTITY)

static func hardpoint(rig: Node2D, chassis: ScrapChassis, left: bool, sign_x: int, back: bool) -> void:
	var dorsal: ScrapPart = chassis.dorsal_l if left else chassis.dorsal_r
	if dorsal == null:
		return
	var size: Vector2 = dorsal.texture.get_size()
	var anchor: Vector2 = Vector2(sign_x * 15, -49)
	rig.draw_set_transform_matrix(Transform2D(Vector2(sign_x, 0), Vector2.DOWN, anchor))
	# Long rails swing up over their own shoulder; compact missile packs stay upright.
	if size.x > size.y * 1.5:
		var matrix: Transform2D = Transform2D(Vector2(sign_x, 0), Vector2.DOWN, anchor) * Transform2D(-0.96, Vector2.ZERO)
		rig.draw_set_transform_matrix(matrix)
		rig.draw_texture(dorsal.texture, Vector2(-6, -size.y * .5).round(), Color.WHITE if back else Color("#aebbc7"))
	else:
		rig.draw_texture(dorsal.texture, Vector2(-size.x * .25, -size.y + 2).round(), Color.WHITE if back else Color("#b7c2ca"))
	rig.draw_set_transform_matrix(Transform2D.IDENTITY)

static func manipulator(rig: Node2D, chassis: ScrapChassis, left: bool, sign_x: int, back: bool) -> void:
	var arm: ScrapPart = chassis.arm_l if left else chassis.arm_r
	var shoulder: ScrapPart = chassis.shoulder_l if left else chassis.shoulder_r
	var gun: ScrapWeapon = chassis.weapon_l if left else chassis.weapon_r
	var arm_x: int = sign_x * 20
	armor(rig, arm.texture, Vector2(arm_x, -27), 14, 24, sign_x < 0)
	var shoulder_width: int = clampi(shoulder.texture.get_width() - 2, 17, 27)
	armor(rig, shoulder.texture, Vector2(arm_x, -44), shoulder_width, 15, sign_x < 0)
	if gun != null:
		var wrist: Transform2D = Transform2D(Vector2(sign_x, 0), Vector2.DOWN, Vector2(sign_x * 22, -29))
		var angle: float = 0.38 if gun.mode == ScrapWeapon.Mode.BLADE else 0.80
		rig.draw_set_transform_matrix(wrist * Transform2D(angle, Vector2.ZERO))
		rig.draw_texture(gun.sprite, -gun.grip, Color("#bfcbd0") if back else Color.WHITE)
		rig.draw_set_transform_matrix(Transform2D.IDENTITY)

static func render(rig: Node2D, chassis: ScrapChassis, back: bool) -> void:
	var side: int = -1 if back else 1
	var core_width: int = 37 if family(chassis.core) in ["bulwark", "helios"] else 32
	var leg_width: int = 16 if family(chassis.leg) == "bulwark" else 13
	var helmet_width: int = 27 if family(chassis.head) == "bulwark" else 23
	var pack_width: int = clampi(chassis.booster.texture.get_width(), 18, 29)
	var suffix: String = "rear" if back else "front"
	if not back:
		armor(rig, plate(PACK, chassis.booster, "pack"), Vector2(0, -34), pack_width + 12, 27)
		hardpoint(rig, chassis, true, side, false)
		hardpoint(rig, chassis, false, -side, false)
	var leg: Texture2D = plate(LEG_BACK if back else LEG_FRONT, chassis.leg, "leg_" + suffix)
	armor(rig, leg, Vector2(-9, 0), leg_width, 34, true)
	armor(rig, leg, Vector2(9, 0), leg_width, 34)
	armor(rig, chassis.pelvis, Vector2(0, -27), 25, 12)
	if back:
		manipulator(rig, chassis, true, side, true)
		manipulator(rig, chassis, false, -side, true)
	var core: Texture2D = plate(CORE_BACK if back else CORE_FRONT, chassis.core, "core_" + suffix)
	armor(rig, core, Vector2(0, -34), core_width, 24)
	var head: Texture2D = plate(HEAD_BACK if back else HEAD_FRONT, chassis.head, "head_" + suffix)
	armor(rig, head, Vector2(0, -53), helmet_width, 15)
	if back:
		hardpoint(rig, chassis, true, side, true)
		hardpoint(rig, chassis, false, -side, true)
		armor(rig, plate(PACK, chassis.booster, "pack"), Vector2(0, -31), pack_width, 29)
	else:
		manipulator(rig, chassis, true, side, false)
		manipulator(rig, chassis, false, -side, false)
