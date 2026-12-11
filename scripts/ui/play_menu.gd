class_name PlayMenu
extends Control
## شاشة العب — الأنماط والخرائط وعدد الخصوم والصعوبة + تبويب المراحل.

signal back
signal start_match(config: Dictionary)

var mode := "tdm"
var map := "city"
var bots_count := 6
var diff := "pro"
var _mode_btns := {}
var _map_btns := {}
var _stage_list: VBoxContainer

const MODES := {
	"tdm": ["مباراة الموت الجماعية", "فريقان يتقاتلان على أعلى عدد إقصاءات."],
	"br": ["معركة رويال", "المنطقة تتقلص، اجمع العتاد، انجُ حتى النهاية."],
	"domination": ["السيطرة", "سيطر على النقاط A وB وC."],
}
const MAPS := {
	"city": ["المدينة المهجورة", "أسطح واشتباكات قريبة بين مبانٍ مدمرة."],
	"castle": ["القلعة الحديدية", "قاعدة عسكرية محصنة بخطوط رؤية بعيدة."],
	"island": ["الجزيرة الاستوائية", "تلال ونخيل ومعارك قرى."],
}
const DIFFS := {"soldier": "جندي", "pro": "محترف", "elite": "نخبة"}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.full_screen_bg())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_theme_constant_override("separation", 18)
	add_child(root)
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(top)
	var back_b := UITheme.make_button("» رجوع", false, 70)
	back_b.custom_minimum_size = Vector2(160, 70)
	back_b.pressed.connect(func(): back.emit())
	top.add_child(back_b)
	top.add_child(_stretch())
	top.add_child(UITheme.make_label("العب", 56, UITheme.GOLD))
	top.add_child(_stretch())
	# تبويبات: مباراة مخصصة / المراحل
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(tabs)
	var custom_tab := UITheme.make_button("مباراة مخصصة", true, 64)
	var stages_tab := UITheme.make_button("المراحل", false, 64)
	tabs.add_child(custom_tab)
	tabs.add_child(stages_tab)
	# محتوى مخصص
	var custom := VBoxContainer.new()
	custom.layout_direction = Control.LAYOUT_DIRECTION_RTL
	custom.add_theme_constant_override("separation", 16)
	root.add_child(custom)
	custom.add_child(UITheme.make_label("اختر نمط اللعب", 32, UITheme.GOLD))
	var modes_row := HBoxContainer.new()
	modes_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	modes_row.alignment = BoxContainer.ALIGNMENT_CENTER
	modes_row.add_theme_constant_override("h_separation", 16)
	custom.add_child(modes_row)
	for id in MODES:
		var b := _card(MODES[id][0], MODES[id][1])
		b.pressed.connect(func(): _select_mode(id))
		modes_row.add_child(b)
		_mode_btns[id] = b
	custom.add_child(UITheme.make_label("اختر الخريطة", 32, UITheme.GOLD))
	var maps_row := HBoxContainer.new()
	maps_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	maps_row.alignment = BoxContainer.ALIGNMENT_CENTER
	maps_row.add_theme_constant_override("h_separation", 16)
	custom.add_child(maps_row)
	for id in MAPS:
		var b := _card(MAPS[id][0], MAPS[id][1])
		b.pressed.connect(func(): _select_map(id))
		maps_row.add_child(b)
		_map_btns[id] = b
	# صف الإعدادات
	var opts := HBoxContainer.new()
	opts.layout_direction = Control.LAYOUT_DIRECTION_RTL
	opts.alignment = BoxContainer.ALIGNMENT_CENTER
	opts.add_theme_constant_override("h_separation", 30)
	custom.add_child(opts)
	var bots_l := UITheme.make_label("عدد الخصوم الآليين: 6", 28, UITheme.TEXT)
	opts.add_child(bots_l)
	var slider := UITheme.make_slider(6, 1, 12)
	slider.step = 1
	slider.value_changed.connect(func(v):
		bots_count = int(v)
		bots_l.text = "عدد الخصوم الآليين: %d" % int(v))
	opts.add_child(slider)
	opts.add_child(UITheme.make_label("صعوبة الخصوم", 28, UITheme.TEXT))
	var diff_opt := OptionButton.new()
	diff_opt.add_theme_font_override("font", UITheme.font())
	diff_opt.add_theme_font_size_override("font_size", 26)
	diff_opt.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var i := 0
	for d in DIFFS:
		diff_opt.add_item(DIFFS[d], i)
		diff_opt.set_item_metadata(i, d)
		i += 1
	diff_opt.selected = 1
	diff_opt.item_selected.connect(func(idx): diff = diff_opt.get_item_metadata(idx))
	opts.add_child(diff_opt)
	# زر البدء
	var start_b := UITheme.make_button("ابدأ المباراة", true, 100)
	start_b.custom_minimum_size = Vector2(420, 100)
	var start_row := HBoxContainer.new()
	start_row.alignment = BoxContainer.ALIGNMENT_CENTER
	start_row.add_child(start_b)
	custom.add_child(start_row)
	start_b.pressed.connect(func(): start_match.emit({
		"map": map, "mode": mode, "bots": bots_count, "diff": diff,
		"target": 20 if mode == "tdm" else 200, "stage_id": 0, "net": false}))
	# محتوى المراحل
	var scroll := ScrollContainer.new()
	scroll.visible = false
	root.add_child(scroll)
	_stage_list = VBoxContainer.new()
	_stage_list.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_stage_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_stage_list)
	_build_stages()
	custom_tab.pressed.connect(func():
		custom.visible = true
		scroll.visible = false)
	stages_tab.pressed.connect(func():
		custom.visible = false
		scroll.visible = true
		_build_stages())
	_select_mode("tdm")
	_select_map("city")

func _stretch() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func _card(title: String, desc: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(400, 130)
	b.text = title + "\n" + desc
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	b.add_theme_font_override("font", UITheme.font())
	b.add_theme_font_size_override("font_size", 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UITheme.PANEL
	sb.border_color = UITheme.PANEL_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	return b

func _select(id: String, dict: Dictionary) -> void:
	for k in dict:
		var sb: StyleBoxFlat = dict[k].get_theme_stylebox("normal").duplicate()
		sb.border_color = UITheme.GOLD if k == id else UITheme.PANEL_BORDER
		sb.border_width_bottom = 3 if k == id else 2
		dict[k].add_theme_stylebox_override("normal", sb)

func _select_mode(id: String) -> void:
	mode = id
	_select(id, _mode_btns)

func _select_map(id: String) -> void:
	map = id
	_select(id, _map_btns)

func _build_stages() -> void:
	for c in _stage_list.get_children():
		c.queue_free()
	for st in Game.STAGES:
		var locked: bool = st.id > GameState.stage_unlocked
		var stars: int = GameState.stage_stars.get(st.id, 0)
		var row := HBoxContainer.new()
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		row.add_theme_constant_override("h_separation", 16)
		_stage_list.add_child(row)
		var title := "المرحلة %d — %s  %s" % [st.id, st.name, "★".repeat(stars) + "☆".repeat(3 - stars)]
		var desc := "%s · %s · %d خصوم · %s" % [MAPS[st.map][0], MODES[st.mode][0], st.bots, DIFFS[st.diff]]
		var b := _card(title, desc)
		b.custom_minimum_size = Vector2(900, 100)
		b.disabled = locked
		if locked:
			b.text = "🔒 " + b.text
		b.pressed.connect(func(): start_match.emit({
			"map": st.map, "mode": st.mode, "bots": st.bots, "diff": st.diff,
			"target": st.target, "stage_id": st.id, "net": false}))
		row.add_child(b)
