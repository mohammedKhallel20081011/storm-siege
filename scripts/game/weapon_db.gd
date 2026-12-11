class_name WeaponDB
extends RefCounted
## قاعدة بيانات الأسلحة — كل سلاح بصوت وسلوك مختلف.

const WEAPONS := {
	"rifle": {
		"name": "بندقية هجومية", "damage": 26, "rpm": 640, "mag": 30, "reserve": 120,
		"spread": 0.018, "aim_spread": 0.006, "recoil": 0.9, "range": 90.0,
		"reload_time": 2.1, "auto": true, "sound": "rifle", "reload_sound": "reload_rifle",
		"price_gold": 0, "ads_zoom": 1.25, "pellets": 1, "bullet_speed": 0.0,
	},
	"smg": {
		"name": "رشاش قصير", "damage": 18, "rpm": 850, "mag": 34, "reserve": 136,
		"spread": 0.03, "aim_spread": 0.012, "recoil": 0.6, "range": 45.0,
		"reload_time": 1.8, "auto": true, "sound": "smg", "reload_sound": "reload_rifle",
		"price_gold": 900, "ads_zoom": 1.2, "pellets": 1, "bullet_speed": 0.0,
	},
	"sniper": {
		"name": "قناصة", "damage": 95, "rpm": 45, "mag": 5, "reserve": 25,
		"spread": 0.03, "aim_spread": 0.0004, "recoil": 2.6, "range": 300.0,
		"reload_time": 3.2, "auto": false, "sound": "sniper", "reload_sound": "reload_rifle",
		"price_gold": 1400, "ads_zoom": 3.5, "pellets": 1, "bullet_speed": 0.0,
	},
	"pistol": {
		"name": "مسدس", "damage": 22, "rpm": 360, "mag": 12, "reserve": 60,
		"spread": 0.02, "aim_spread": 0.009, "recoil": 0.7, "range": 40.0,
		"reload_time": 1.5, "auto": false, "sound": "pistol", "reload_sound": "reload_pistol",
		"price_gold": 0, "ads_zoom": 1.15, "pellets": 1, "bullet_speed": 0.0,
	},
	"shotgun": {
		"name": "شوزن", "damage": 11, "rpm": 70, "mag": 6, "reserve": 30,
		"spread": 0.07, "aim_spread": 0.05, "recoil": 2.2, "range": 18.0,
		"reload_time": 2.8, "auto": false, "sound": "shotgun", "reload_sound": "reload_rifle",
		"price_gold": 1100, "ads_zoom": 1.1, "pellets": 8, "bullet_speed": 0.0,
	},
}

static func get_weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["rifle"])

static func all_ids() -> Array:
	return WEAPONS.keys()
