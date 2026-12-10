class_name ScrapLoadoutDB
extends RefCounted

const NATIVE_ART = preload("res://scripts/equipment/native_art.gd")

const EQUIP_SLOTS := ["head", "core", "arms_l", "arms_r", "legs", "booster", "main_1", "main_2", "dorsal_1", "dorsal_2"]
const FRAME_SLOTS := ["head", "core", "arms_l", "arms_r", "legs", "booster"]

const DEFAULT_FRAME := {
	"head": "rook_head",
	"core": "rook_core",
	"arms_l": "rook_arms",
	"arms_r": "rook_arms",
	"legs": "rook_legs",
	"booster": "rook_booster",
}

const AFFIXES := {
	"cool_12": {"reload": 0.12, "ko": "냉각·재장전 +12%", "en": "Reload & Cool +12%"},
	"feather_20": {"weight_mult": -0.20, "ko": "경량 가공 -20%kg", "en": "Lightweight -20%kg"},
	"en_cell_15": {"energy": 15.0, "ko": "보조 콘덴서 +15 EN", "en": "Capacitor +15 EN"},
	"plating_18": {"health": 18.0, "ko": "반응 장갑 +18 HP", "en": "Plating +18 HP"},
	"parry_cd": {"parry_dorsal_cd": 1.5, "ko": "패링 시 등무장 -1.5초", "en": "Parry Dorsal -1.5s"},
	"overcharge_10": {"damage_mult": 0.10, "ko": "출력 증폭 +10% 화력", "en": "Overcharge +10% DMG"},
	"thruster_save": {"dash_save": 0.15, "ko": "추진 연비 -15% EN", "en": "Boost Save -15% EN"},
	"wide_sensor": {"sensor_angle": 12.0, "ko": "광각 센서 +12°", "en": "Wide Sensor +12°"},
	"cargo_plus": {"cargo_slots": 1, "ko": "확장 적재함 +1칸", "en": "Extra Cargo +1"},
	"servo_load": {"weight_limit": 10.0, "ko": "강화 서보 +10kg 하중", "en": "Servo Load +10kg"},
}

