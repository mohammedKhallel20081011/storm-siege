class_name Main
extends Node
## المنسّق الرئيسي — الشاشات، بدء/إنهاء المباريات، الإيقاف المؤقت، محرر التخطيط.

var _menu_layer: CanvasLayer
var _current_screen: Control = null
var _game: Game = null
var _hud: HUD = null
var _pause_panel: Control = null
var _edit_controls := false

func _ready() -> void:
	AudioMan.play_music("menu_theme")
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 5
	add_child(_menu_layer)
	_first_run_tutorial()
	_show_main_menu()

func _clear_screen() -> void:
	if _current_screen:
		_current_screen.queue_free()
		_current_screen = null

func _show_main_menu() -> void:
	_clear_screen()
	var m := MainMenu.new()
	m.open_screen.connect(_on_open_screen)
	_menu_layer.add_child(m)
	_current_screen = m
	AudioMan.play_music("menu_theme")

func _on_open_screen(id: String) -> void:
	match id:
		"play":
			_clear_screen()
			var p := PlayMenu.new()
			p.back.connect(_show_main_menu)
			p.start_match.connect(_start_match)
			_menu_layer.add_child(p)
			_current_screen = p
		"lobby":
			_clear_screen()
			var l := LobbyMenu.new()
			l.back.connect(_show_main_menu)
			l.start_net_match.connect(_start_match)
			_menu_layer.add_child(l)
			_current_screen = l
		"settings":
			_clear_screen()
			var s := SettingsMenu.new()
			s.back.connect(_show_main_menu)
			s.edit_controls_requested.connect(_open_controls_editor)
			_menu_layer.add_child(s)
			_current_screen = s
		"character", "shop", "stats", "missions", "gear":
			_clear_screen()
			var titles := {"character": "الشخصية", "shop": "المتجر", "stats": "الإحصائيات", "missions": "المهام", "gear": "العتاد"}
			var sc := Panels.make_screen(titles[id])
			match id:
				"character": Panels.build_character(sc.body)
				"shop": Panels.build_shop(sc.body)
				"stats": Panels.build_stats(sc.body)
				"missions": Panels.build_missions(sc.body)
				"gear": Panels.build_gear(sc.body)
			sc.back.pressed.connect(_show_main_menu)
			_menu_layer.add_child(sc.root)
			_current_screen = sc.root

func _start_match(config: Dictionary) -> void:
	_clear_screen()
	_menu_layer.visible = false
	_game = Game.new()
	_hud = HUD.new()
	add_child(_game)
	add_child(_hud)
	_game.setup(config, _hud)
	_hud.bind_game(_game)
	_game.match_ended.connect(_on_match_ended)
	AudioMan.stop_music()

func _on_match_ended(won: bool, stats: Dictionary) -> void:
	await get_tree().create_timer(1.5).timeout
	var panel := UITheme.make_panel()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(620, 560)
	panel.position = Vector2(-310, -280)
	_menu_layer.add_child(panel)
	_menu_layer.visible = true
	var vb := VBoxContainer.new()
	vb.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	vb.add_child(UITheme.make_label("انتصار!" if won else "هزيمة", 64, UITheme.GREEN if won else UITheme.RED))
	if stats.get("stars", 0) > 0:
		vb.add_child(UITheme.make_label("★".repeat(stats.stars), 48, UITheme.GOLD))
	vb.add_child(UITheme.make_label("إقصاءات: %d   وفيات: %d" % [stats.kills, stats.deaths], 32, UITheme.TEXT))
	vb.add_child(UITheme.make_label("النتيجة: ألفا %d — برافو %d" % [stats.score_alpha, stats.score_bravo], 30, UITheme.TEXT))
	vb.add_child(UITheme.make_label("المكافأة: 🪙 %d" % stats.reward_gold, 32, UITheme.GOLD))
	var b := UITheme.make_button("العودة للقائمة", true, 80)
	b.pressed.connect(func():
		panel.queue_free()
		_end_game_cleanup()
		_show_main_menu())
	vb.add_child(b)

func _end_game_cleanup() -> void:
	if _game:
		_game.quit_to_menu()
		_game.queue_free()
		_game = null
	if _hud:
		_hud.queue_free()
		_hud = null

