# ASSETS_LIST — جرد الأصول

## مجسمات 3D
| الملف | الوصف | المصدر |
|---|---|---|
| assets/models/soldier_desert.glb | جندي صحراوي واقعي كامل (T-pose، ~15 ألف وجه، خامة PBR) | Tripo API |
| assets_packed/soldier_glb.part_* | نفس المجسم كأجزاء base64 لإعادة التجميع في CI | — |

## خطوط
| الملف | الوصف |
|---|---|
| assets/fonts/Cairo.ttf | خط Cairo متغير الأوزان (عربي كامل) — OFL |

## خامات (512px، قابلة للتبليط، مولّدة CC0)
sand_albedo · stone_blocks_albedo · plaster_albedo · concrete_albedo · metal_albedo · wood_albedo · grass_albedo · camo_albedo · rock_albedo

## أصوات (WAV 44.1kHz — 71 ملفًا)
- **weapons/** rifle_1-4, smg_1-3, sniper_1-2, pistol_1-3, shotgun_1-2, distant_1-3, reload_rifle, reload_pistol, dry_fire, grenade_bounce
- **impacts/** stone_1-3, metal_1-3, wood_1-3, flesh_1-3, sand_1-3, hitmarker
- **footsteps/** sand/stone/wood/metal/grass ×4
- **voices/** pain_1-3, death_1-2
- **explosions/** explosion_1-3
- **ambience/** desert_wind, island_waves, castle_wind (loops)
- **music/** menu_theme, combat_theme (loops)
- **ui/** click, hover, buy, error

## مولّدات
| الملف | الوظيفة |
|---|---|
| tools/make_audio.py | توليد كل الأصوات |
| tools/make_textures.py | توليد كل الخامات |
| tools/sim_match.gd / tools/sim_test.gd | محاكاة اختبار آلي |
