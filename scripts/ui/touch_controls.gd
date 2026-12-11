class_name TouchControls
extends CanvasLayer
## أزرار التحكم — عصا يسار عائمة، منطقة نظر يمين، أزرار كاملة بأيقونات،
## لمس متعدد بلا تعارض، محرر تخطيط (سحب/حجم/حفظ/إعادة ضبط)، Safe Area.

signal pause_pressed
signal map_pressed
signal scoreboard_pressed
signal scoreboard_released

const BTN_MIN := 96  # ~48dp على كثافات الشاشة الشائعة

var player: Player = null
var edit_mode := false

var _joystick_base: Control
var _joystick_knob: Control
var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _look_touch := -1
var _look_last := Vector2.ZERO
var _buttons := {}
var _drag_btn: Control = null
var _drag_offset := Vector2.ZERO

const DEFAULT_LAYOUT := {
	"fire": {"pos": [1.0, 0.62], "anchor": "br", "size": 150},
	"aim": {"pos": [1.0, 0.82], "anchor": "br", "size": 110},
	"reload": {"pos": [0.88, 0.72], "anchor": "br", "size": 100},
	"jump": {"pos": [1.0, 0.44], "anchor": "br", "size": 110},
	"crouch": {"pos": [0.87, 0.52], "anchor": "br", "size": 100},
	"sprint": {"pos": [0.0, 0.38], "anchor": "bl", "size": 100},
	"weapon": {"pos": [0.78, 0.85], "anchor": "br", "size": 96},
	"grenade": {"pos": [0.78, 0.62], "anchor": "br", "size": 96},
	"camera": {"pos": [0.02, 0.14], "anchor": "tl", "size": 88},
	"map": {"pos": [0.5, 0.02], "anchor": "tc", "size": 88},
	"score": {"pos": [0.98, 0.02], "anchor": "tr", "size": 88},
	"pause": {"pos": [0.02, 0.02], "anchor": "tl", "size": 88},
}

const ICONS := {
	"fire": "●", "aim": "◎", "reload": "↻", "jump": "▲", "crouch": "▼",
	"sprint": "»", "weapon": "⇄", "grenade": "◉", "camera": "👁",
	"map": "▦", "score": "≡", "pause": "⏸",
}

var layout := {}

func _ready() -> void:
	layer = 20
	_load_layout()
	_build()
	get_viewport().size_changed.connect(_on_resized)

func bind_player(p: Player) -> void:
	player = p

func _load_layout() -> void:
	layout = DEFAULT_LAYOUT.duplicate(true)
	if FileAccess.file_exists(GameState.LAYOUT_PATH):
		var f := FileAccess.open(GameState.LAYOUT_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			for k in parsed:
				layout[k] = parsed[k]

func save_layout() -> void:
	var f := FileAccess.open(GameState.LAYOUT_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(layout))
	f.close()

func reset_layout() -> void:
	layout = DEFAULT_LAYOUT.duplicate(true)
	for k in _buttons:
		_buttons[k].queue_free()
	_buttons.clear()
	_build_buttons()
	save_layout()

func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size

func _build() -> void:
	# عصا الحركة
	_joystick_base = Control.new()
	_joystick_base.custom_minimum_size = Vector2(220, 220)
	add_child(_joystick_base)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.08)
	sb.set_corner_radius_all(110)
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.set_border_width_all(2)
	bg.add_theme_stylebox_override("panel", sb)
	_joystick_base.add_child(bg)
	_joystick_knob = Panel.new()
	_joystick_knob.custom_minimum_size = Vector2(90, 90)
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(1, 1, 1, 0.25)
	ksb.set_corner_radius_all(45)
	_joystick_knob.add_theme_stylebox_override("panel", ksb)
	_joystick_base.add_child(_joystick_knob)
	_joystick_base.visible = false
	_build_buttons()
	_apply_opacity()

func _build_buttons() -> void:
	for key in layout:
		_add_button(key)

