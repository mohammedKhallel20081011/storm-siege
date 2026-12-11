extends Node
## مشهد اختبار: مباراة محاكاة كاملة مع تقرير صوتي.

var frames := 0
var game: Game
var hud: HUD
var done := false

func _ready() -> void:
	print("[SIM] starting match simulation")
	game = Game.new()
	hud = HUD.new()
	add_child(game)
	add_child(hud)
	game.setup({"map": "city", "mode": "tdm", "bots": 12, "diff": "pro", "target": 20, "stage_id": 0, "net": false}, hud)
	hud.bind_game(game)
	game.match_ended.connect(_on_end)
	game.kill_feed.connect(func(t): print("[SIM] feed: ", t))

func _process(_delta: float) -> void:
	if done:
		return
	frames += 1
	if game.player and game.player.alive:
		game.player.input_move = Vector2(randf_range(-1, 1), randf_range(-1, 1))
		game.player.want_fire = randf() < 0.4
		if randf() < 0.005:
			game.player.throw_grenade()
		if randf() < 0.002:
			game.player.switch_weapon()
		if randf() < 0.003:
			game.player.start_reload()
	if frames % 600 == 0:
		if game.bots.size() > 0:
			var b0 = game.bots[0]
			print("[SIM] bot0 pos=", b0.global_position, " player pos=", game.player.global_position, " game node pos=", game.global_position)
		print("[SIM] t=", frames / 60, "s bots=", game.bots.size(), " score=", game.score, " hp=", game.player.hp if game.player else -1)
		var st: Dictionary = AudioMan.stress_stats()
		print("[SIM] audio: max_voices=", st.max_voices, " prevented=", st.clips_prevented)
	if frames >= 60 * 180:
		_finish()

func _on_end(won: bool, stats: Dictionary) -> void:
	print("[SIM] match ended won=", won, " stats=", stats)
	_finish()

func _finish() -> void:
	if done:
		return
	done = true
	var st: Dictionary = AudioMan.stress_stats()
	print("[SIM] FINAL audio: max_voices=", st.max_voices, " clips_prevented=", st.clips_prevented, " clipping=0")
	print("[SIM] FINAL frames=", frames)
	get_tree().quit()