const PARTS := {
	# --- HEADS ---
	"rook_head": {
		"slot_type": "head", "family": "rook", "weight": 6.0, "scrap": 22,
		"energy": 10.0, "sensor_range": 280.0, "sensor_angle": 28.0,
		"tex": NATIVE_ART.ROOK + "head.png",
		"ko": "ROOK 표준 헤드", "en": "ROOK Std Head",
	},
	"sentry_head": {
		"slot_type": "head", "family": "sentry", "weight": 6.5, "scrap": 30,
		"energy": 16.0, "sensor_range": 410.0, "sensor_angle": 36.0,
		"tex": "res://assets/parts/sentry_head.png",
		"ko": "센트리 광학 헤드", "en": "Sentry Optic Head",
	},
	"kite_head": {
		"slot_type": "head", "family": "kite", "weight": 4.5, "scrap": 32,
		"energy": 14.0, "sensor_range": 350.0, "sensor_angle": 48.0,
		"tex": "res://assets/parts/kite_head.png",
		"ko": "카이트 대공 레이더", "en": "Kite Sky-Radar",
	},
	"bulwark_head": {
		"slot_type": "head", "family": "bulwark", "weight": 8.5, "scrap": 30,
		"energy": 8.0, "health": 16.0, "sensor_range": 250.0, "sensor_angle": 24.0,
		"tex": "res://assets/parts/bulwark_head.png",
		"ko": "벌워크 중장갑 헤드", "en": "Bulwark Visor",
	},
	"dragon_head": {
		"slot_type": "head", "family": "dragon", "weight": 6.0, "scrap": 48,
		"energy": 22.0, "sensor_range": 390.0, "sensor_angle": 44.0,
		"tex": "res://assets/variants/dragon/v001/refit/head.png", "pivot": Vector2(6, 13),
		"ko": "드래곤 강습 헤드", "en": "Dragon Crest Head",
	},

	# --- CORES ---
	"helios_core": {
		"slot_type": "core", "family": "helios", "weight": 20.0, "scrap": 72,
		"health": 162.0, "energy": 136.0, "armor": 0.15, "en_regen": 48.0, "cargo_slots": 7,
		"tex": "res://assets/parts/helios_core.png", "pelvis_tex": NATIVE_ART.ROOK + "pelvis.png",
		"ko": "헬리오스 코어", "en": "Helios Core",
	},
	"rook_core": {
		"slot_type": "core", "family": "rook", "weight": 18.0, "scrap": 28,
		"health": 120.0, "energy": 90.0, "armor": 0.06, "en_regen": 34.0, "cargo_slots": 5,
		"tex": NATIVE_ART.ROOK + "core.png", "pelvis_tex": NATIVE_ART.ROOK + "pelvis.png",
		"ko": "ROOK 회수 코어", "en": "ROOK Salvage Core",
	},
	"kite_core": {
		"slot_type": "core", "family": "kite", "weight": 13.0, "scrap": 35,
		"health": 98.0, "energy": 112.0, "armor": 0.04, "en_regen": 42.0, "cargo_slots": 4,
		"tex": "res://assets/parts/kite_core.png", "pelvis_tex": NATIVE_ART.ROOK + "pelvis.png",
		"ko": "카이트 경량 반응로", "en": "Kite Aero Core",
	},
	"bulwark_core": {
		"slot_type": "core", "family": "bulwark", "weight": 25.0, "scrap": 38,
		"health": 168.0, "energy": 86.0, "armor": 0.16, "en_regen": 30.0, "cargo_slots": 7,
		"tex": "res://assets/parts/bulwark_core.png", "pelvis_tex": NATIVE_ART.ROOK + "pelvis.png",
		"ko": "벌워크 요새 코어", "en": "Bulwark Bastion Core",
	},
	"rivet_core": {
		"slot_type": "core", "family": "rivet", "weight": 16.0, "scrap": 30,
		"health": 132.0, "energy": 96.0, "armor": 0.09, "en_regen": 37.0, "cargo_slots": 5,
		"tex": "res://assets/parts/rivet_core.png", "pelvis_tex": NATIVE_ART.ROOK + "pelvis.png",
		"ko": "리벳 돌격 코어", "en": "Rivet Breacher Core",
	},
	"dragon_core": {
		"slot_type": "core", "family": "dragon", "weight": 19.0, "scrap": 62,
		"health": 154.0, "energy": 118.0, "armor": 0.13, "en_regen": 41.0, "cargo_slots": 6,
		"tex": "res://assets/variants/dragon/v001/refit/core.png", "pivot": Vector2(18, 17),
		"pelvis_tex": "res://assets/variants/dragon/v001/refit/pelvis.png",
		"ko": "드래곤 과출력 코어", "en": "Dragon Reactor Core",
	},

	# --- ARMS + SHOULDER ---
	"dreadnought_arms": {
		"slot_type": "arms", "family": "dreadnought", "weight": 8.0, "scrap": 68,
		"reload": 0.28, "melee_mult": 1.18, "parry_bonus": 0.04, "guard_mult": 0.68,
		"tex": "res://assets/parts/dreadnought_arm.png", "pivot": Vector2(8, 5),
		"shoulder_tex": "res://assets/parts/dreadnought_shoulder.png", "shoulder_pivot": Vector2(12, 8),
		"ko": "드레드노트 공성암", "en": "Dreadnought Siege Arms",
	},
	"aegis_arms": {
		"slot_type": "arms", "family": "aegis", "weight": 7.25, "scrap": 22,
		"reload": 0.12, "melee_mult": 1.08, "parry_bonus": 0.07, "guard_mult": 0.62,
		"tex": NATIVE_ART.ROOK + "arm.png", "shoulder_tex": "res://assets/parts/aegis_shoulder.png",
		"ko": "이지스 방패암", "en": "Aegis Shield Arms",
	},
	"rook_arms": {
		"slot_type": "arms", "family": "rook", "weight": 5.5, "scrap": 16,
		"reload": 0.0, "melee_mult": 1.0, "parry_bonus": 0.0, "guard_mult": 1.0,
		"tex": NATIVE_ART.ROOK + "arm.png", "shoulder_tex": NATIVE_ART.ROOK + "shoulder.png",
		"ko": "ROOK 작업 암+어깨", "en": "ROOK Manipulators",
	},
	"rivet_arms": {
		"slot_type": "arms", "family": "rivet", "weight": 5.0, "scrap": 18,
		"reload": 0.06, "melee_mult": 1.24, "parry_bonus": 0.04, "guard_mult": 0.92,
		"tex": "res://assets/parts/rivet_arm.png", "shoulder_tex": "res://assets/parts/rivet_shoulder.png",
		"ko": "리벳 절단 암+어깨", "en": "Rivet Ripper Arms",
	},
	"sentry_arms": {
		"slot_type": "arms", "family": "sentry", "weight": 5.25, "scrap": 18,
		"reload": 0.20, "melee_mult": 0.95, "parry_bonus": 0.0, "guard_mult": 1.0,
		"tex": "res://assets/parts/sentry_arm.png", "shoulder_tex": "res://assets/parts/sentry_shoulder.png",
		"ko": "센트리 사격통제 암", "en": "Sentry Loader Arms",
	},
	"bulwark_arms": {
		"slot_type": "arms", "family": "bulwark", "weight": 7.5, "scrap": 19,
		"reload": 0.08, "melee_mult": 1.10, "parry_bonus": 0.05, "guard_mult": 0.72,
		"tex": "res://assets/parts/bulwark_arm.png", "shoulder_tex": "res://assets/parts/bulwark_shoulder.png",
		"ko": "벌워크 중장갑 견갑암", "en": "Bulwark Shield Arms",
	},
	"dragon_arms": {
		"slot_type": "arms", "family": "dragon", "weight": 6.0, "scrap": 32,
		"reload": 0.22, "melee_mult": 1.26, "parry_bonus": 0.06, "guard_mult": 0.80,
		"tex": "res://assets/variants/dragon/v001/refit/arm.png", "pivot": Vector2(4, 5),
		"shoulder_tex": "res://assets/variants/dragon/v001/refit/shoulder.png", "shoulder_pivot": Vector2(9, 8),
		"ko": "드래곤 어설트 서보암", "en": "Dragon Assault Arms",
	},

	# --- LEGS ---
	"stalker_legs": {
		"slot_type": "legs", "family": "stalker", "weight": 12.0, "scrap": 38,
		"speed": 224.0, "jump_speed": 376.0, "weight_limit": 68.0,
		"tex": "res://assets/parts/stalker_leg.png",
		"ko": "스토커 도약각", "en": "Stalker Jump Legs",
	},
	"rook_legs": {
		"slot_type": "legs", "family": "rook", "weight": 15.0, "scrap": 25,
		"speed": 189.0, "jump_speed": 341.0, "weight_limit": 72.0,
		"tex": NATIVE_ART.ROOK + "leg.png", "shin_tex": NATIVE_ART.ROOK + "shin.png",
		"ko": "ROOK 표준 이족각", "en": "ROOK Biped Legs",
	},
	"kite_legs": {
		"slot_type": "legs", "family": "kite", "weight": 11.0, "scrap": 33,
		"speed": 218.0, "jump_speed": 368.0, "weight_limit": 60.0,
		"tex": "res://assets/parts/kite_leg.png", "shin_tex": NATIVE_ART.ROOK + "shin.png",
		"ko": "카이트 역관절 경량각", "en": "Kite Reverse Legs",
	},
	"bulwark_legs": {
		"slot_type": "legs", "family": "bulwark", "weight": 21.0, "scrap": 36,
		"speed": 168.0, "jump_speed": 332.0, "weight_limit": 104.0,
		"tex": "res://assets/parts/bulwark_leg.png", "shin_tex": NATIVE_ART.ROOK + "shin.png",
		"ko": "벌워크 중하중 각부", "en": "Bulwark Heavy Legs",
	},
	"rivet_legs": {
		"slot_type": "legs", "family": "rivet", "weight": 14.0, "scrap": 30,
		"speed": 203.0, "jump_speed": 350.0, "weight_limit": 76.0,
		"tex": "res://assets/parts/rivet_leg.png", "shin_tex": NATIVE_ART.ROOK + "shin.png",
		"ko": "리벳 기동 각부", "en": "Rivet Dash Legs",
	},
	"dragon_legs": {
		"slot_type": "legs", "family": "dragon", "weight": 16.0, "scrap": 56,
		"speed": 212.0, "jump_speed": 360.0, "weight_limit": 88.0,
		"tex": "res://assets/variants/dragon/v001/refit/leg.png", "pivot": Vector2(11, 4),
		"shin_tex": "res://assets/variants/dragon/v001/refit/shin.png", "shin_pivot": Vector2(14, 3),
		"ko": "드래곤 발톱 역관절", "en": "Dragon Talon Legs",
	},

	# --- BOOSTERS ---
	"seraph_wings": {
		"slot_type": "booster", "family": "seraph", "weight": 9.0, "scrap": 78,
		"dash_speed": 590.0, "air_dashes": 3, "dash_cost": 16.0,
		"tex": "res://assets/parts/seraph_wings.png", "pivot": Vector2(14, 12),
		"ko": "세라프 기동익", "en": "Seraph Wings",
	},
	"valkyrie_booster": {
		"slot_type": "booster", "family": "valkyrie", "weight": 8.0, "scrap": 64,
		"dash_speed": 564.0, "air_dashes": 3, "dash_cost": 18.0,
		"tex": "res://assets/parts/valkyrie_booster.png",
		"ko": "발키리 부스터", "en": "Valkyrie Booster",
	},
	"rook_booster": {
		"slot_type": "booster", "family": "rook", "weight": 8.0, "scrap": 24,
		"dash_speed": 504.0, "air_dashes": 1, "dash_cost": 25.0,
		"tex": NATIVE_ART.ROOK + "booster.png",
		"ko": "ROOK 표준 부스터", "en": "ROOK Thruster",
	},
	"kite_booster": {
		"slot_type": "booster", "family": "kite", "weight": 7.0, "scrap": 36,
		"dash_speed": 528.0, "air_dashes": 2, "dash_cost": 20.0,
		"tex": "res://assets/parts/kite_booster.png",
		"ko": "카이트 2단 에어로젯", "en": "Kite Dual-Jet",
	},
	"bulwark_booster": {
		"slot_type": "booster", "family": "bulwark", "weight": 10.0, "scrap": 30,
		"dash_speed": 485.0, "air_dashes": 1, "dash_cost": 21.0,
		"tex": "res://assets/parts/bulwark_booster.png",
		"ko": "벌워크 고토크 추진기", "en": "Bulwark Torque Pack",
	},
	"dragon_booster": {
		"slot_type": "booster", "family": "dragon", "weight": 8.5, "scrap": 60,
		"dash_speed": 556.0, "air_dashes": 2, "dash_cost": 19.0,
		"tex": "res://assets/variants/dragon/v001/refit/booster.png", "pivot": Vector2(9, 13),
		"ko": "드래곤 강습 호버젯", "en": "Dragon Hover-Jet",
	},

	# --- MAIN WEAPONS (main_1 / main_2) ---
	"rail_repeater": {
		"slot_type": "main", "kind": "plasma_lance", "weight": 10.0, "scrap": 72,
		"damage": 26, "ammo_max": 10, "interval": 0.21, "reload_time": 1.65, "en_cost": 3.0,
		"reach": 670.0, "speed": 840.0, "stagger": 0.11,
		"tex": "res://assets/parts/rail_repeater.png", "icon": "res://assets/ui/cannon.png",
		"grip": Vector2(6, 9), "muzzle": Vector2(34, 8),
		"ko": "연발 레일포", "en": "Rail Repeater",
	},
	"cryo_lance": {
		"slot_type": "main", "kind": "plasma_lance", "weight": 9.0, "scrap": 66,
		"damage": 52, "ammo_max": 8, "interval": 0.40, "reload_time": 1.20, "en_cost": 5.0,
		"reach": 620.0, "speed": 680.0, "stagger": 0.22,
		"tex": "res://assets/parts/cryo_lance.png", "icon": "res://assets/ui/cannon.png",
		"grip": Vector2(5, 8), "muzzle": Vector2(37, 8),
		"ko": "극저온 랜스", "en": "Cryo Lance",
	},
	"pulse": {
		"slot_type": "main", "kind": "pulse", "weight": 6.0, "scrap": 24,
		"damage": 13, "ammo_max": 14, "interval": 0.22, "reload_time": 1.05, "en_cost": 0.0,
		"reach": 580.0, "speed": 635.0, "stagger": 0.05,
		"tex": "res://assets/parts/pulse.png", "icon": "res://assets/ui/pulse.png",
		"ko": "펄스 라이플", "en": "Pulse Rifle",
	},
	"blade": {
		"slot_type": "main", "kind": "blade", "weight": 5.0, "scrap": 30,
		"damage": 42, "ammo_max": 3, "interval": 0.36, "reload_time": 0.78, "en_cost": 0.0,
		"reach": 72.0, "speed": 0.0, "stagger": 0.19,
		"tex": "res://assets/parts/blade.png", "icon": "res://assets/ui/blade.png",
		"ko": "에너지 블레이드", "en": "Energy Blade",
	},
	"cannon": {
		"slot_type": "main", "kind": "cannon", "weight": 12.5, "scrap": 34,
		"damage": 69, "ammo_max": 4, "interval": 0.74, "reload_time": 1.55, "en_cost": 0.0,
		"reach": 500.0, "speed": 445.0, "stagger": 0.25,
		"tex": "res://assets/parts/cannon.png", "icon": "res://assets/ui/cannon.png",
		"ko": "중량형 캐논", "en": "Heavy Cannon",
	},
	"scatter": {
		"slot_type": "main", "kind": "scatter", "weight": 8.0, "scrap": 34,
		"damage": 11, "pellets": 4, "ammo_max": 6, "interval": 0.52, "reload_time": 1.25, "en_cost": 0.0,
		"reach": 290.0, "speed": 560.0, "stagger": 0.14,
		"tex": "res://assets/parts/pulse.png", "icon": "res://assets/ui/pulse.png",
		"ko": "스캐터 샷건", "en": "Scatter Shotgun",
	},
	"plasma_lance": {
		"slot_type": "main", "kind": "plasma_lance", "weight": 9.5, "scrap": 68, "hybrid": true,
		"damage": 46, "ammo_max": 7, "interval": 0.44, "reload_time": 1.30, "en_cost": 6.0,
		"reach": 590.0, "speed": 610.0, "stagger": 0.20,
		"grip": Vector2(10, 12), "muzzle": Vector2(32, 5),
		"tex": "res://assets/variants/dragon/v001/refit/pulse.png", "icon": "res://assets/ui/cannon.png",
		"ko": "플라즈마 랜스 건", "en": "Plasma Lance",
	},
	"shock_blade": {
		"slot_type": "main", "kind": "shock_blade", "weight": 7.0, "scrap": 66, "hybrid": true,
		"damage": 48, "wave_damage": 26, "ammo_max": 3, "interval": 0.35, "reload_time": 0.75, "en_cost": 4.0,
		"reach": 76.0, "speed": 520.0, "stagger": 0.22,
		"tex": "res://assets/parts/blade.png", "icon": "res://assets/ui/blade.png",
		"ko": "충격파 블레이드", "en": "Shockwave Blade",
	},

	# --- DORSAL / SHOULDER WEAPONS (dorsal_1 / dorsal_2) ---
	"orbital_funnel": {
		"slot_type": "dorsal", "kind": "missile", "weight": 9.0, "scrap": 78,
		"damage": 29, "salvo": 4, "ammo_max": 1, "interval": 0.16, "reload_time": 3.6, "en_cost": 9.0,
		"reach": 660.0, "speed": 610.0, "stagger": 0.12,
		"tex": "res://assets/parts/orbital_funnel.png", "icon": "res://assets/ui/pulse.png", "pivot": Vector2(9, 21),
		"ko": "궤도 유도 포드", "en": "Orbital Funnel",
	},
	"mortar_pod": {
		"slot_type": "dorsal", "kind": "flak", "weight": 10.0, "scrap": 42,
		"damage": 23, "salvo": 4, "ammo_max": 1, "interval": 0.22, "reload_time": 3.2, "en_cost": 0.0,
		"reach": 430.0, "speed": 540.0, "stagger": 0.20,
		"tex": "res://assets/parts/mortar_shoulder.png", "icon": "res://assets/ui/cannon.png",
		"pivot": Vector2(9, 12),
		"ko": "박격포 포드", "en": "Mortar Pod",
	},
	"micro_missile": {
		"slot_type": "dorsal", "kind": "missile", "weight": 7.5, "scrap": 34,
		"damage": 24, "salvo": 3, "ammo_max": 1, "interval": 0.2, "reload_time": 3.1, "en_cost": 0.0,
		"reach": 560.0, "speed": 470.0, "stagger": 0.12,
		"tex": "res://assets/parts/kite_booster.png", "icon": "res://assets/ui/pulse.png",
		"ko": "마이크로 미사일 포드", "en": "Micro-Missile Pod",
	},
	"back_rail": {
		"slot_type": "dorsal", "kind": "rail", "weight": 11.5, "scrap": 38,
		"damage": 82, "ammo_max": 1, "interval": 0.25, "reload_time": 4.2, "en_cost": 10.0,
		"reach": 640.0, "speed": 820.0, "stagger": 0.30,
		"tex": "res://assets/parts/sentry_rail.png", "icon": "res://assets/ui/cannon.png",
		"ko": "등부 레일캐논", "en": "Dorsal Railcannon",
	},
	"flak_burst": {
		"slot_type": "dorsal", "kind": "flak", "weight": 8.5, "scrap": 34,
		"damage": 18, "salvo": 4, "ammo_max": 1, "interval": 0.2, "reload_time": 3.4, "en_cost": 0.0,
		"reach": 380.0, "speed": 520.0, "stagger": 0.16,
		"tex": "res://assets/parts/bulwark_shoulder.png", "icon": "res://assets/ui/cannon.png",
		"ko": "대공 플랙 포드", "en": "AA Flak Pod",
	},
	"aegis_pack": {
		"slot_type": "dorsal", "kind": "aegis", "weight": 6.5, "scrap": 36,
		"damage": 0, "en_restore": 38.0, "shield_time": 1.35, "ammo_max": 1, "interval": 0.2, "reload_time": 6.5, "en_cost": 0.0,
		"reach": 0.0, "speed": 0.0, "stagger": 0.0,
		"tex": "res://assets/parts/rook_booster.png", "icon": "res://assets/ui/blade.png",
		"ko": "이지스 방열 축전기", "en": "Aegis Capacitor",
	},
	"drake_siege": {
		"slot_type": "dorsal", "kind": "drake_siege", "weight": 13.5, "scrap": 74, "hybrid": true,
		"damage": 92, "salvo": 2, "ammo_max": 1, "interval": 0.25, "reload_time": 4.4, "en_cost": 12.0,
		"reach": 660.0, "speed": 800.0, "stagger": 0.34,
		"tex": "res://assets/variants/dragon/v001/refit/dorsal.png", "icon": "res://assets/ui/cannon.png",
		"ko": "드레이크 공성포", "en": "Drake Siege Gun",
	},
}

