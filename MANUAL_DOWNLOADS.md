# MANUAL_DOWNLOADS — تنزيلات يدوية اختيارية للترقية

كل ما تحتاجه اللعبة موجود في الحزمة. هذه ترقيات اختيارية لجودة أعلى لم نستطع تنزيلها من بيئة التنفيذ (حجب شبكي). بعد التنزيل ضع الملف في المجلد المذكور وستلتقطها اللعبة تلقائيًا أو بعد استيراد بسيط.

## 1) حركات Mixamo للجندي (ترقية مهمة)
- الموقع: https://www.mixamo.com (حساب Adobe مجاني)
- ارفع `assets/models/soldier_desert.glb` ثم نزّل الحركات بصيغة FBX/GLB: Idle, Walk, Run, Crouch Idle/Walk, Jump, Aim, Fire, Reload, Death.
- ضعها في `assets/anims/` ثم اربطها في `fx.gd/build_soldier_mesh` عبر AnimationPlayer.
- بديل: استخدم أي حزمة «Rifle Animset» مجانية بترخيص CC0.

## 2) أصوات احترافية (بديل عن المولّدة)
- Freesound (CC0 فقط): https://freesound.org — ابحث: gunshot, footstep sand, explosion.
- Sonniss GDC Game Audio Bundle (مجاني): https://sonniss.com/gameaudiogdc
- ضع الملفات في `assets/audio/<الفئة>/` بنفس الأسماء وستحل محل المولّدة (44.1kHz WAV).

## 3) خامات PBR عالية الدقة
- Poly Haven: https://polyhaven.com/textures (CC0)
- ambientCG: https://ambientcg.com (CC0)
- نزّل Albedo/Normal/Roughness بدقة 1-2K وضعها في `assets/textures/` بنفس أسماء الملفات الحالية (`sand_albedo.png` إلخ).

## 4) سماء HDRI
- Poly Haven HDRI (CC0): مثل «kloofendal» أو «industrial_sunset».
- ضع ملف `.hdr` في `assets/sky/` وحمّله في `map_builder.gd/_setup_sky` بدل ProceduralSkyMaterial.

## 5) خط بديل
- Tajawal: https://github.com/google/fonts/tree/main/ofl/tajawal → `assets/fonts/` ثم غيّر المسار في `ui/theme.gd`.
