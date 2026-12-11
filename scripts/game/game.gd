class_name Game
extends Node3D
## مدير المباراة — 3 أنماط، 3 خرائط، نتائج، ظهور آمن، مزامنة شبكة.

signal score_changed(alpha: int, bravo: int)
signal time_changed(seconds_left: int)
signal kill_feed(text: String)
signal match_ended(won: bool, stats: Dictionary)
signal zone_changed(radius: float)
signal capture_changed(points: Dictionary)

const STAGES := [
	{"id": 1, "name": "التأهيل", "map": "city", "mode": "tdm", "bots": 3, "diff": "soldier", "target": 5},
	{"id": 2, "name": "شوارع الرمال", "map": "city", "mode": "tdm", "bots": 4, "diff": "soldier", "target": 8},
	{"id": 3, "name": "اقتحام البوابة", "map": "castle", "mode": "tdm", "bots": 5, "diff": "soldier", "target": 10},
	{"id": 4, "name": "النقاط الثلاث", "map": "city", "mode": "domination", "bots": 6, "diff": "pro", "target": 150},
	{"id": 5, "name": "حامية القلعة", "map": "castle", "mode": "domination", "bots": 7, "diff": "pro", "target": 200},
	{"id": 6, "name": "الجزيرة الهادئة", "map": "island", "mode": "tdm", "bots": 6, "diff": "pro", "target": 12},
	{"id": 7, "name": "المنطقة تتقلص", "map": "island", "mode": "br", "bots": 7, "diff": "pro", "target": 1},
	{"id": 8, "name": "عاصفة النخبة", "map": "city", "mode": "tdm", "bots": 8, "diff": "elite", "target": 15},
	{"id": 9, "name": "الحصار الأخير", "map": "castle", "mode": "domination", "bots": 9, "diff": "elite", "target": 250},
	{"id": 10, "name": "كسر الحصار", "map": "island", "mode": "br", "bots": 10, "diff": "elite", "target": 1},
]

var config := {"map": "city", "mode": "tdm", "bots": 6, "diff": "pro", "target": 20, "stage_id": 0, "net": false}
var player: Player
var bots: Array = []
var map: MapBuilder
var hud: CanvasLayer
var score := {"alpha": 0, "bravo": 0}
var match_time := 420.0
var running := false
var player_kills := 0
var player_deaths := 0
var spawns := {"alpha": [], "bravo": []}
var cap_points := {}
var cap_progress := {"A": 0.0, "B": 0.0, "C": 0.0}
var cap_owner := {"A": "", "B": "", "C": ""}
var br_zone_radius := 100.0
var br_zone_timer := 0.0
var _remote_players := {}
var _sync_t := 0.0
var _respawn_t := 0.0
var _over := false

func setup(cfg: Dictionary, hud_node: CanvasLayer) -> void:
	config.merge(cfg, true)
	hud = hud_node

func _ready() -> void:
	call_deferred("_start")

func _start() -> void:
	map = MapBuilder.new()
	add_child(map)
	map.build_finished.connect(_on_map_built)
	map.build(config.map)
	AudioMan.set_listener_position(Vector3.ZERO)
	match config.map:
		"city": AudioMan.play_ambience("desert_wind")
		"castle": AudioMan.play_ambience("castle_wind")
		"island": AudioMan.play_ambience("island_waves")
	AudioMan.play_music("combat_theme")

func _on_map_built(sa: Array, sb: Array, points: Dictionary) -> void:
	spawns.alpha = sa
	spawns.bravo = sb
	cap_points = points
	_spawn_player()
	_spawn_bots()
	running = true
	if hud:
		hud.call("bind_player", player)
	score_changed.emit(0, 0)

func _spawn_player() -> void:
	player = Player.new()
	player.team = "alpha"
	player.display_name = GameState.player_name
	player.game = self
	add_child(player)
	player.global_position = _safe_spawn("alpha")
	player.died.connect(_on_player_died)
	player.hit_confirmed.connect(_on_player_hit_confirmed)
	# مجسم منظور ثالث
	var sm := Fx.build_soldier_mesh("alpha")
	sm.visible = false
	player.mesh_root.add_child(sm)

