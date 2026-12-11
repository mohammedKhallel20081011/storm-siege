class_name Fx
extends RefCounted
## مؤثرات: فوهة، ارتطامات + decals، انفجارات، دخان، غبار، بناء مجسمات الأسلحة.

static var _tex_cache := {}

static func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var p := "res://assets/textures/" + name + "_albedo.png"
		if ResourceLoader.exists(p):
			_tex_cache[name] = load(p)
	return _tex_cache.get(name)

static func material_pbr(tex_name: String, uv_scale := 1.0, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t := _tex(tex_name)
	if t:
		m.albedo_texture = t
		m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rough
	return m

static func muzzle_flash(muzzle: Marker3D) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.35)
	l.light_energy = 6.0
	l.omni_range = 6.0
	muzzle.add_child(l)
	var flash := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.8, 0.3, 0.9)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = fm
	flash.rotation.z = randf() * TAU
	muzzle.add_child(flash)
	var tw := muzzle.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.07)
	tw.parallel().tween_property(flash, "scale", Vector3(0.2, 0.2, 0.2), 0.07)
	tw.tween_callback(func():
		l.queue_free()
		flash.queue_free())

static func spawn_impact(pos: Vector3, normal: Vector3, material: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.current_scene:
		return
	var root := tree.current_scene
	# شرارات
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.35
	p.one_shot = true
	p.explosiveness = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = normal
	pm.spread = 30.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.02
	pm.scale_max = 0.05
	pm.color = Color(1.0, 0.8, 0.4) if material == "metal" else Color(0.6, 0.55, 0.45)
	p.process_material = pm
	p.draw_pass_1 = _spark_mesh()
	root.add_child(p)
	p.global_position = pos + normal * 0.02
	p.emitting = true
	tree.create_timer(1.0).timeout.connect(p.queue_free)
	# decal
	var d := Decal.new()
	d.size = Vector3(0.25, 0.25, 0.1)
	d.texture_albedo = _make_hole_texture()
	root.add_child(d)
	d.global_position = pos + normal * 0.01
	d.global_transform.basis = _basis_from_normal(normal)
	tree.create_timer(25.0).timeout.connect(d.queue_free)

static var _hole_tex: ImageTexture = null
static func _make_hole_texture() -> ImageTexture:
	if _hole_tex:
		return _hole_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dist := Vector2(x - 32, y - 32).length() / 32.0
			var a := clampf(1.0 - dist * (1.2 + randf() * 0.4), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.05, 0.05, 0.05, a))
	_hole_tex = ImageTexture.create_from_image(img)
	return _hole_tex

static func _basis_from_normal(n: Vector3) -> Basis:
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	var f := -n
	var r := up.cross(f).normalized()
	var u := f.cross(r)
	return Basis(r, u, f)

static func _spark_mesh() -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.02, 0.02, 0.02)
	return m

static func spawn_explosion(pos: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if not tree or not tree.current_scene:
		return
	var root := tree.current_scene
	# ضوء الانفجار
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 40.0
	l.omni_range = 18.0
	root.add_child(l)
	l.global_position = pos + Vector3.UP
	# كرة نار
	var fire := GPUParticles3D.new()
	fire.amount = 60
	fire.lifetime = 0.7
	fire.one_shot = true
	fire.explosiveness = 0.95
	var fm := ParticleProcessMaterial.new()
	fm.direction = Vector3.UP
	fm.spread = 180.0
	fm.initial_velocity_min = 4.0
	fm.initial_velocity_max = 11.0
	fm.gravity = Vector3(0, -3, 0)
	fm.scale_min = 0.3
	fm.scale_max = 0.9
	fm.color = Color(1.0, 0.55, 0.15)
	fire.process_material = fm
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	fire.draw_pass_1 = ball
	root.add_child(fire)
	fire.global_position = pos
	fire.emitting = true
	# دخان
	var smoke := GPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 2.5
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	var sm := ParticleProcessMaterial.new()
	sm.direction = Vector3.UP
	sm.spread = 60.0
	sm.initial_velocity_min = 2.0
	sm.initial_velocity_max = 5.0
	sm.gravity = Vector3(0, 2.5, 0)
	sm.scale_min = 0.8
	sm.scale_max = 2.2
	sm.color = Color(0.25, 0.23, 0.2, 0.7)
	smoke.process_material = sm
	smoke.draw_pass_1 = ball
	root.add_child(smoke)
	smoke.global_position = pos
	smoke.emitting = true
	# حطام
	var debris := GPUParticles3D.new()
	debris.amount = 30
	debris.lifetime = 1.2
	debris.one_shot = true
	debris.explosiveness = 1.0
	var dm := ParticleProcessMaterial.new()
	dm.direction = Vector3.UP
	dm.spread = 90.0
	dm.initial_velocity_min = 6.0
	dm.initial_velocity_max = 15.0
	dm.gravity = Vector3(0, -18, 0)
	dm.scale_min = 0.05
	dm.scale_max = 0.15
	dm.color = Color(0.3, 0.27, 0.22)
	debris.process_material = dm
	debris.draw_pass_1 = _spark_mesh()
	root.add_child(debris)
	debris.global_position = pos
	debris.emitting = true
	var tw := tree.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.4)
	tree.create_timer(3.5).timeout.connect(func():
		l.queue_free(); fire.queue_free(); smoke.queue_free(); debris.queue_free())