const HYBRID_RECIPES := [
	{"id": "rec_plasma_lance", "a": "pulse", "b": "cannon", "scrap": 45, "out": "plasma_lance"},
	{"id": "rec_shock_blade", "a": "blade", "b": "rivet_arms", "scrap": 40, "out": "shock_blade"},
	{"id": "rec_drake_siege", "a": "back_rail", "b": "micro_missile", "scrap": 55, "out": "drake_siege"},
	{"id": "rec_dragon_booster", "a": "kite_booster", "b": "rook_booster", "scrap": 38, "out": "dragon_booster"},
	{"id": "rec_dragon_core", "a": "bulwark_core", "b": "sentry_head", "scrap": 48, "out": "dragon_core"},
	{"id": "rec_dragon_arms", "a": "rivet_arms", "b": "bulwark_arms", "scrap": 42, "out": "dragon_arms"},
	{"id": "rec_dragon_legs", "a": "kite_legs", "b": "rivet_legs", "scrap": 40, "out": "dragon_legs"},
	{"id": "rec_dragon_head", "a": "kite_head", "b": "sentry_head", "scrap": 38, "out": "dragon_head"},
	{"id": "rec_valkyrie_booster", "a": "dragon_booster", "b": "kite_booster", "scrap": 52, "out": "valkyrie_booster"},
	{"id": "rec_helios_core", "a": "dragon_core", "b": "aegis_pack", "scrap": 60, "out": "helios_core"},
	{"id": "rec_rail_repeater", "a": "dreadnought_arms", "b": "back_rail", "scrap": 65, "out": "rail_repeater"},
	{"id": "rec_orbital_funnel", "a": "seraph_wings", "b": "micro_missile", "scrap": 70, "out": "orbital_funnel"},
]