func _add_button(key: String) -> void:
	var cfg: Dictionary = layout[key]
	var b := Button.new()
	b.text = ICONS.get(key, key)
	b.add_theme_font_size_override("font_size", 44)
	var size: int = maxi(int(cfg.get("size", 100)), BTN_MIN)
	b.custom_minimum_size = Vector2(size, size)
	b.name = "btn_" + key
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.12, 0.16, 0.55)
	sb.border_color = UITheme.GOLD if key == "fire" else Color(1, 1, 1, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(size / 2)
	b.add_theme_stylebox_override("normal", sb)
	var prs := sb.duplicate()
	prs.bg_color = Color(0.85, 0.62, 0.18, 0.6)
	b.add_theme_stylebox_override("pressed", prs)
	add_child(b)
	_buttons[key] = b
	_place_button(key)
	b.gui_input.connect(_on_button_input.bind(key, b))

func _place_button(key: String) -> void:
	var cfg: Dictionary = layout[key]
	var b: Control = _buttons[key]
	var sc := _screen()
	var size := b.custom_minimum_size.x
	var pos := Vector2(cfg.pos[0] * sc.x, cfg.pos[1] * sc.y)
	match cfg.get("anchor", "br"):
		"br": pos -= Vector2(size, size) + Vector2(24, 24)
		"bl": pos -= Vector2(0, size) ; pos += Vector2(24, -24)
		"tl": pos += Vector2(24, 24)
		"tr": pos -= Vector2(size, 0) ; pos += Vector2(-24, 24)
		"tc": pos -= Vector2(size / 2, 0) ; pos += Vector2(0, 16)
	# إبعاد عن الحواف (Safe Area)
	pos.x = clampf(pos.x, 12, sc.x - size - 12)
	pos.y = clampf(pos.y, 12, sc.y - size - 12)
	b.position = pos
	b.size = b.custom_minimum_size

func _apply_opacity() -> void:
	var o: float = GameState.settings.get("controls_opacity", 0.85)
	for k in _buttons:
		_buttons[k].modulate.a = o

func set_edit_mode(v: bool) -> void:
	edit_mode = v
	for k in _buttons:
		_buttons[k].modulate.a = 1.0 if v else GameState.settings.get("controls_opacity", 0.85)


func _input(event: InputEvent) -> void:
	if edit_mode:
		_handle_edit_input(event)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < _screen().x * 0.4 and _joy_touch == -1 and not _over_button(event.position):
				_joy_touch = event.index
				_joy_center = event.position
				_joystick_base.position = event.position - Vector2(110, 110)
				_joystick_base.size = Vector2(220, 220)
				_joystick_base.visible = true
				_center_knob()
			elif _look_touch == -1 and not _over_button(event.position):
				_look_touch = event.index
				_look_last = event.position
		else:
			if event.index == _joy_touch:
				_joy_touch = -1
				_joystick_base.visible = false
				if player:
					player.input_move = Vector2.ZERO
			elif event.index == _look_touch:
				_look_touch = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_touch:
			var d: Vector2 = event.position - _joy_center
			var dead := 12.0
			if d.length() > dead:
				var v: Vector2 = d.limit_length(90.0) / 90.0
				if player:
					player.input_move = v
				_joystick_knob.position = Vector2(65, 65) + d.limit_length(65.0)
			else:
				if player:
					player.input_move = Vector2.ZERO
				_center_knob()
		elif event.index == _look_touch:
			var delta: Vector2 = event.position - _look_last
			_look_last = event.position
			if player:
				# منحنى استجابة: تضخيم السحبات السريعة
				var boosted: Vector2 = delta * (1.0 + delta.length() * 0.01)
				player.input_look += boosted * 60.0
	# دعم الفأرة/الكيبورد للاختبار على سطح المكتب
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		if player:
			player.input_look += event.relative * 60.0

func _on_resized() -> void:
	for k in _buttons:
		_place_button(k)

func _over_button(pos: Vector2) -> bool:
	for k in _buttons:
		if _buttons[k].get_global_rect().has_point(pos):
			return true
	return false

func _center_knob() -> void:
	_joystick_knob.position = Vector2(65, 65)

func _on_button_input(event: InputEvent, key: String, btn: Control) -> void:
	if edit_mode:
		return
	if not player:
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var pressed: bool = event.pressed
		match key:
			"fire": player.want_fire = pressed
			"aim": player.aiming = pressed
			"jump": if pressed: player.want_jump = true
			"reload": if pressed: player.start_reload()
			"crouch": if pressed: player.set_crouch(not player.crouching)
			"sprint": player.sprinting = pressed
			"weapon": if pressed: player.switch_weapon()
			"grenade": if pressed: player.throw_grenade()
			"camera": if pressed: player.toggle_perspective()
			"pause": if pressed: pause_pressed.emit()
			"map": if pressed: map_pressed.emit()
			"score":
				if pressed: scoreboard_pressed.emit()
				else: scoreboard_released.emit()
		if pressed:
			btn.modulate = Color(1.4, 1.4, 1.4)
			if GameState.settings.get("haptics", true):
				Input.vibrate_handheld(15)
		else:
			btn.modulate = Color.WHITE
			_apply_opacity()

# ---------- محرر التخطيط ----------
func _handle_edit_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			for k in _buttons:
				var b: Control = _buttons[k]
				if b.get_global_rect().has_point(event.position):
					_drag_btn = b
					_drag_offset = event.position - b.global_position
					_drag_btn.set_meta("key", k)
					break
		else:
			if _drag_btn:
				_save_btn_layout(_drag_btn)
				_drag_btn = null
	elif event is InputEventScreenDrag and _drag_btn:
		var sc := _screen()
		var size := _drag_btn.size.x
		var pos: Vector2 = event.position - _drag_offset
		pos.x = clampf(pos.x, 12, sc.x - size - 12)
		pos.y = clampf(pos.y, 12, sc.y - size - 12)
		_drag_btn.position = pos

func _save_btn_layout(b: Control) -> void:
	var key: String = b.get_meta("key")
	var sc := _screen()
	var size := b.size.x
	# حفظ كنسب مع مرساة أقرب زاوية
	var center := b.position + b.size / 2
	var anchor := "br" if center.x > sc.x / 2 else "bl"
	if center.y < sc.y * 0.25:
		anchor = "tr" if center.x > sc.x / 2 else "tl"
	var pos := b.position
	match anchor:
		"br": layout[key].pos = [(pos.x + size + 24) / sc.x, (pos.y + size + 24) / sc.y]
		"bl": layout[key].pos = [(pos.x - 24) / sc.x, (pos.y + size + 24) / sc.y]
		"tl": layout[key].pos = [(pos.x - 24) / sc.x, (pos.y - 24) / sc.y]
		"tr": layout[key].pos = [(pos.x + size + 24) / sc.x, (pos.y - 24) / sc.y]
	layout[key].anchor = anchor
	save_layout()

func resize_button(key: String, delta: float) -> void:
	layout[key].size = clampi(int(layout[key].get("size", 100) + delta), BTN_MIN, 220)
	_buttons[key].custom_minimum_size = Vector2(layout[key].size, layout[key].size)
	_place_button(key)
	save_layout()

## فحص آلي: كل زر داخل الشاشة وبلا تداخل — يعيد قائمة مشاكل.
func validate_layout() -> Array:
	var problems := []
	var sc := _screen()
	var rects := {}
	for k in _buttons:
		var r: Rect2 = _buttons[k].get_global_rect()
		if not Rect2(Vector2.ZERO, sc).encloses(r):
			problems.append("زر خارج الشاشة: " + k)
		rects[k] = r
	var keys := rects.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			if rects[keys[i]].intersects(rects[keys[j]]):
				problems.append("تداخل: " + keys[i] + " مع " + keys[j])
	return problems
