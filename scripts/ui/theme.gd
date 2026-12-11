class_name UITheme
extends RefCounted
## الهوية البصرية للواجهات — داكن + ذهبي، عربي RTL بخط Cairo.

const GOLD := Color(0.85, 0.62, 0.18)
const GOLD_DARK := Color(0.65, 0.45, 0.1)
const BG := Color(0.06, 0.08, 0.11, 0.97)
const PANEL := Color(0.11, 0.14, 0.19, 0.95)
const PANEL_BORDER := Color(0.3, 0.35, 0.42)
const TEXT := Color(0.92, 0.93, 0.95)
const TEXT_DIM := Color(0.6, 0.65, 0.7)
const RED := Color(0.85, 0.25, 0.2)
const GREEN := Color(0.3, 0.75, 0.4)

static var _font: FontFile = null

static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/Cairo.ttf")
	return _font

static func make_button(text: String, primary := false, min_h := 76) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD if primary else PANEL
	sb.border_color = GOLD if primary else PANEL_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate()
	hov.bg_color = GOLD_DARK if primary else PANEL.lightened(0.15)
	b.add_theme_stylebox_override("hover", hov)
	var prs := sb.duplicate()
	prs.bg_color = GOLD_DARK.darkened(0.2) if primary else PANEL.darkened(0.15)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_color_override("font_color", Color(0.08, 0.06, 0.02) if primary else TEXT)
	b.pressed.connect(func(): AudioMan.play_ui("click"))
	b.mouse_entered.connect(func(): AudioMan.play_ui("hover"))
	return b

static func make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.border_color = PANEL_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)
	return p

static func make_label(text: String, size := 28, color := TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.layout_direction = Control.LAYOUT_DIRECTION_RTL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func make_slider(value: float, min_v := 0.0, max_v := 1.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = 0.01
	s.value = value
	s.custom_minimum_size = Vector2(300, 40)
	s.layout_direction = Control.LAYOUT_DIRECTION_LTR
	return s

static func full_screen_bg() -> ColorRect:
	var c := ColorRect.new()
	c.color = BG
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c