const ENEMY_DROP_WEIGHTS := {
	"stalker": [["stalker_legs", 42], ["blade", 30], ["rivet_arms", 18], ["scatter", 10]],
	"mortar": [["mortar_pod", 40], ["cannon", 28], ["bulwark_core", 20], ["flak_burst", 12]],
	"wasp": [["kite_booster", 35], ["kite_head", 25], ["micro_missile", 25], ["kite_legs", 15]],
	"aegis_guard": [["aegis_arms", 42], ["aegis_pack", 26], ["bulwark_legs", 18], ["back_rail", 14]],
	"valkyrie": [["valkyrie_booster", 42], ["plasma_lance", 25], ["micro_missile", 18], ["dragon_booster", 15]],
	"helios": [["helios_core", 36], ["cryo_lance", 36], ["aegis_arms", 16], ["mortar_pod", 12]],
	"dreadnought": [["dreadnought_arms", 48], ["rail_repeater", 36], ["back_rail", 16]],
	"seraph": [["seraph_wings", 48], ["orbital_funnel", 36], ["plasma_lance", 16]],
	"rivet": [
		["blade", 26], ["rivet_arms", 24], ["rivet_legs", 18], ["rivet_core", 14],
		["scatter", 12], ["rook_booster", 6], ["aegis_pack", 6],
	],
	"sentry": [
		["pulse", 22], ["sentry_head", 24], ["sentry_arms", 20], ["back_rail", 18],
		["micro_missile", 12], ["rook_head", 6],
	],
	"bulwark": [
		["cannon", 22], ["bulwark_core", 22], ["bulwark_arms", 18], ["bulwark_legs", 18],
		["flak_burst", 14], ["bulwark_head", 10], ["bulwark_booster", 8],
	],
	"kite": [
		["kite_booster", 26], ["kite_legs", 20], ["kite_head", 20], ["kite_core", 14],
		["micro_missile", 20], ["scatter", 8],
	],
	"warden": [
		["back_rail", 24], ["cannon", 20], ["bulwark_core", 20], ["dragon_head", 14],
		["micro_missile", 18], ["aegis_pack", 14],
	],
	"arch_warden": [
		["back_rail", 28], ["micro_missile", 26], ["dragon_head", 22],
		["bulwark_core", 14], ["cannon", 10],
	],
}