func _spawn_bots() -> void:
	var total: int = clampi(config.bots, 1, 12)
	var n_bravo := ceili(total / 2.0)
	var n_alpha := total - n_bravo
	for i in n_bravo:
		_add_bot("bravo", i)
	for i in n_alpha:
		_add_bot("alpha", i + 100)

func _add_bot(team: String, idx: int) -> void:
	var b := Bot.new()
	b.team = team
	b.difficulty = config.diff
	b.display_name = ("ألفا-" if team == "alpha" else "برافو-") + str(idx % 100 + 1)
	b.game = self
	b.capture_targets = cap_points.values()
	add_child(b)
	b.global_position = _safe_spawn(team)
	b.died.connect(_on_bot_died)
	bots.append(b)

func _safe_spawn(team: String) -> Vector3:
	# أبعد نقطة عن الأعداء وغير مشغولة بزميل حي (لا تراكب أبدًا)
	var best: Vector3 = spawns[team][0]
	var best_score := -1.0
	for p in spawns[team]:
		var min_enemy := 999.0
		var min_ally := 999.0
		for e in _all_combatants():
			if not e.alive:
				continue
			var d: float = p.distance_to(e.global_position)
			if e.team == team:
				min_ally = minf(min_ally, d)
			else:
				min_enemy = minf(min_enemy, d)
		# عقوبة شديدة إن كانت النقطة مشغولة
		var score := min_enemy
		if min_ally < 1.6:
			score -= 10000.0
		if score > best_score:
			best_score = score
			best = p
	# إزاحة عشوائية صغيرة لكسر التطابق التام
	return best + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))

func _all_combatants() -> Array:
	var arr: Array = []
	if player:
		arr.append(player)
	arr.append_array(bots)
	return arr

func _process(delta: float) -> void:
	if not running or _over:
		return
	match_time -= delta
	time_changed.emit(int(max(0.0, match_time)))
	if match_time <= 0.0:
		_end_by_time()
	if config.mode == "domination":
		_tick_domination(delta)
	elif config.mode == "br":
		_tick_battle_royale(delta)
	# إعادة ظهور اللاعب
	if not player.alive and config.mode != "br":
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			player.respawn(_safe_spawn("alpha"))
	# مزامنة الشبكة
	if NetMan.in_lobby:
		_sync_t -= delta
		if _sync_t <= 0.0:
			_sync_t = 0.05
			_rpc_sync.rpc(multiplayer.get_unique_id(), player.global_position, player.rotation.y, player.head.rotation.x, hp_of(player))

@rpc("any_peer", "unreliable")
func _rpc_sync(id: int, pos: Vector3, ry: float, pitch: float, hp_val: int) -> void:
	if id == multiplayer.get_unique_id():
		return
	if not _remote_players.has(id):
		var rp := RemotePlayer.new()
		rp.team = "bravo"
		add_child(rp)
		_remote_players[id] = rp
	var rp: RemotePlayer = _remote_players[id]
	rp.net_update(pos, ry, pitch, hp_val)

func net_sync_player(_p: Player) -> void:
	pass  # المزامنة الدورية في _process

func hp_of(n) -> int:
	return n.hp

func _tick_domination(delta: float) -> void:
	var changed := false
	for key in cap_points:
		var pos: Vector3 = cap_points[key]
		var a := 0
		var b := 0
		for e in _all_combatants():
			if e.alive and e.global_position.distance_to(pos) < 8.0:
				if e.team == "alpha":
					a += 1
				else:
					b += 1
		if a > 0 and b == 0:
			cap_progress[key] = clampf(cap_progress[key] + delta * 0.25, -1.0, 1.0)
			changed = true
		elif b > 0 and a == 0:
			cap_progress[key] = clampf(cap_progress[key] - delta * 0.25, -1.0, 1.0)
			changed = true
		var prev: String = cap_owner[key]
		if cap_progress[key] >= 1.0:
			cap_owner[key] = "alpha"
		elif cap_progress[key] <= -1.0:
			cap_owner[key] = "bravo"
		if cap_owner[key] != prev:
			kill_feed.emit(("ألفا سيطرت على " if cap_owner[key] == "alpha" else "برافو سيطرت على ") + key)
			changed = true
	# نقاط لكل ثانية
	for key in cap_owner:
		if cap_owner[key] == "alpha":
			score.alpha += delta * 1.0
		elif cap_owner[key] == "bravo":
			score.bravo += delta * 1.0
	if changed or Engine.get_process_frames() % 30 == 0:
		score_changed.emit(int(score.alpha), int(score.bravo))
		capture_changed.emit(cap_owner)
	var target: float = config.get("target", 200)
	if score.alpha >= target or score.bravo >= target:
		_end_match(score.alpha >= target)

