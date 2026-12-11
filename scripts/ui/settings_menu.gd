class_name SettingsMenu
extends Control
## الإعدادات — عام / رسومات / صوت / أزرار التحكم (محرر تخطيط) / حساسية.

signal back
signal edit_controls_requested

var _content: VBoxContainer
var _tabs := {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.full_screen_bg())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(top)
	var back_b := UITheme.make_button("» رجوع", false, 70)
	back_b.custom_minimum_size = Vector2(160, 70)
	back_b.pressed.connect(func(): back.emit())
	top.add_child(back_b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(UITheme.make_label("الإعدادات", 52, UITheme.GOLD))
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer2)
	var tabs_row := HBoxContainer.new()
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(tabs_row)
	for t in ["عام", "رسومات", "صوت", "أزرار التحكم", "حساسية"]:
		var b := UITheme.make_button(t, false, 64)
		b.custom_minimum_size = Vector2(200, 64)
		b.pressed.connect(func(): _show_tab(t))
		tabs_row.add_child(b)
		_tabs[t] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_content.add_theme_constant_override("separation", 14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_show_tab("عام")

func _clear() -> void:
	for c in _content.get_children():
		c.queue_free()

func _row(label_text: String, control: Control) -> void:
	var h := HBoxContainer.new()
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	h.add_theme_constant_override("h_separation", 24)
	var l := UITheme.make_label(label_text, 28, UITheme.TEXT)
	l.custom_minimum_size = Vector2(280, 50)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(l)
	h.add_child(control)
	_content.add_child(h)

func _show_tab(t: String) -> void:
	_clear()
	match t:
		"عام":
			var haptics := CheckBox.new()
			haptics.text = "اهتزاز خفيف عند اللمس"
			haptics.button_pressed = GameState.settings.haptics
			haptics.add_theme_font_override("font", UITheme.font())
			haptics.add_theme_font_size_override("font_size", 28)
			haptics.toggled.connect(func(v): GameState.set_setting("haptics", v))
			_content.add_child(haptics)
			var fps := CheckBox.new()
			fps.text = "إظهار معدل الإطارات"
			fps.button_pressed = GameState.settings.show_fps
			fps.add_theme_font_override("font", UITheme.font())
			fps.add_theme_font_size_override("font_size", 28)
			fps.toggled.connect(func(v): GameState.set_setting("show_fps", v))
			_content.add_child(fps)
			var auto := CheckBox.new()
			auto.text = "جري تلقائي"
			auto.button_pressed = GameState.settings.auto_sprint
			auto.add_theme_font_override("font", UITheme.font())
			auto.add_theme_font_size_override("font_size", 28)
			auto.toggled.connect(func(v): GameState.set_setting("auto_sprint", v))
			_content.add_child(auto)
		"رسومات":
			var opt := OptionButton.new()
			opt.add_theme_font_override("font", UITheme.font())
			opt.add_theme_font_size_override("font_size", 28)
			for i in ["منخفض", "متوسط", "عالٍ", "فائق"]:
				opt.add_item(i)
			opt.selected = GameState.settings.graphics
			opt.item_selected.connect(func(idx): GameState.set_setting("graphics", idx))
			_row("جودة الرسومات", opt)
			var fov := UITheme.make_slider(GameState.settings.fov, 60, 100)
			fov.step = 1
			fov.value_changed.connect(func(v): GameState.set_setting("fov", v))
			_row("مجال الرؤية (FOV)", fov)
		"صوت":
			for d in [["عام", "volume_master"], ["مؤثرات", "volume_sfx"], ["موسيقى", "volume_music"]]:
				var s := UITheme.make_slider(GameState.settings[d[1]])
				s.value_changed.connect(func(v): GameState.set_setting(d[1], v))
				_row(d[0], s)
		"أزرار التحكم":
			var op := UITheme.make_slider(GameState.settings.controls_opacity)
			op.value_changed.connect(func(v):
				GameState.set_setting("controls_opacity", v))
			_row("شفافية الأزرار", op)
			var edit_b := UITheme.make_button("تحرير تخطيط الأزرار (سحب وإفلات)", true, 80)
			edit_b.pressed.connect(func(): edit_controls_requested.emit())
			_content.add_child(edit_b)
			var reset_b := UITheme.make_button("إعادة ضبط التخطيط", false, 70)
			reset_b.pressed.connect(func():
				var f := FileAccess.open(GameState.LAYOUT_PATH, FileAccess.WRITE)
				if f: f.close()
				DirAccess.remove_absolute(GameState.LAYOUT_PATH))
			_content.add_child(reset_b)
			var note := UITheme.make_label("كل زر أكبر من 48dp، بلا تداخل، ضمن حواف الشاشة الآمنة.", 24, UITheme.TEXT_DIM)
			_content.add_child(note)
		"حساسية":
			var look := UITheme.make_slider(GameState.settings.sensitivity)
			look.value_changed.connect(func(v): GameState.set_setting("sensitivity", v))
			_row("حساسية النظر", look)
			var aim := UITheme.make_slider(GameState.settings.aim_sensitivity)
			aim.value_changed.connect(func(v): GameState.set_setting("aim_sensitivity", v))
			_row("حساسية التصويب", aim)
			var curve := UITheme.make_label("منحنى الاستجابة: تسارع تدريجي (كلما أسرعت بالسحب زادت السرعة)", 24, UITheme.TEXT_DIM)
			_content.add_child(curve)
