class_name MainMenu
extends Control
## القائمة الرئيسية — مطابقة لتصميم المستخدم مع مشهد 3D حي للشخصية.

signal open_screen(name: String)

var _name_label: Label
var _level_label: Label
var _xp_bar: ProgressBar
var _gold_label: Label
var _gems_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.full_screen_bg())
	# مشهد 3D حي للشخصية
	var vp := SubViewportContainer.new()
	vp.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	vp.stretch = true
	var sv := SubViewport.new()
	sv.size = Vector2i(640, 720)
	sv.transparent_bg = true
	sv.own_world_3d = true
	vp.add_child(sv)
	add_child(vp)
	var char_root := Node3D.new()
	sv.add_child(char_root)
	var soldier := Fx.build_soldier_mesh("alpha")
	char_root.add_child(soldier)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 3.2)
	cam.rotation.x = deg_to_rad(-10)
	sv.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
	light.light_energy = 2.0
	sv.add_child(light)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.07, 0.09, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.6)
	e.ambient_light_energy = 0.8
	env.environment = e
	sv.add_child(env)
	# تدوير بطيء للشخصية
	var tw := create_tween().set_loops()
	tw.tween_property(char_root, "rotation:y", TAU, 14.0).from(0.0)
	# العمود الرئيسي
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	root.position.x = -20
	root.size.x -= 20
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	# العنوان والشعار
	var title := UITheme.make_label("حصار العاصفة", 72, UITheme.GOLD)
	root.add_child(title)
	root.add_child(UITheme.make_label("اصمد في الخط. اكسر الحصار.", 30, UITheme.TEXT_DIM))
	root.add_child(_spacer(10))
	# بطاقة اللاعب
	var card := UITheme.make_panel()
	root.add_child(card)
	var card_h := HBoxContainer.new()
	card_h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	card_h.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(card_h)
	_name_label = UITheme.make_label(GameState.player_name, 30, UITheme.TEXT)
	_name_label.gui_input.connect(_on_name_click)
	card_h.add_child(_name_label)
	card_h.add_child(_spacer(20))
	_level_label = UITheme.make_label("★ 1", 30, UITheme.GOLD)
	card_h.add_child(_level_label)
	card_h.add_child(_spacer(20))
	var xp_l := UITheme.make_label("نقاط الخبرة", 22, UITheme.TEXT_DIM)
	card_h.add_child(xp_l)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(180, 20)
	_xp_bar.show_percentage = false
	card_h.add_child(_xp_bar)
	root.add_child(_spacer(6))
	# الذهب والجواهر
	var cur := HBoxContainer.new()
	cur.alignment = BoxContainer.ALIGNMENT_CENTER
	cur.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(cur)
	_gold_label = UITheme.make_label("🪙 650", 34, UITheme.GOLD)
	cur.add_child(_gold_label)
	cur.add_child(_spacer(40))
	_gems_label = UITheme.make_label("💎 20", 34, Color(0.4, 0.8, 1.0))
	cur.add_child(_gems_label)
	root.add_child(_spacer(10))
	# الأزرار 3×3
	var grid := GridContainer.new()
	grid.columns = 3
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	root.add_child(grid)
	var defs := [
		["العب", true, "play"],
		["لعب جماعي (شبكة محلية)", true, "lobby"],
		["العتاد", false, "gear"],
		["الشخصية", false, "character"],
		["المتجر", false, "shop"],
		["المهام", false, "missions"],
		["الإحصائيات", false, "stats"],
		["الإعدادات", false, "settings"],
		["خروج", false, "quit"],
	]
	for d in defs:
		var b := UITheme.make_button(d[0], d[1], 88)
		b.custom_minimum_size = Vector2(300, 88)
		if d[2] == "quit":
			b.add_theme_color_override("font_color", UITheme.RED)
		b.pressed.connect(func(): _on_btn(d[2]))
		grid.add_child(b)
	_refresh()
	GameState.gold_changed.connect(func(_v): _refresh())
	GameState.gems_changed.connect(func(_v): _refresh())
	GameState.xp_changed.connect(func(_l, _x): _refresh())

func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(h, h)
	return c

func _refresh() -> void:
	_name_label.text = GameState.player_name
	_level_label.text = "★ %d" % GameState.level
	_gold_label.text = "🪙 %d" % GameState.gold
	_gems_label.text = "💎 %d" % GameState.gems
	_xp_bar.max_value = GameState.xp_needed(GameState.level)
	_xp_bar.value = GameState.xp

func _on_name_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var dlg := ConfirmationDialog.new()
		dlg.title = "تغيير الاسم"
		dlg.ok_button_text = "حفظ"
		dlg.cancel_button_text = "إلغاء"
		var edit := LineEdit.new()
		edit.text = GameState.player_name
		edit.custom_minimum_size = Vector2(360, 50)
		edit.add_theme_font_override("font", UITheme.font())
		dlg.add_child(edit)
		add_child(dlg)
		dlg.popup_centered()
		dlg.confirmed.connect(func():
			GameState.player_name = edit.text.strip_edges().substr(0, 20)
			GameState.save_game()
			_refresh())

func _on_btn(id: String) -> void:
	if id == "quit":
		get_tree().quit()
	else:
		open_screen.emit(id)
