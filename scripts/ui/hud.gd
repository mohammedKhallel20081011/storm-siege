class_name HUD
extends CanvasLayer
## HUD — صحة/درع/ذخيرة/خريطة مصغرة/سجل إقصاءات/نتيجة/وقت/مؤشر ضرر/خريطة تكتيكية.

var player: Player = null
var game: Game = null
var controls: TouchControls

var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _ammo_label: Label
var _weapon_label: Label
var _score_label: Label
var _time_label: Label
var _feed: VBoxContainer
var _hitmarker: Label
var _minimap: Control
var _tactical: Control
var _tactical_visible := false
var _compass: Label

func _init() -> void:
	layer = 10

func _ready() -> void:
	_build()
	controls = TouchControls.new()
	add_child(controls)
	controls.pause_pressed.connect(func(): get_parent().call("show_pause_menu"))
	controls.map_pressed.connect(_toggle_tactical)

func bind_game(g: Game) -> void:
	game = g
	g.score_changed.connect(_on_score)
	g.time_changed.connect(_on_time)
	g.kill_feed.connect(_on_feed)
	g.match_ended.connect(func(_w, _s): pass)
	g.zone_changed.connect(func(r): _on_feed("المنطقة الآن نصف قطرها %d م" % int(r)))

func bind_player(p: Player) -> void:
	player = p
	controls.bind_player(p)
	p.health_changed.connect(_on_health)
	p.ammo_changed.connect(_on_ammo)
	p.weapon_changed.connect(_on_weapon)
	_on_health(p.hp, p.armor)
	_on_ammo(p.current_mag(), p.current_reserve())
	_on_weapon(p.current_weapon_id())

func _build() -> void:
	# شريط الصحة والدرع (أسفل اليسار فوق العصا)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vb.position = Vector2(30, -120)
	vb.custom_minimum_size = Vector2(320, 90)
	add_child(vb)
	_armor_bar = _make_bar(Color(0.3, 0.6, 1.0))
	vb.add_child(_armor_bar)
	_hp_bar = _make_bar(Color(0.85, 0.3, 0.25))
	vb.add_child(_hp_bar)
	# الذخيرة (أسفل اليمين)
	var ammo_box := VBoxContainer.new()
	ammo_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_box.position = Vector2(-260, -140)
	ammo_box.alignment = BoxContainer.ALIGNMENT_END
	add_child(ammo_box)
	_ammo_label = UITheme.make_label("30 / 120", 44, UITheme.TEXT)
	ammo_box.add_child(_ammo_label)
	_weapon_label = UITheme.make_label("بندقية هجومية", 26, UITheme.GOLD)
	ammo_box.add_child(_weapon_label)
	# النتيجة والوقت (أعلى المنتصف)
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.position = Vector2(-180, 16)
	top.custom_minimum_size = Vector2(360, 60)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(top)
	_score_label = UITheme.make_label("0 : 0", 38, UITheme.TEXT)
	top.add_child(_score_label)
	top.add_child(_spacer(30))
	_time_label = UITheme.make_label("7:00", 34, UITheme.TEXT_DIM)
	top.add_child(_time_label)
	# بوصلة
	_compass = UITheme.make_label("ش", 26, UITheme.TEXT_DIM)
	_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass.position = Vector2(-20, 70)
	add_child(_compass)
	# سجل الإقصاءات (أعلى اليسار)
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_feed.position = Vector2(20, 120)
	add_child(_feed)
	# مؤشر الإصابة
	_hitmarker = UITheme.make_label("✕", 40, Color(1, 1, 1, 0))
	_hitmarker.set_anchors_preset(Control.PRESET_CENTER)
	_hitmarker.position = Vector2(-20, -60)
	add_child(_hitmarker)
	# الخريطة المصغرة (أعلى اليمين)
	_minimap = MiniMap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-240, 90)
	_minimap.custom_minimum_size = Vector2(220, 220)
	_minimap.size = Vector2(220, 220)
	add_child(_minimap)
	# الخريطة التكتيكية (ملء الشاشة)
	_tactical = TacticalMap.new()
	_tactical.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tactical.visible = false
	add_child(_tactical)

func _spacer(w: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 1)
	return c

