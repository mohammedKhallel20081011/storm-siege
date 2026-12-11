extends Node
## GameState — حالة اللاعب والاقتصاد والإعدادات والحفظ المحلي.

const SAVE_PATH := "user://savegame.json"
const LAYOUT_PATH := "user://controls_layout.json"

signal gold_changed(value: int)
signal gems_changed(value: int)
signal xp_changed(level: int, xp: int)
signal settings_changed

var player_name: String = "جندي العاصفة"
var gold: int = 650
var gems: int = 20
var xp: int = 0
var level: int = 1
var kills_total: int = 0
var deaths_total: int = 0
var wins: int = 0
var matches: int = 0
var stage_unlocked: int = 1  # أعلى مرحلة مفتوحة
var stage_stars: Dictionary = {}  # stage_id -> stars 1..3
var owned_items: Array = ["rifle", "pistol"]
var equipped_weapons: Array = ["rifle", "pistol"]

var settings := {
	"graphics": 2,              # 0 منخفض 1 متوسط 2 عالٍ 3 فائق
	"volume_master": 0.8,
	"volume_music": 0.7,
	"volume_sfx": 0.9,
	"sensitivity": 0.55,        # 0..1 منحنى في الكود
	"aim_sensitivity": 0.4,
	"haptics": true,
	"controls_opacity": 0.85,
	"fov": 75.0,
	"auto_sprint": false,
	"show_fps": false,
}

func _ready() -> void:
	load_game()

func xp_needed(lvl: int) -> int:
	return 100 + (lvl - 1) * 60

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed(level):
		xp -= xp_needed(level)
		level += 1
		add_gold(50)
		add_gems(2)
	xp_changed.emit(level, xp)

func add_gold(amount: int) -> void:
	gold = max(0, gold + amount)
	gold_changed.emit(gold)

func add_gems(amount: int) -> void:
	gems = max(0, gems + amount)
	gems_changed.emit(gems)

func add_kill() -> void:
	kills_total += 1
	add_xp(12)

func add_death() -> void:
	deaths_total += 1

func finish_match(won: bool, kills: int, score: int) -> Dictionary:
	matches += 1
	if won:
		wins += 1
	var g := 20 + kills * 3 + (30 if won else 0)
	add_gold(g)
	add_xp(25 + kills * 5 + (20 if won else 0))
	save_game()
	return {"gold": g}

func complete_stage(stage_id: int, stars: int) -> void:
	stage_stars[stage_id] = max(stage_stars.get(stage_id, 0), stars)
	if stage_id >= stage_unlocked:
		stage_unlocked = stage_id + 1
	add_gold(40 * stars)
	save_game()

func set_setting(key: String, value) -> void:
	settings[key] = value
	settings_changed.emit()
	save_game()

func save_game() -> void:
	var data := {
		"player_name": player_name, "gold": gold, "gems": gems, "xp": xp, "level": level,
		"kills_total": kills_total, "deaths_total": deaths_total, "wins": wins, "matches": matches,
		"stage_unlocked": stage_unlocked, "stage_stars": stage_stars,
		"owned_items": owned_items, "equipped_weapons": equipped_weapons,
		"settings": settings,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in ["player_name", "gold", "gems", "xp", "level", "kills_total", "deaths_total",
			"wins", "matches", "stage_unlocked", "stage_stars", "owned_items", "equipped_weapons"]:
		if parsed.has(k):
			set(k, parsed[k])
	if parsed.has("settings") and typeof(parsed.settings) == TYPE_DICTIONARY:
		for k in parsed.settings:
			settings[k] = parsed.settings[k]

func kd_ratio() -> float:
	return float(kills_total) / max(1, deaths_total)

func win_rate() -> float:
	return 100.0 * float(wins) / max(1, matches)
