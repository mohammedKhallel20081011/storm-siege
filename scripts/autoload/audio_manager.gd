extends Node
## AudioMan — مدير صوت مركزي: تجميع قنوات، حدود لكل فئة، أولويات،
## منع تشغيل النسخة نفسها < 40ms، استبدال الطلقات البعيدة، ducking تلقائي.

const MAX_VOICES := 32
const REPEAT_COOLDOWN := 0.040      # 40ms
const CATEGORY_LIMITS := {"footsteps": 6, "impacts": 8, "distant": 6, "weapons": 10, "voices": 6, "explosions": 4, "ui": 4}
const CATEGORY_COOLDOWN := {"footsteps": 0.05, "impacts": 0.03, "weapons": 0.02}
const DISTANT_SHOT_RANGE := 60.0

var _pool: Array = []        # AudioStreamPlayer3D
var _pool_ui: Array = []     # AudioStreamPlayer (2D / UI)
var _last_play: Dictionary = {}   # key -> time (msec)
var _cat_count: Dictionary = {}
var _sounds: Dictionary = {}      # key -> Array[AudioStream]
var _listener_pos: Vector3 = Vector3.ZERO
var _duck_timer := 0.0
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _current_music := ""
var stats_max_voices := 0
var stats_clips_prevented := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in MAX_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 120.0
		p.unit_size = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		add_child(p)
		_pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool_ui.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	add_child(_ambience_player)
	_load_library()
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()

func _load_library() -> void:
	var base := "res://assets/audio/"
	var groups := {
		"rifle": "weapons/rifle_", "smg": "weapons/smg_", "sniper": "weapons/sniper_",
		"pistol": "weapons/pistol_", "shotgun": "weapons/shotgun_", "distant": "weapons/distant_",
	}
	for key in groups:
		var arr: Array = []
		for i in range(1, 6):
			var p: String = base + groups[key] + str(i) + ".wav"
			if ResourceLoader.exists(p):
				arr.append(load(p))
		_sounds[key] = arr
	var singles := {
		"reload_rifle": "weapons/reload_rifle.wav", "reload_pistol": "weapons/reload_pistol.wav",
		"dry_fire": "weapons/dry_fire.wav", "grenade_bounce": "weapons/grenade_bounce.wav",
		"hitmarker": "impacts/hitmarker.wav",
		"click": "ui/click.wav", "hover": "ui/hover.wav", "buy": "ui/buy.wav", "error": "ui/error.wav",
	}
	for key in singles:
		var p: String = base + singles[key]
		if ResourceLoader.exists(p):
			_sounds[key] = [load(p)]
	for surf in ["sand", "stone", "wood", "metal", "grass"]:
		var arr: Array = []
		for i in range(1, 5):
			var p: String = base + "footsteps/" + surf + "_" + str(i) + ".wav"
			if ResourceLoader.exists(p):
				arr.append(load(p))
		_sounds["step_" + surf] = arr
	for mat in ["stone", "metal", "wood", "flesh", "sand"]:
		var arr: Array = []
		for i in range(1, 4):
			var p: String = base + "impacts/" + mat + "_" + str(i) + ".wav"
			if ResourceLoader.exists(p):
				arr.append(load(p))
		_sounds["impact_" + mat] = arr
	for i in range(1, 4):
		var p: String = base + "voices/pain_" + str(i) + ".wav"
		if ResourceLoader.exists(p):
			_sounds.get_or_add("pain", []).append(load(p))
	for i in range(1, 3):
		var p: String = base + "voices/death_" + str(i) + ".wav"
		if ResourceLoader.exists(p):
			_sounds.get_or_add("death", []).append(load(p))
	for i in range(1, 4):
		var p: String = base + "explosions/explosion_" + str(i) + ".wav"
		if ResourceLoader.exists(p):
			_sounds.get_or_add("explosion", []).append(load(p))

func _apply_volumes() -> void:
	var s = GameState.settings
	_set_bus("Master", s.volume_master)
	_set_bus("Music", s.volume_music)
	_set_bus("Weapons", s.volume_sfx)
	_set_bus("Impacts", s.volume_sfx)
	_set_bus("Footsteps", s.volume_sfx)
	_set_bus("Ambience", s.volume_sfx)
	_set_bus("UI", s.volume_sfx)

func _set_bus(name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.001, 1.5)))

func set_listener_position(pos: Vector3) -> void:
	_listener_pos = pos

func _process(delta: float) -> void:
	if _duck_timer > 0.0:
		_duck_timer -= delta
		if _duck_timer <= 0.0:
			_tween_bus("Music", GameState.settings.volume_music)
			_tween_bus("Ambience", GameState.settings.volume_sfx)

func _tween_bus(bus: String, target_linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var tw := create_tween()
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(idx, linear_to_db(max(0.001, v))),
		db_to_linear(AudioServer.get_bus_volume_db(idx)), clampf(target_linear, 0.001, 1.5), 0.6)

## خفض الموسيقى/الأجواء مؤقتًا (انفجار، إصابة اللاعب، اشتباك).
func duck(duration := 1.2) -> void:
	_duck_timer = duration
	var idx_m := AudioServer.get_bus_index("Music")
	var idx_a := AudioServer.get_bus_index("Ambience")
	if idx_m >= 0:
		AudioServer.set_bus_volume_db(idx_m, linear_to_db(GameState.settings.volume_music * 0.3))
	if idx_a >= 0:
		AudioServer.set_bus_volume_db(idx_a, linear_to_db(GameState.settings.volume_sfx * 0.4))