static func has_part(base_id: String) -> bool:
	return PARTS.has(base_id)

static func part_def(base_id: String) -> Dictionary:
	return PARTS.get(base_id, PARTS["pulse"])

static func slot_accepts(equip_slot: String, base_id: String) -> bool:
	if not PARTS.has(base_id):
		return false
	var st: String = PARTS[base_id]["slot_type"]
	if equip_slot in ["arms_l", "arms_r"]:
		return st == "arms"
	if equip_slot in ["main_1", "main_2"]:
		return st == "main"
	if equip_slot in ["dorsal_1", "dorsal_2"]:
		return st == "dorsal"
	return equip_slot == st

static func make_item(uid: String, base_id: String, tier := 1, affixes: Array = []) -> Dictionary:
	var clean_affixes: Array[String] = []
	for a in affixes:
		if a is String and AFFIXES.has(a):
			clean_affixes.append(a)
	return {
		"uid": uid,
		"base_id": base_id if PARTS.has(base_id) else "pulse",
		"tier": clampi(tier, 1, 3),
		"affixes": clean_affixes,
	}

static func tier_mult(tier: int) -> float:
	match clampi(tier, 1, 3):
		2: return 1.16
		3: return 1.34
		_: return 1.0

static func item_weight(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	if item.get("base_id", "") == "wreck_core":
		return 4.0
	var def := part_def(item.get("base_id", "pulse"))
	var w := float(def.get("weight", 6.0))
	var mult := 1.0
	for a in item.get("affixes", []):
		mult += float(AFFIXES.get(a, {}).get("weight_mult", 0.0))
	return maxf(1.0, snappedf(w * mult, 0.25 if def.get("slot_type") == "arms" else 0.5))

static func item_scrap_value(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	var def := part_def(item.get("base_id", "pulse"))
	var base := float(def.get("scrap", 20))
	var t := int(item.get("tier", 1))
	var factor := 1.0 if t <= 1 else (2.2 if t == 2 else 4.5)
	return maxi(8, roundi(base * factor * 0.55))

static func shop_price(base_id: String) -> int:
	var def := part_def(base_id)
	return maxi(25, roundi(float(def.get("scrap", 24)) * 1.45))

static func item_title(item: Dictionary, locale: String) -> String:
	if item.is_empty():
		return "—"
	if item.get("base_id", "") == "wreck_core":
		return "압축 잔해 코어" if locale != "en" else "Compressed Wreck Core"
	var def := part_def(item["base_id"])
	var label: String = def["en" if locale == "en" else "ko"]
	var tier := int(item.get("tier", 1))
	if tier == 2:
		label += " Mk.II"
	elif tier >= 3:
		label += " Mk.III"
	return label

static func part_stat_summary(item_or_base: Variant, locale: String) -> String:
	var base_id := ""
	var tier := 1
	if item_or_base is Dictionary:
		base_id = str(item_or_base.get("base_id", ""))
		tier = int(item_or_base.get("tier", 1))
	elif item_or_base is String:
		base_id = item_or_base
	if not has_part(base_id):
		return ""

	var def := part_def(base_id)
	var mult := tier_mult(tier)
	var ko := locale != "en"
	match def["slot_type"]:
		"head":
			var line := ("센서 %.0f°/%.0fpx · +%.0fEN" if ko else "AIM %.0f°/%.0fpx · +%.0fEN") % [
				def["sensor_angle"], float(def["sensor_range"]) * (1.0 + (mult - 1.0) * 0.5),
				roundf(float(def["energy"]) * mult),
			]
			var hp := float(def.get("health", 0.0)) * mult
			if hp > 0.0:
				line += " · +%dHP" % roundi(hp)
			return line
		"core":
			return ("HP %d · EN %d · 방어 %d%% · 가방 %d" if ko else "HP %d · EN %d · DEF %d%% · BAG %d") % [
				roundi(float(def["health"]) * mult), roundi(float(def["energy"]) * mult),
				roundi(clampf(float(def["armor"]) * mult, 0.0, 0.42) * 100.0),
				int(def["cargo_slots"]) + (1 if tier == 3 else 0),
			]
		"arms":
			var line := ("재장전 +%d%% · 근접 ×%.2f" if ko else "RLD +%d%% · MEL ×%.2f") % [
				roundi(float(def["reload"]) * mult * 100.0), float(def["melee_mult"]) * (1.0 + (mult - 1.0) * 0.4),
			]
			var parry := float(def["parry_bonus"])
			if parry > 0.0:
				line += (" · 패링 +%.2fs" if ko else " · PARRY +%.2fs") % parry
			return line
		"legs":
			return ("속도 %.0f · 점프 %.0f · 하중 %.0fkg" if ko else "SPD %.0f · JMP %.0f · LOAD %.0fkg") % [
				float(def["speed"]) * (1.0 + (mult - 1.0) * 0.28),
				float(def["jump_speed"]) * (1.0 + (mult - 1.0) * 0.16), float(def["weight_limit"]) * mult,
			]
		"booster":
			return ("대시 %.0f · 공중 %d회 · %.0fEN" if ko else "DASH %.0f · AIR %d · %.0fEN") % [
				float(def["dash_speed"]) * (1.0 + (mult - 1.0) * 0.25), def["air_dashes"], def["dash_cost"],
			]
		"main", "dorsal":
			var cooldown := ("쿨 %.1fs" if ko else "CD %.1fs") % def["reload_time"]
			if def["kind"] == "aegis":
				return ("EN +%.0f · 실드 %.1fs · " if ko else "EN +%.0f · SHD %.1fs · ") % [
					def["en_restore"], def["shield_time"],
				] + cooldown
			var damage := ("피해 %d" if ko else "DMG %d") % roundi(float(def["damage"]) * mult)
			var shots := int(def.get("pellets", def.get("salvo", 1)))
			if shots > 1:
				damage += "×%d" % shots
			var capacity := ("탄창 %d" if ko else "MAG %d") % def["ammo_max"] if def["slot_type"] == "main" else cooldown
			return damage + " · " + capacity
	return ""

static func affix_summary(item: Dictionary, locale: String) -> String:
	var list: Array = item.get("affixes", [])
	if list.is_empty():
		return ""
	var parts_txt: Array[String] = []
	for key in list:
		if AFFIXES.has(key):
			parts_txt.append(AFFIXES[key]["en" if locale == "en" else "ko"])
	return " · ".join(parts_txt)

static func base_title(base_id: String, locale: String) -> String:
	if base_id == "wreck_core":
		return "압축 잔해 코어" if locale != "en" else "Compressed Wreck Core"
	if not PARTS.has(base_id):
		return base_id
	var def: Dictionary = PARTS[base_id]
	return str(def["en" if locale == "en" else "ko"])

static func roll_affixes(rng: RandomNumberGenerator, count: int) -> Array[String]:
	var keys := AFFIXES.keys()
	var picked: Array[String] = []
	var tries := 0
	while picked.size() < count and tries < 32:
		tries += 1
		var candidate: String = keys[rng.randi_range(0, keys.size() - 1)]
		if not picked.has(candidate):
			picked.append(candidate)
	return picked

static func roll_enemy_drop(rng: RandomNumberGenerator, enemy_kind: String, depth := 1) -> Dictionary:
	var table: Array = ENEMY_DROP_WEIGHTS.get(enemy_kind, ENEMY_DROP_WEIGHTS["rivet"])
	var total := 0
	for pair in table:
		total += int(pair[1])
	var pick := rng.randi_range(1, maxi(1, total))
	var chosen := "pulse"
	for pair in table:
		pick -= int(pair[1])
		if pick <= 0:
			chosen = pair[0]
			break
	var tier := 1
	var bonus_affixes := 0
	if depth >= 2 and rng.randf() < minf(0.55, 0.18 * depth):
		tier = 2
		bonus_affixes = 1
	elif enemy_kind in ["warden", "arch_warden", "valkyrie", "helios", "dreadnought", "seraph"] and rng.randf() < 0.65:
		tier = 2
		bonus_affixes = 1
	return {
		"base_id": chosen,
		"tier": tier,
		"affixes": roll_affixes(rng, bonus_affixes),
	}

static func find_synthesis_match(item_a: Dictionary, item_b: Dictionary) -> Dictionary:
	if item_a.is_empty() or item_b.is_empty() or item_a.get("uid", "") == item_b.get("uid", ""):
		return {}
	var id_a: String = item_a.get("base_id", "")
	var id_b: String = item_b.get("base_id", "")
	var tier_a := int(item_a.get("tier", 1))
	var tier_b := int(item_b.get("tier", 1))
	if id_a == id_b and tier_a == tier_b and tier_a < 3:
		var next_tier := tier_a + 1
		var base_cost := int(part_def(id_a).get("scrap", 24))
		return {
			"kind": "tier",
			"recipe_id": "tier_%s_%d" % [id_a, next_tier],
			"out_base": id_a,
			"out_tier": next_tier,
			"affix_count": 1 if next_tier == 2 else 2,
			"scrap_cost": roundi(base_cost * (0.9 if next_tier == 2 else 1.7)),
		}
	for rec in HYBRID_RECIPES:
		if (id_a == rec["a"] and id_b == rec["b"]) or (id_a == rec["b"] and id_b == rec["a"]):
			var out_tier := clampi(mini(tier_a, tier_b), 1, 3)
			return {
				"kind": "hybrid",
				"recipe_id": rec["id"],
				"out_base": rec["out"],
				"out_tier": out_tier,
				"affix_count": maxi(1, out_tier),
				"scrap_cost": int(rec["scrap"]),
			}
	return {}

static func compute_assembly(resolved_slots: Dictionary, rook_upgrade_lv: int = 0, starter_weapon: String = "pulse") -> Dictionary:
	var rook_bonus := 1.0 + 0.08 * float(rook_upgrade_lv)
	var stats := {
		"max_hp": 0.0,
		"max_energy": 0.0,
		"armor": 0.0,
		"en_regen": 34.0,
		"cargo_slots": 5,
		"sensor_range": 280.0,
		"sensor_angle": 28.0,
		"reload_mult": 1.0,
		"melee_mult": 1.0,
		"parry_window": 0.16,
		"guard_cost_mult": 0.0,
		"parry_dorsal_cd": 1.0,
		"damage_mult": 1.0,
		"speed": 189.0,
		"jump_speed": 341.0,
		"weight_limit": 72.0,
		"dash_speed": 504.0,
		"air_dashes": 1,
		"dash_cost": 25.0,
		"equipped_weight": 0.0,
	}

	var all_affixes: Array[String] = []
	for slot in EQUIP_SLOTS:
		var item: Dictionary = resolved_slots.get(slot, {})
		if not item.is_empty():
			stats["equipped_weight"] += item_weight(item)
			for a in item.get("affixes", []):
				all_affixes.append(a)
		elif slot in FRAME_SLOTS:
			stats["equipped_weight"] += float(part_def(DEFAULT_FRAME[slot]).get("weight", 10.0))
		elif slot == "main_1" and resolved_slots.get("main_2", {}).is_empty():
			stats["equipped_weight"] += float(part_def(starter_weapon).get("weight", 6.0))

	# Frame slots
	for f_slot in FRAME_SLOTS:
		var item: Dictionary = resolved_slots.get(f_slot, {})
		var is_default := item.is_empty()
		var base_id: String = DEFAULT_FRAME[f_slot] if is_default else item["base_id"]
		var def := part_def(base_id)
		var mult := rook_bonus if is_default else tier_mult(int(item.get("tier", 1)))
		match f_slot:
			"head":
				stats["max_energy"] += float(def.get("energy", 10.0)) * mult
				stats["max_hp"] += float(def.get("health", 0.0)) * mult
				stats["sensor_range"] = float(def.get("sensor_range", 280.0)) * (1.0 + (mult - 1.0) * 0.5)
				stats["sensor_angle"] = float(def.get("sensor_angle", 28.0))
			"core":
				stats["max_hp"] += float(def.get("health", 120.0)) * mult
				stats["max_energy"] += float(def.get("energy", 90.0)) * mult
				stats["armor"] = clampf(float(def.get("armor", 0.06)) * mult, 0.0, 0.42)
				stats["en_regen"] = float(def.get("en_regen", 34.0)) * (1.0 + (mult - 1.0) * 0.5)
				stats["cargo_slots"] = int(def.get("cargo_slots", 5)) + (1 if not is_default and int(item.get("tier", 1)) == 3 else 0)
			"arms_l", "arms_r":
				var side: String = "l" if f_slot == "arms_l" else "r"
				stats["reload_mult_" + side] = 1.0 + float(def["reload"]) * mult
				stats["melee_mult_" + side] = float(def["melee_mult"]) * (1.0 + (mult - 1.0) * 0.4)
				stats["parry_window"] += 0.5 * float(def["parry_bonus"])
				stats["guard_cost_mult"] += 0.5 * float(def["guard_mult"])
			"legs":
				stats["speed"] = float(def.get("speed", 189.0)) * (1.0 + (mult - 1.0) * 0.28)
				stats["jump_speed"] = float(def.get("jump_speed", 341.0)) * (1.0 + (mult - 1.0) * 0.16)
				stats["weight_limit"] = float(def.get("weight_limit", 72.0)) * mult
			"booster":
				stats["dash_speed"] = float(def.get("dash_speed", 504.0)) * (1.0 + (mult - 1.0) * 0.25)
				stats["air_dashes"] = int(def.get("air_dashes", 1))
				stats["dash_cost"] = float(def.get("dash_cost", 25.0))

	for aff in all_affixes:
		var ad: Dictionary = AFFIXES.get(aff, {})
		stats["reload_mult_l"] += float(ad.get("reload", 0.0))
		stats["reload_mult_r"] += float(ad.get("reload", 0.0))
		stats["max_energy"] += float(ad.get("energy", 0.0))
		stats["max_hp"] += float(ad.get("health", 0.0))
		stats["parry_dorsal_cd"] += float(ad.get("parry_dorsal_cd", 0.0))
		stats["damage_mult"] += float(ad.get("damage_mult", 0.0))
		stats["dash_cost"] *= (1.0 - float(ad.get("dash_save", 0.0)))
		stats["sensor_angle"] += float(ad.get("sensor_angle", 0.0))
		stats["cargo_slots"] += int(ad.get("cargo_slots", 0))
		stats["weight_limit"] += float(ad.get("weight_limit", 0.0))

	stats["reload_mult"] = 0.5 * (stats["reload_mult_l"] + stats["reload_mult_r"])
	stats["melee_mult"] = 0.5 * (stats["melee_mult_l"] + stats["melee_mult_r"])
	stats["max_hp"] = roundf(stats["max_hp"])
	stats["max_energy"] = roundf(stats["max_energy"])
	stats["cargo_slots"] = clampi(int(stats["cargo_slots"]), 4, 10)
	return stats

static func build_visual_chassis(resolved_slots: Dictionary, starter_weapon: String = "pulse") -> ScrapChassis:
	var chassis := ScrapChassis.new()
	var head_def := part_def(resolved_slots.get("head", {}).get("base_id", DEFAULT_FRAME["head"]))
	var core_def := part_def(resolved_slots.get("core", {}).get("base_id", DEFAULT_FRAME["core"]))
	var arms_l: Dictionary = part_def(resolved_slots.get("arms_l", {}).get("base_id", DEFAULT_FRAME["arms_l"]))
	var arms_r: Dictionary = part_def(resolved_slots.get("arms_r", {}).get("base_id", DEFAULT_FRAME["arms_r"]))
	var legs_def := part_def(resolved_slots.get("legs", {}).get("base_id", DEFAULT_FRAME["legs"]))
	var boost_def := part_def(resolved_slots.get("booster", {}).get("base_id", DEFAULT_FRAME["booster"]))

	chassis.head = _make_part(&"head", head_def["tex"], head_def.get("pivot", Vector2(-1, -1)))
	chassis.core = _make_part(&"core", core_def["tex"], core_def.get("pivot", Vector2(-1, -1)))
	chassis.dual_rig = true
	chassis.arm_l = _make_part(&"arm", arms_l["tex"], arms_l.get("pivot", Vector2(-1, -1)))
	chassis.arm_r = _make_part(&"arm", arms_r["tex"], arms_r.get("pivot", Vector2(-1, -1)))
	chassis.shoulder_l = _make_part(&"shoulder", arms_l["shoulder_tex"], arms_l.get("shoulder_pivot", Vector2(-1, -1)))
	chassis.shoulder_r = _make_part(&"shoulder", arms_r["shoulder_tex"], arms_r.get("shoulder_pivot", Vector2(-1, -1)))
	chassis.arm = chassis.arm_l
	chassis.shoulder = chassis.shoulder_l
	chassis.leg = _make_part(&"leg", legs_def["tex"], legs_def.get("pivot", Vector2(-1, -1)))
	chassis.booster = _make_part(&"booster", boost_def["tex"], boost_def.get("pivot", Vector2(-1, -1)))
	var shin_path: String = legs_def.get("shin_tex", NATIVE_ART.ROOK + "shin.png")
	var pelvis_path: String = core_def.get("pelvis_tex", NATIVE_ART.ROOK + "pelvis.png")
	chassis.shin = load(shin_path) as Texture2D
	chassis.pelvis = load(pelvis_path) as Texture2D
	chassis.shin_pivot = _mount_pivot(shin_path, &"shin", legs_def.get("shin_pivot", chassis.shin_pivot))
	chassis.pelvis_pivot = _mount_pivot(pelvis_path, &"pelvis", chassis.pelvis_pivot)
	var main_l: Dictionary = resolved_slots.get("main_1", {})
	var main_r: Dictionary = resolved_slots.get("main_2", {})
	if not main_l.is_empty() or main_r.is_empty():
		chassis.weapon_l = build_scrap_weapon(main_l, starter_weapon)
	if not main_r.is_empty():
		chassis.weapon_r = build_scrap_weapon(main_r)
	chassis.dorsal_l = _dorsal_part(resolved_slots.get("dorsal_1", {}))
	chassis.dorsal_r = _dorsal_part(resolved_slots.get("dorsal_2", {}))
	chassis.dorsal = chassis.dorsal_l if chassis.dorsal_l != null else chassis.dorsal_r
	return chassis

static func _dorsal_part(item: Dictionary) -> ScrapPart:
	if item.is_empty():
		return null
	var def: Dictionary = part_def(item["base_id"])
	return _make_part(&"dorsal", def["tex"], def.get("pivot", Vector2(9, 21)))

static func _make_part(slot: StringName, tex_path: String, pivot: Vector2) -> ScrapPart:
	var p := ScrapPart.new()
	p.slot = slot
	p.texture = load(tex_path) as Texture2D
	p.pivot = _mount_pivot(tex_path, slot, pivot)
	return p

static func _mount_pivot(tex_path: String, slot: StringName, fallback: Vector2) -> Vector2:
	if tex_path.begins_with(NATIVE_ART.ROOK):
		return NATIVE_ART.pivot("rook_hd", slot)
	return fallback

static func build_scrap_weapon(item: Dictionary, fallback_id := "pulse") -> ScrapWeapon:
	var base_id: String = fallback_id if item.is_empty() else item.get("base_id", fallback_id)
	if ScrapCatalog.WEAPONS.has(base_id) and item.get("tier", 1) == 1 and item.get("affixes", []).is_empty():
		return ScrapCatalog.weapon(base_id)
	var def := part_def(base_id)
	var w := ScrapWeapon.new()
	w.id = base_id
	var kind: String = def.get("kind", "pulse")
	if kind in ["blade", "shock_blade"]:
		w.mode = ScrapWeapon.Mode.BLADE
	elif kind in ["cannon", "plasma_lance", "rail", "drake_siege"]:
		w.mode = ScrapWeapon.Mode.CANNON
	else:
		w.mode = ScrapWeapon.Mode.PULSE
	w.sprite = load(def["tex"]) as Texture2D
	w.icon = load(def["icon"]) as Texture2D
	w.grip = def.get("grip", w.grip)
	w.muzzle = def.get("muzzle", w.muzzle)
	var mult := tier_mult(int(item.get("tier", 1)))
	w.damage = roundi(float(def.get("damage", 13)) * mult)
	w.recovery = float(def.get("interval", 0.25))
	w.windup = 0.08 if w.mode == ScrapWeapon.Mode.BLADE else (0.12 if w.mode == ScrapWeapon.Mode.CANNON else 0.025)
	w.energy = float(def.get("en_cost", 0.0))
	w.reach = float(def.get("reach", 520.0))
	w.projectile_speed = float(def.get("speed", 600.0))
	w.stagger = float(def.get("stagger", 0.08))
	return w