func _make_bar(color: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = 100
	p.value = 100
	p.custom_minimum_size = Vector2(320, 26)
	p.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(6)
	p.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	p.add_theme_stylebox_override("fill", fill)
	return p

func _on_health(hp: int, armor: int) -> void:
	_hp_bar.value = hp
	_armor_bar.value = armor

func _on_ammo(mag: int, reserve: int) -> void:
	_ammo_label.text = "%d / %d" % [mag, reserve]

func _on_weapon(id: String) -> void:
	_weapon_label.text = WeaponDB.get_weapon(id).name

func _on_score(a: int, b: int) -> void:
	_score_label.text = "%d : %d" % [a, b]

func _on_time(sec: int) -> void:
	_time_label.text = "%d:%02d" % [sec / 60, sec % 60]

func _on_feed(text: String) -> void:
	var l := UITheme.make_label(text, 24, UITheme.TEXT)
	_feed.add_child(l)
	l.layout_direction = Control.LAYOUT_DIRECTION_LTR
	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(l):
		l.queue_free()

func show_hitmarker(killed: bool) -> void:
	_hitmarker.add_theme_color_override("font_color", Color(1, 0.3, 0.2) if killed else Color.WHITE)
	var tw := create_tween()
	_hitmarker.modulate.a = 1.0
	tw.tween_property(_hitmarker, "modulate:a", 0.0, 0.4)

func _toggle_tactical() -> void:
	_tactical_visible = not _tactical_visible
	_tactical.visible = _tactical_visible
	if _tactical_visible:
		_tactical.call("refresh", game)

func _process(_delta: float) -> void:
	if player and is_instance_valid(player):
		_minimap.call("update_view", player, game)
		if _tactical_visible:
			_tactical.call("refresh", game)
		AudioMan.set_listener_position(player.global_position)
		var deg := int(rad_to_deg(-player.rotation.y)) % 360
		var dirs := ["ش", "شق", "ق", "جق", "ج", "جغ", "غ", "شغ"]
		_compass.text = dirs[int((deg + 22) / 45) % 8]


class MiniMap extends Control:
	var _player: Player
	var _game: Game
	func update_view(p: Player, g: Game) -> void:
		_player = p
		_game = g
		queue_redraw()
	func _draw() -> void:
		draw_circle(size / 2, size.x / 2 - 4, Color(0, 0, 0, 0.45))
		draw_arc(size / 2, size.x / 2 - 4, 0, TAU, 40, Color(1, 1, 1, 0.3), 2.0)
		if not _player or not _game:
			return
		var scale := size.x / 140.0
		var pp := _player.global_position
		var fwd := -_player.global_transform.basis.z
		draw_line(size / 2, size / 2 + Vector2(fwd.x, fwd.z) * 24, Color(0.4, 0.8, 1.0), 3.0)
		for b in _game.bots:
			if not is_instance_valid(b) or not b.alive:
				continue
			var rel: Vector2 = Vector2(b.global_position.x - pp.x, b.global_position.z - pp.z) * scale
			if rel.length() < size.x / 2 - 10:
				var c := Color(0.3, 0.6, 1.0) if b.team == "alpha" else Color(1.0, 0.35, 0.2)
				draw_circle(size / 2 + rel, 4, c)


class TacticalMap extends Control:
	var _game: Game
	func refresh(g: Game) -> void:
		_game = g
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.08, 0.92))
		var center := size / 2
		var scale := minf(size.x, size.y) / 260.0
		draw_rect(Rect2(center - Vector2(120, 120) * scale, Vector2(240, 240) * scale), Color(0.2, 0.25, 0.3), false, 3.0)
		if not _game:
			return
		# نقاط السيطرة
		for key in _game.cap_points:
			var p: Vector3 = _game.cap_points[key]
			var owner: String = _game.cap_owner.get(key, "")
			var c := Color(0.3, 0.6, 1.0) if owner == "alpha" else (Color(1.0, 0.35, 0.2) if owner == "bravo" else Color(0.7, 0.7, 0.7))
			draw_circle(center + Vector2(p.x, p.z) * scale, 16, c)
			draw_string(UITheme.font(), center + Vector2(p.x, p.z) * scale + Vector2(-8, 10), key, HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.BLACK)
		# اللاعب
		if _game.player and is_instance_valid(_game.player):
			var pp := _game.player.global_position
			draw_circle(center + Vector2(pp.x, pp.z) * scale, 8, Color(0.4, 1.0, 0.5))
		for b in _game.bots:
			if not is_instance_valid(b) or not b.alive:
				continue
			var c := Color(0.3, 0.6, 1.0) if b.team == "alpha" else Color(1.0, 0.35, 0.2)
			draw_circle(center + Vector2(b.global_position.x, b.global_position.z) * scale, 6, c)
		# دائرة المنطقة في رويال
		if _game.config.mode == "br":
			draw_arc(center, _game.br_zone_radius * scale, 0, TAU, 64, Color(0.3, 0.6, 1.0, 0.8), 4.0)
		draw_string(UITheme.font(), Vector2(30, 50), "الخريطة التكتيكية — ألفا × برافو", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UITheme.GOLD)
