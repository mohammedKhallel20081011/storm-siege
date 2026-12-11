class_name LobbyMenu
extends Control
## اللعب الجماعي عبر الشبكة المحلية / Hotspot — استضافة، اكتشاف تلقائي، IP يدوي،
## ردهة 2-8، شاشة اختبار اتصال (ping + فقد الحزم).

signal back
signal start_net_match(config: Dictionary)

var _list: VBoxContainer
var _status: Label
var _hosts: VBoxContainer
var _lobby_panel: VBoxContainer
var _join_panel: VBoxContainer
var _ping_label: Label
var _in_lobby := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UITheme.full_screen_bg())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.add_child(top)
	var back_b := UITheme.make_button("» رجوع", false, 70)
	back_b.custom_minimum_size = Vector2(160, 70)
	back_b.pressed.connect(func():
		NetMan.leave()
		back.emit())
	top.add_child(back_b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UITheme.make_label("لعب جماعي — شبكة محلية", 48, UITheme.GOLD))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp2)
	_status = UITheme.make_label("اتصل بنفس الواي فاي أو فعّل نقطة الاتصال (Hotspot) — بلا إنترنت", 26, UITheme.TEXT_DIM)
	root.add_child(_status)
	_ping_label = UITheme.make_label("", 28, UITheme.GREEN)
	root.add_child(_ping_label)
	# لوحة الانضمام
	_join_panel = VBoxContainer.new()
	_join_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_join_panel.add_theme_constant_override("separation", 14)
	root.add_child(_join_panel)
	var host_b := UITheme.make_button("استضافة مباراة (مضيف)", true, 90)
	host_b.custom_minimum_size = Vector2(420, 90)
	host_b.pressed.connect(_on_host)
	_join_panel.add_child(host_row(host_b))
	var search_b := UITheme.make_button("بحث تلقائي عن مضيف", false, 80)
	search_b.custom_minimum_size = Vector2(420, 80)
	search_b.pressed.connect(_on_search)
	_join_panel.add_child(host_row(search_b))
	_hosts = VBoxContainer.new()
	_hosts.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_join_panel.add_child(_hosts)
	# IP يدوي
	var ip_row := HBoxContainer.new()
	ip_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	ip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ip_row.add_theme_constant_override("h_separation", 12)
	_join_panel.add_child(ip_row)
	ip_row.add_child(UITheme.make_label("أو IP يدوي:", 26, UITheme.TEXT_DIM))
	var ip_edit := LineEdit.new()
	ip_edit.placeholder_text = "192.168.1.5"
	ip_edit.custom_minimum_size = Vector2(260, 56)
	ip_edit.layout_direction = Control.LAYOUT_DIRECTION_LTR
	ip_row.add_child(ip_edit)
	var join_b := UITheme.make_button("انضمام", false, 56)
	join_b.custom_minimum_size = Vector2(140, 56)
	join_b.pressed.connect(func(): _join(ip_edit.text.strip_edges()))
	ip_row.add_child(join_b)
	# لوحة الردهة
	_lobby_panel = VBoxContainer.new()
	_lobby_panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_lobby_panel.add_theme_constant_override("separation", 12)
	_lobby_panel.visible = false
	root.add_child(_lobby_panel)
	_lobby_panel.add_child(UITheme.make_label("الردهة (2-8 لاعبين) — الروبوتات تملأ الفراغ", 30, UITheme.GOLD))
	_list = VBoxContainer.new()
	_list.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_lobby_panel.add_child(_list)
	if NetMan.is_host:
		var start_b := UITheme.make_button("ابدأ المباراة", true, 90)
		start_b.pressed.connect(func():
			var cfg := {"map": "city", "mode": "tdm", "bots": 4, "diff": "pro", "target": 20, "stage_id": 0, "net": true}
			NetMan.host_start_match(cfg))
		_lobby_panel.add_child(host_row(start_b))
	# إشارات الشبكة
	NetMan.host_found.connect(_on_host_found)
	NetMan.lobby_updated.connect(_refresh_lobby)
	NetMan.match_started.connect(func(cfg): start_net_match.emit(cfg))
	NetMan.connection_failed.connect(func(r): _status.text = "فشل: " + r)
	NetMan.ping_updated.connect(func(ping, loss):
		_ping_label.text = "الحالة: متصل · زمن الاستجابة %dms · فقد الحزم %.1f%%" % [ping, loss])
	NetMan.local_name = GameState.player_name

func host_row(b: Button) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(b)
	return h

func _on_host() -> void:
	var err := NetMan.host_game()
	if err == OK:
		_status.text = "أنت المضيف — الأصدقاء على نفس الشبكة سيرونك تلقائيًا"
		_show_lobby()
	else:
		_status.text = "تعذر الاستضافة (المنفذ مشغول؟)"

func _on_search() -> void:
	_status.text = "يبحث عن مضيفين على الشبكة..."
	for c in _hosts.get_children():
		c.queue_free()
	NetMan.start_discovery()

func _on_host_found(ip: String, info: Dictionary) -> void:
	for c in _hosts.get_children():
		if c.get_meta("ip", "") == ip:
			return
	var b := UITheme.make_button("انضم إلى %s (%d/%d لاعبين)" % [info.get("name", ip), info.get("players", 1), info.get("max", 8)], false, 70)
	b.set_meta("ip", ip)
	b.pressed.connect(func(): _join(ip))
	_hosts.add_child(b)

func _join(ip: String) -> void:
	if ip.is_empty():
		_status.text = "أدخل عنوان IP"
		return
	_status.text = "جارٍ الاتصال بـ " + ip + "..."
	var err := NetMan.join_game(ip)
	if err == OK:
		_show_lobby()
	else:
		_status.text = "تعذر الاتصال"

func _show_lobby() -> void:
	_in_lobby = true
	_join_panel.visible = false
	_lobby_panel.visible = true
	NetMan.stop_discovery()

func _refresh_lobby(players: Array) -> void:
	if not _in_lobby:
		_show_lobby()
	for c in _list.get_children():
		c.queue_free()
	for p in players:
		var tag := " (مضيف)" if p.id == 1 else ""
		var team_icon := "🔵" if p.team == "alpha" else "🟠"
		_list.add_child(UITheme.make_label(team_icon + " " + p.name + tag, 30, UITheme.TEXT))
	_status.text = "اللاعبون: %d / 8" % players.size()
