class_name Panels
extends RefCounted
## شاشات: الشخصية / المتجر / الإحصائيات / المهام / العتاد / الردهة / النتائج.

static func make_screen(title: String) -> Dictionary:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(UITheme.full_screen_bg())
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vb.add_theme_constant_override("separation", 16)
	root.add_child(vb)
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	vb.add_child(top)
	var back_b := UITheme.make_button("» رجوع", false, 70)
	back_b.custom_minimum_size = Vector2(160, 70)
	top.add_child(back_b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UITheme.make_label(title, 52, UITheme.GOLD))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp2)
	var body := VBoxContainer.new()
	body.layout_direction = Control.LAYOUT_DIRECTION_RTL
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)
	return {"root": root, "back": back_b, "body": body}

static func build_character(body: VBoxContainer) -> void:
	var l1 := UITheme.make_label("المستوى %d" % GameState.level, 40, UITheme.TEXT)
	body.add_child(l1)
	body.add_child(UITheme.make_label("الاسم: %s (غيّره من القائمة الرئيسية)" % GameState.player_name, 30, UITheme.TEXT_DIM))
	body.add_child(UITheme.make_label("الخبرة: %d / %d" % [GameState.xp, GameState.xp_needed(GameState.level)], 30, UITheme.TEXT_DIM))
	body.add_child(UITheme.make_label("الفريق: ألفا — شارة زرقاء", 30, UITheme.TEXT_DIM))
	var soldier_note := UITheme.make_label("المظهر: جندي صحراوي واقعي (مجسم مولّد بجودة عالية)", 28, UITheme.TEXT_DIM)
	body.add_child(soldier_note)

static func build_shop(body: VBoxContainer) -> void:
	body.add_child(UITheme.make_label("تُشترى الأسلحة بالذهب المكتسب من اللعب فقط — بلا شراء حقيقي وبلا إعلانات.", 26, UITheme.TEXT_DIM))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.layout_direction = Control.LAYOUT_DIRECTION_RTL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	body.add_child(grid)
	for id in WeaponDB.all_ids():
		var w: Dictionary = WeaponDB.WEAPONS[id]
		var owned: bool = GameState.owned_items.has(id)
		var price: int = w.price_gold
		var b := UITheme.make_button("", false, 120)
		b.custom_minimum_size = Vector2(460, 120)
		b.text = "%s\nضرر %d · مخزن %d · %s" % [w.name, w.damage, w.mag, ("مملوك ✓" if owned else ("🪙 %d" % price if price > 0 else "مجاني"))]
		b.disabled = owned
		b.pressed.connect(func():
			if GameState.gold >= price:
				GameState.add_gold(-price)
				GameState.owned_items.append(id)
				GameState.save_game()
				AudioMan.play_ui("buy")
				b.text = "%s\nمملوك ✓" % w.name
				b.disabled = true
			else:
				AudioMan.play_ui("error"))
		grid.add_child(b)

static func build_stats(body: VBoxContainer) -> void:
	var rows := [
		["المباريات", str(GameState.matches)],
		["الانتصارات", str(GameState.wins)],
		["نسبة الفوز", "%.0f%%" % GameState.win_rate()],
		["الإقصاءات", str(GameState.kills_total)],
		["الوفيات", str(GameState.deaths_total)],
		["نسبة الق/م", "%.2f" % GameState.kd_ratio()],
		["المراحل المفتوحة", str(GameState.stage_unlocked)],
	]
	for r in rows:
		var h := HBoxContainer.new()
		h.layout_direction = Control.LAYOUT_DIRECTION_RTL
		h.add_theme_constant_override("h_separation", 30)
		h.add_child(UITheme.make_label(r[0], 32, UITheme.TEXT))
		h.add_child(UITheme.make_label(r[1], 32, UITheme.GOLD))
		body.add_child(h)

static func build_missions(body: VBoxContainer) -> void:
	var missions := [
		["أول دم", "احصل على أول إقصاء", GameState.kills_total >= 1],
		["صياد", "10 إقصاءات إجمالية", GameState.kills_total >= 10],
		["محارب", "50 إقصاءة إجمالية", GameState.kills_total >= 50],
		["أسطورة", "200 إقصاءة إجمالية", GameState.kills_total >= 200],
		["المنتصر", "اربح أول مباراة", GameState.wins >= 1],
		["كاسر الحصار", "أكمل المرحلة 10", GameState.stage_stars.get(10, 0) > 0],
	]
	for m in missions:
		var done: bool = m[2]
		var l := UITheme.make_label(("✅ " if done else "⬜ ") + m[0] + " — " + m[1], 30, UITheme.GREEN if done else UITheme.TEXT)
		body.add_child(l)

static func build_gear(body: VBoxContainer) -> void:
	body.add_child(UITheme.make_label("اختر سلاحين للمباراة (أساسي + ثانوي)", 28, UITheme.TEXT_DIM))
	for id in WeaponDB.all_ids():
		if not GameState.owned_items.has(id):
			continue
		var w: Dictionary = WeaponDB.WEAPONS[id]
		var equipped: bool = GameState.equipped_weapons.has(id)
		var b := UITheme.make_button(("%s — %s" % [w.name, "مُجهَّز ✓" if equipped else "تجهيز"]), equipped, 76)
		b.pressed.connect(func():
			if GameState.equipped_weapons.has(id):
				if GameState.equipped_weapons.size() > 1:
					GameState.equipped_weapons.erase(id)
			else:
				if GameState.equipped_weapons.size() >= 2:
					GameState.equipped_weapons.remove_at(0)
				GameState.equipped_weapons.append(id)
			GameState.save_game()
			b.text = "%s — %s" % [w.name, "مُجهَّز ✓" if GameState.equipped_weapons.has(id) else "تجهيز"])
		body.add_child(b)