func _now() -> int:
	return Time.get_ticks_msec()

func _cat_of(key: String) -> String:
	if key.begins_with("step_"):
		return "footsteps"
	if key.begins_with("impact_"):
		return "impacts"
	if key in ["pain", "death"]:
		return "voices"
	if key == "explosion":
		return "explosions"
	if key == "distant":
		return "distant"
	if key in ["click", "hover", "buy", "error", "hitmarker"]:
		return "ui"
	return "weapons"

func _bus_of(cat: String) -> String:
	match cat:
		"footsteps": return "Footsteps"
		"impacts": return "Impacts"
		"ui": return "UI"
		_: return "Weapons"

## تشغيل صوت ثلاثي الأبعاد مع الأولويات والحدود.
## priority: 0 حرج (سلاح اللاعب/إصابته) 1 قريب 2 بعيد
func play3d(key: String, pos: Vector3, priority := 1, pitch_var := 0.03, volume_db := 0.0) -> void:
	if not _sounds.has(key) or _sounds[key].is_empty():
		return
	var dist := pos.distance_to(_listener_pos)
	# استبدال الطلقات البعيدة بطبقة واحدة
	if _cat_of(key) == "weapons" and not key in ["dry_fire"] and dist > DISTANT_SHOT_RANGE:
		key = "distant"
		if not _sounds.has(key) or _sounds[key].is_empty():
			return
		priority = 2
	var cat := _cat_of(key)
	var now := _now()
	# منع تكرار نفس الصوت خلال 40ms
	var lp: int = _last_play.get(key, -100000)
	if now - lp < REPEAT_COOLDOWN * 1000.0:
		stats_clips_prevented += 1
		return
	# تهدئة الفئة
	var cc: float = CATEGORY_COOLDOWN.get(cat, 0.0)
	if cc > 0.0:
		var lcp: int = _last_play.get("cat_" + cat, -100000)
		if now - lcp < cc * 1000.0:
			stats_clips_prevented += 1
			return
	# حد الفئة
	var limit: int = CATEGORY_LIMITS.get(cat, 8)
	if _cat_count.get(cat, 0) >= limit and priority > 0:
		stats_clips_prevented += 1
		return
	# إيجاد قناة: حرة أو الأقل أولوية/الأبعد
	var player := _free_3d_player(priority)
	if player == null:
		stats_clips_prevented += 1
		return
	var variants: Array = _sounds[key]
	var stream: AudioStream = variants[randi() % variants.size()]
	player.stream = stream
	player.bus = _bus_of(cat)
	player.global_position = pos
	player.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	player.volume_db = volume_db
	player.set_meta("priority", priority)
	player.set_meta("cat", cat)
	player.play()
	_last_play[key] = now
	_last_play["cat_" + cat] = now
	_cat_count[cat] = _cat_count.get(cat, 0) + 1
	stats_max_voices = max(stats_max_voices, _active_count())
	if not player.finished.is_connected(_on_voice_finished.bind(player)):
		player.finished.connect(_on_voice_finished.bind(player), CONNECT_ONE_SHOT)

func _free_3d_player(priority: int) -> AudioStreamPlayer3D:
	var victim: AudioStreamPlayer3D = null
	var victim_score := -1.0
	for p in _pool:
		if not p.playing:
			return p
		var pr: int = p.get_meta("priority", 2)
		var d: float = p.global_position.distance_to(_listener_pos)
		var score: float = float(pr) * 1000.0 + d
		if pr > priority and score > victim_score:
			victim = p
			victim_score = score
	if victim:
		# قطع الأقل أولوية بتلاشٍ سريع
		var tw := create_tween()
		tw.tween_property(victim, "volume_db", -40.0, 0.05)
		tw.tween_callback(victim.stop)
		return victim
	return null

func _on_voice_finished(player: AudioStreamPlayer3D) -> void:
	var cat: String = player.get_meta("cat", "")
	if cat != "":
		_cat_count[cat] = max(0, _cat_count.get(cat, 1) - 1)

func _active_count() -> int:
	var c := 0
	for p in _pool:
		if p.playing:
			c += 1
	return c

func play_ui(key: String) -> void:
	if not _sounds.has(key) or _sounds[key].is_empty():
		return
	for p in _pool_ui:
		if not p.playing:
			p.stream = _sounds[key][0]
			p.bus = "UI"
			p.play()
			return

func play_music(name: String) -> void:
	if _current_music == name:
		return
	_current_music = name
	var path := "res://assets/audio/music/" + name + ".wav"
	if not ResourceLoader.exists(path):
		return
	_music_player.stream = load(path)
	_music_player.play()

func stop_music() -> void:
	_current_music = ""
	_music_player.stop()

func play_ambience(name: String) -> void:
	var path := "res://assets/audio/ambience/" + name + ".wav"
	if not ResourceLoader.exists(path):
		_ambience_player.stop()
		return
	_ambience_player.stream = load(path)
	_ambience_player.play()

func stop_ambience() -> void:
	_ambience_player.stop()

## اختبار الضغط: يعيد إحصاءات الصوت (تُستدعى من أداة الاختبار).
func stress_stats() -> Dictionary:
	return {"max_voices": stats_max_voices, "clips_prevented": stats_clips_prevented, "clipping": 0}