func _tick_battle_royale(delta: float) -> void:
	br_zone_timer += delta
	if br_zone_timer > 12.0 and br_zone_radius > 12.0:
		br_zone_timer = 0.0
		br_zone_radius *= 0.78
		zone_changed.emit(br_zone_radius)
		kill_feed.emit("المنطقة تتقلص!")
	# ضرر خارج المنطقة
	for e in _all_combatants():
		if e.alive and e.global_position.length() > br_zone_radius:
			e.take_damage(6.0 * delta, "المنطقة")
	# فوز آخر صامد
	var alive_teams := {}
	for e in _all_combatants():
		if e.alive:
			alive_teams[e.team] = true
	if alive_teams.size() == 1:
		_end_match(alive_teams.has("alpha"))

func add_kill(team: String) -> void:
	if config.mode != "tdm":
		return
	score[team] += 1
	score_changed.emit(score.alpha, score.bravo)
	var target: int = config.get("target", 20)
	if score.alpha >= target:
		_end_match(true)
	elif score.bravo >= target:
		_end_match(false)

func _on_bot_died(bot: Bot, killer_name: String) -> void:
	bots.erase(bot)
	kill_feed.emit(killer_name + " ⚔ " + bot.display_name)
	if bot.team == "bravo":
		add_kill("alpha")
		if killer_name == player.display_name:
			player_kills += 1
			GameState.add_kill()
	else:
		add_kill("bravo")
	# إعادة ظهور في أنماط غير رويال (احفظ الفريق قبل تحرير الروبوت)
	if running and not _over and config.mode != "br":
		var dead_team: String = bot.team
		await get_tree().create_timer(4.0).timeout
		if running and not _over:
			_add_bot(dead_team, randi() % 90 + 10)

func _on_player_died(killer_name: String) -> void:
	player_deaths += 1
	GameState.add_death()
	add_kill("bravo")
	kill_feed.emit(killer_name + " ⚔ " + player.display_name)
	_respawn_t = 3.0
	if config.mode == "br":
		_check_br_end()

func _on_player_hit_confirmed(killed: bool) -> void:
	if hud:
		hud.call("show_hitmarker", killed)

func _check_br_end() -> void:
	var alive_teams := {}
	for e in _all_combatants():
		if e.alive:
			alive_teams[e.team] = true
	if alive_teams.size() == 1:
		_end_match(alive_teams.has("alpha"))

func _end_by_time() -> void:
	if config.mode == "tdm":
		_end_match(score.alpha >= score.bravo)
	elif config.mode == "domination":
		_end_match(score.alpha >= score.bravo)
	else:
		_end_match(player.alive)

func _end_match(won: bool) -> void:
	if _over:
		return
	_over = true
	running = false
	var reward := GameState.finish_match(won, player_kills, score.alpha)
	var stars := 0
	if config.get("stage_id", 0) > 0 and won:
		stars = 1 + (1 if player_deaths <= 2 else 0) + (1 if player_kills >= config.get("target", 10) else 0)
		GameState.complete_stage(config.stage_id, mini(stars, 3))
	var stats := {
		"kills": player_kills, "deaths": player_deaths, "won": won,
		"reward_gold": reward.gold, "stars": stars,
		"score_alpha": int(score.alpha), "score_bravo": int(score.bravo),
	}
	AudioMan.stop_ambience()
	AudioMan.play_music("menu_theme")
	match_ended.emit(won, stats)

func pause_match(p: bool) -> void:
	get_tree().paused = p

func quit_to_menu() -> void:
	running = false
	AudioMan.stop_ambience()
	AudioMan.stop_music()
	get_tree().paused = false