## نموذج سلاح إجرائي مفصل (سبطانة، مخزن، كعب، منظار).
static func build_weapon_mesh(id: String) -> Node3D:
	var root := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.13, 0.13, 0.14)
	dark.metallic = 0.75
	dark.roughness = 0.35
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.23, 0.19, 0.13)
	grip_mat.roughness = 0.8
	var add := func(mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = pos
		mi.rotation = rot
		mi.material_override = mat
		root.add_child(mi)
		return mi
	var box := func(s: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = s
		return b
	var cyl := func(r: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = h
		return c
	match id:
		"sniper":
			add.call(box.call(Vector3(0.07, 0.1, 0.75)), Vector3(0, 0, -0.35), dark)
			add.call(cyl.call(0.022, 0.7), Vector3(0, 0.03, -0.95), dark, Vector3(PI / 2, 0, 0))
			add.call(cyl.call(0.035, 0.22), Vector3(0, 0.09, -0.4), dark, Vector3(PI / 2, 0, 0))  # منظار
			add.call(box.call(Vector3(0.06, 0.16, 0.22)), Vector3(0, -0.09, -0.15), grip_mat, Vector3(0.25, 0, 0))
			add.call(box.call(Vector3(0.06, 0.12, 0.3)), Vector3(0, -0.02, 0.12), grip_mat)
		"shotgun":
			add.call(box.call(Vector3(0.08, 0.11, 0.55)), Vector3(0, 0, -0.28), dark)
			add.call(cyl.call(0.028, 0.55), Vector3(0, 0.01, -0.72), dark, Vector3(PI / 2, 0, 0))
			add.call(cyl.call(0.024, 0.5), Vector3(0, -0.05, -0.7), dark, Vector3(PI / 2, 0, 0))
			add.call(box.call(Vector3(0.07, 0.13, 0.25)), Vector3(0, -0.05, 0.1), grip_mat, Vector3(0.3, 0, 0))
		"pistol":
			add.call(box.call(Vector3(0.05, 0.08, 0.28)), Vector3(0, 0.02, -0.12), dark)
			add.call(box.call(Vector3(0.045, 0.16, 0.07)), Vector3(0, -0.08, 0.02), grip_mat, Vector3(0.2, 0, 0))
		"smg":
			add.call(box.call(Vector3(0.06, 0.1, 0.42)), Vector3(0, 0, -0.2), dark)
			add.call(cyl.call(0.02, 0.25), Vector3(0, 0.02, -0.55), dark, Vector3(PI / 2, 0, 0))
			add.call(box.call(Vector3(0.04, 0.2, 0.06)), Vector3(0, -0.14, -0.18), dark)
			add.call(box.call(Vector3(0.05, 0.13, 0.07)), Vector3(0, -0.09, 0.03), grip_mat, Vector3(0.2, 0, 0))
		_:  # rifle
			add.call(box.call(Vector3(0.07, 0.11, 0.6)), Vector3(0, 0, -0.3), dark)
			add.call(cyl.call(0.02, 0.4), Vector3(0, 0.02, -0.78), dark, Vector3(PI / 2, 0, 0))
			add.call(box.call(Vector3(0.05, 0.22, 0.08)), Vector3(0, -0.15, -0.25), dark, Vector3(0.15, 0, 0))  # مخزن
			add.call(box.call(Vector3(0.05, 0.13, 0.08)), Vector3(0, -0.09, 0.02), grip_mat, Vector3(0.2, 0, 0))
			add.call(box.call(Vector3(0.05, 0.1, 0.22)), Vector3(0, -0.01, 0.22), grip_mat)
			add.call(cyl.call(0.012, 0.09), Vector3(0, 0.08, -0.5), dark, Vector3(PI / 2, 0, 0))  # مُقدمة
	return root

## مجسم جندي: يستخدم GLB المولّد إن وُجد، وإلا جسم إجرائي محترم مع شارة فريق.
static func build_soldier_mesh(team: String) -> Node3D:
	var root := Node3D.new()
	var glb_path := "res://assets/models/soldier_desert.glb"
	if ResourceLoader.exists(glb_path):
		var packed: PackedScene = load(glb_path)
		var inst := packed.instantiate()
		root.add_child(inst)
	else:
		# جندي إجرائي بسيط كبديل مؤقت (يوثَّق في KNOWN_ISSUES)
		var camo := material_pbr("camo", 1.0)
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(0.76, 0.6, 0.48)
		var parts := [
			[Vector3(0, 1.35, 0), Vector3(0.42, 0.55, 0.26), camo],   # صدر
			[Vector3(0, 0.95, 0), Vector3(0.36, 0.3, 0.24), camo],    # حوض
			[Vector3(-0.13, 0.45, 0), Vector3(0.16, 0.85, 0.18), camo],
			[Vector3(0.13, 0.45, 0), Vector3(0.16, 0.85, 0.18), camo],
			[Vector3(-0.31, 1.35, 0), Vector3(0.13, 0.7, 0.15), camo],
			[Vector3(0.31, 1.35, 0), Vector3(0.13, 0.7, 0.15), camo],
			[Vector3(0, 1.78, 0), Vector3(0.2, 0.24, 0.22), skin],    # رأس
			[Vector3(0, 1.93, 0), Vector3(0.24, 0.12, 0.26), camo],   # خوذة
		]
		for p in parts:
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = p[1]
			mi.mesh = b
			mi.position = p[0]
			mi.material_override = p[2]
			root.add_child(mi)
	# شارة الفريق (تمييز تكتيكي لا تلوين كامل)
	var badge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.08, 0.02)
	badge.mesh = bm
	var badge_mat := StandardMaterial3D.new()
	badge_mat.albedo_color = Color(0.2, 0.5, 1.0) if team == "alpha" else Color(1.0, 0.35, 0.15)
	badge_mat.emission_enabled = true
	badge_mat.emission = badge_mat.albedo_color
	badge_mat.emission_energy_multiplier = 0.6
	badge.material_override = badge_mat
	badge.position = Vector3(0, 1.45, -0.15)
	root.add_child(badge)
	return root
