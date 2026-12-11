# ARCHITECTURE — حصار العاصفة

## المكدس
- **Godot 4.3**، GDScript، عارض Mobile، صوت 44.1kHz.
- Android arm64 عبر قوالب تصدير Godot الرسمية (IL2CPP غير منطبق — خاص بـ Unity؛ انظر DECISIONS.md).

## الوحدات
```
autoload/
  game_state.gd    حالة اللاعب/الاقتصاد/الإعدادات + حفظ JSON في user://
  audio_manager.gd مدير صوت مركزي (انظر AUDIO_REPORT.md)
  net_manager.gd   ENet LAN + اكتشاف UDP + ردهة + ping
game/
  game.gd          مدير المباراة: أنماط، نتائج، ظهور آمن، مراحل، مزامنة
  player.gd        CharacterBody3D: حركة/كاميرا/أسلحة/صحة (يُبنى برمجيًا)
  bot.gd           NavMesh + حالات AI + رؤية Raycast
  remote_player.gd دمية لاعب بعيد باستيفاء حركة
  map_builder.gd   توليد الخرائط الثلاث + سماء/إضاءة + NavMesh يدوي الخَبز
  weapon_db.gd     بيانات الأسلحة الخمسة
  grenade.gd       قنبلة بفتيل وضرر نطاقي مع فحص خط نظر
  fx.gd            مؤثرات (فوهة/انفجار/شرارات/decals) + بناء مجسمات
ui/
  theme.gd         هوية بصرية + خط Cairo RTL
  main_menu.gd     قائمة رئيسية بمشهد 3D حي للشخصية (SubViewport)
  play_menu.gd     أنماط/خرائط/مراحل
  settings_menu.gd عام/رسومات/صوت/أزرار/حساسية
  touch_controls.gd عصا عائمة + 12 زرًا + محرر تخطيط + تحقق آلي
  hud.gd           HUD + خريطة مصغرة (Canvas) + خريطة تكتيكية
  lobby_menu.gd    استضافة/انضمام/ردهة/ping
  panels.gd        شخصية/متجر/إحصائيات/مهام/عتاد
main.gd            المنسّق: شاشات، مباريات، إيقاف، محرر تخطيط، شرح أول تشغيل
```

## تدفق المباراة
`Main._start_match` → `Game.setup(config)` → (deferred) `MapBuilder.build` → إشارة `build_finished` → ظهور اللاعب/الروبوتات عبر `_safe_spawn` (أبعد نقطة عن الأعداء وغير مشغولة بزميل + إزاحة عشوائية) → حلقة المباراة → `match_ended` → شاشة نتائج → حفظ.

## NavMesh
يُبنى يدويًا: تُجمع مثلثات كل المجسمات في `NavigationMeshSourceGeometryData3D` ثم `NavigationMeshGenerator.bake_from_source_geometry_data` (حتمي، يعمل بلا عارض). الروبوتات تنتظر `map_get_iteration_id != 0`.

## الشبكة
- مضيف = خادم مرجعي (ENet UDP منفذ 34071)، اكتشاف broadcast على 34072 بإشعار JSON كل ثانية، انضمام يدوي بـ IP احتياطي.
- اللاعبون يرسلون مواقعهم (20Hz unreliable)، المضيف يدير الروبوتات والنتيجة.
- أذونات أندرويد: INTERNET, ACCESS_NETWORK_STATE, CHANGE_WIFI_MULTICAST_STATE, VIBRATE.

## الأداء (مستهدف 30-60fps متوسط)
- عارض Mobile، خامات 512px، مباني BoxMesh مشتركة، ظلال Parallel 2/4 splits حسب الجودة.
- مستويات جودة 0-3: منخفض (بلا ظلال ناعمة) → فائق (SSAO/Glow/ضباب حجمي/SSIL).
- حد أصوات 32 قناة، decals تختفي بعد 25ث، جسيمات قصيرة العمر.

## البناء (CI)
GitHub Actions: توليد الأصول (python3 numpy/pillow) → تجميع GLB من أجزاء base64 → Godot headless + قوالب → Android SDK → export-debug → Artifact.

## الاختبار الآلي
`scenes/SimTest.tscn` (headless): مباراة 180ث بـ12 روبوتًا + لاعب عشوائي — يطبع النتيجة والإحصاءات الصوتية. TouchControls.validate_layout() يفحص التداخل/الخروج عن الشاشة.