func show_pause_menu() -> void:
	if _pause_panel or not _game:
		return
	get_tree().paused = true
	_pause_panel = UITheme.make_panel()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.custom_minimum_size = Vector2(480, 480)
	_pause_panel.position = Vector2(-240, -240)
	add_child(_pause_panel)
	var vb := VBoxContainer.new()
	vb.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	_pause_panel.add_child(vb)
	vb.add_child(UITheme.make_label("إيقاف مؤقت", 44, UITheme.GOLD))
	var resume := UITheme.make_button("استئناف", true, 76)
	resume.pressed.connect(_close_pause)
	vb.add_child(resume)
	var edit := UITheme.make_button("تحرير تخطيط الأزرار", false, 70)
	edit.pressed.connect(func():
		_close_pause()
		_open_controls_editor())
	vb.add_child(edit)
	var quit := UITheme.make_button("انسحاب للقائمة", false, 70)
	quit.pressed.connect(func():
		_close_pause()
		GameState.finish_match(false, 0, 0)
		_end_game_cleanup()
		_show_main_menu())
	vb.add_child(quit)

func _close_pause() -> void:
	get_tree().paused = false
	if _pause_panel:
		_pause_panel.queue_free()
		_pause_panel = null

## محرر تخطيط الأزرار فوق HUD (سحب وإفلات) مع زر حجم وحفظ.
func _open_controls_editor() -> void:
	if _edit_controls:
		return
	_edit_controls = true
	get_tree().paused = false
	var tc: TouchControls = null
	if _hud:
		tc = _hud.controls
	else:
		tc = TouchControls.new()
		add_child(tc)
	tc.set_edit_mode(true)
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-400, -140)
	bar.custom_minimum_size = Vector2(800, 110)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.PANEL
	sb.set_corner_radius_all(12)
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.layout_direction = Control.LAYOUT_DIRECTION_RTL
	hb.add_theme_constant_override("h_separation", 14)
	bar.add_child(hb)
	hb.add_child(UITheme.make_label("اسحب الأزرار لإعادة ترتيبها", 26, UITheme.TEXT))
	var bigger := UITheme.make_button("تكبير", false, 64)
	var smaller := UITheme.make_button("تصغير", false, 64)
	var reset := UITheme.make_button("إعادة ضبط", false, 64)
	var done := UITheme.make_button("حفظ وإنهاء", true, 64)
	hb.add_child(bigger)
	hb.add_child(smaller)
	hb.add_child(reset)
	hb.add_child(done)
	var selected := "fire"
	bigger.pressed.connect(func(): tc.resize_button(selected, 16))
	smaller.pressed.connect(func(): tc.resize_button(selected, -16))
	reset.pressed.connect(func(): tc.reset_layout())
	done.pressed.connect(func():
		tc.set_edit_mode(false)
		tc.save_layout()
		var problems := tc.validate_layout()
		if problems.is_empty():
			print("[Controls] layout OK")
		else:
			push_warning("[Controls] " + str(problems))
		bar.queue_free()
		if not _hud:
			tc.queue_free()
		_edit_controls = false)

## شرح سريع للأزرار عند أول تشغيل
func _first_run_tutorial() -> void:
	if GameState.matches > 0 or FileAccess.file_exists(GameState.SAVE_PATH):
		return
	await get_tree().create_timer(0.6).timeout
	var dlg := AcceptDialog.new()
	dlg.title = "شرح سريع للأزرار"
	dlg.ok_button_text = "فهمت"
	dlg.dialog_text = "عصا يسار للحركة · اسحب يمين الشاشة للنظر\n● إطلاق · ◎ تصويب · ↻ تلقيم · ▲ قفز · ▼ انحناء\n» جري · ⇄ تبديل سلاح · ◉ قنبلة · 👁 منظور أول/ثالث\n▦ خريطة تكتيكية · ≡ النتائج · ⏸ إيقاف"
	dlg.add_theme_font_override("font", UITheme.font())
	add_child(dlg)
	dlg.popup_centered()

func _unhandled_input(event: InputEvent) -> void:
	# زر الرجوع في أندرويد
	if event.is_action_pressed("ui_cancel"):
		if _game and not _pause_panel:
			show_pause_menu()
		elif _pause_panel:
			_close_pause()
		elif _current_screen and not _current_screen is MainMenu:
			_show_main_menu()
