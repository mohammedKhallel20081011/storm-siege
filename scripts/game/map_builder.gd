class_name MapBuilder
extends Node3D
## باني الخرائط الثلاث: المدينة المهجورة، القلعة الحديدية، الجزيرة الاستوائية.
## كل عنصر له تصادم صحيح وسطح صوتي وحدود خريطة غير مرئية.

signal build_finished(spawns_alpha: Array, spawns_bravo: Array, points: Dictionary)

const SURFACE := "surface"

var map_id := "city"
var rng := RandomNumberGenerator.new()
var nav_region: NavigationRegion3D
var spawn_markers := {"alpha": [], "bravo": []}
var capture_points := {}

func build(id: String) -> void:
	map_id = id
	rng.seed = hash(id) & 0x7fffffff
	match id:
		"city": _build_city()
		"castle": _build_castle()
		"island": _build_island()
	_build_bounds()
	_setup_sky()
	_setup_nav()
	build_finished.emit(spawn_markers.alpha, spawn_markers.bravo, capture_points)

# ---------- مكونات ----------
func _box(parent: Node, pos: Vector3, size: Vector3, mat_name: String, surface := "stone", uv := 0.5) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta(SURFACE, surface)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Fx.material_pbr(mat_name, uv)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)
	return body

func _cyl(parent: Node, pos: Vector3, r: float, h: float, mat_name: String, surface := "stone") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta(SURFACE, surface)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.92
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = Fx.material_pbr(mat_name, 1.0)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)
	return body

func _ground(size: float, mat_name: String, surface: String, uv := 0.08) -> void:
	_box(self, Vector3(0, -0.5, 0), Vector3(size, 1.0, size), mat_name, surface, uv)

# ---------- المدينة المهجورة ----------
func _build_city() -> void:
	_ground(220.0, "sand", "sand")
	# شارعان متقاطعان + مبانٍ مدمرة على الجانبين
	for gx in range(-4, 5):
		for gz in range(-4, 5):
			if gx == 0 or gz == 0:
				continue  # الشوارع
			var cx := gx * 22.0
			var cz := gz * 22.0
			_ruined_block(Vector3(cx, 0, cz))
	# حاويات وأكياس رمل في الشوارع
	for i in 14:
		var p := Vector3(rng.randf_range(-95, 95), 0, rng.randf_range(-95, 95))
		if absf(p.x) < 6 or absf(p.z) < 6:
			if rng.randf() < 0.5:
				_container(p)
			else:
				_sandbags(p)
	# أنقاض
	for i in 20:
		var p := Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		_box(self, p + Vector3(0, 0.4, 0), Vector3(rng.randf_range(1, 3), rng.randf_range(0.5, 1.2), rng.randf_range(1, 3)), "concrete", "stone", 1.0)
	spawn_markers.alpha = _ring_spawns(Vector3(-80, 0, 0), 8)
	spawn_markers.bravo = _ring_spawns(Vector3(80, 0, 0), 8)
	capture_points = {"A": Vector3(0, 0, -44), "B": Vector3(0, 0, 0), "C": Vector3(0, 0, 44)}

func _ruined_block(base: Vector3) -> void:
	var w := rng.randf_range(10, 16)
	var d := rng.randf_range(10, 16)
	var floors := rng.randi_range(1, 3)
	var h := floors * 3.2
	var damaged := rng.randf() < 0.55
	# جدران مع فتحة باب في جدار واحد على الأقل
	var walls := [
		[Vector3(0, h / 2, -d / 2), Vector3(w, h, 0.4)],
		[Vector3(0, h / 2, d / 2), Vector3(w, h, 0.4)],
		[Vector3(-w / 2, h / 2, 0), Vector3(0.4, h, d)],
		[Vector3(w / 2, h / 2, 0), Vector3(0.4, h, d)],
	]
	var door_wall := rng.randi_range(0, 3)
	for i in 4:
		var pos: Vector3 = base + walls[i][0]
		var size: Vector3 = walls[i][1]
		if i == door_wall:
			# جدار بفتحة باب (جزأن + عتبة علوية)
			var horiz := size.x > size.z
			var seg := (w if horiz else d) / 2 - 1.0
			var off := (seg / 2 + 1.0)
			if horiz:
				_box(self, Vector3(pos.x - off, pos.y, pos.z), Vector3(seg, size.y, size.z), "plaster", "stone", 0.4)
				_box(self, Vector3(pos.x + off, pos.y, pos.z), Vector3(seg, size.y, size.z), "plaster", "stone", 0.4)
				_box(self, Vector3(pos.x, h - 0.5, pos.z), Vector3(2.0, 1.0, size.z), "plaster", "stone", 0.4)
			else:
				_box(self, Vector3(pos.x, pos.y, pos.z - off), Vector3(size.x, size.y, seg), "plaster", "stone", 0.4)
				_box(self, Vector3(pos.x, pos.y, pos.z + off), Vector3(size.x, size.y, seg), "plaster", "stone", 0.4)
				_box(self, Vector3(pos.x, h - 0.5, pos.z), Vector3(size.x, 1.0, 2.0), "plaster", "stone", 0.4)
		elif damaged and i == (door_wall + 1) % 4:
			# جدار نصف مدمر
			_box(self, pos - Vector3(0, size.y * 0.3, 0), Vector3(size.x, size.y * 0.4, size.z), "plaster", "stone", 0.4)
		else:
			_box(self, pos, size, "plaster", "stone", 0.4)
	# سقف (أرضية علوية) إن كان أكثر من طابق
	if floors > 1:
		_box(self, base + Vector3(0, 3.2, 0), Vector3(w, 0.3, d), "concrete", "stone", 0.3)

func _container(p: Vector3) -> void:
	_box(self, p + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 6.0), "metal", "metal", 0.6)

func _sandbags(p: Vector3) -> void:
	for row in 3:
		for i in 3 - row % 2:
			_box(self, p + Vector3(i * 0.7 - 0.7, 0.25 + row * 0.45, 0), Vector3(0.65, 0.45, 0.5), "camo", "sand", 1.0)

# ---------- القلعة الحديدية ----------
func _build_castle() -> void:
	_ground(240.0, "rock", "stone", 0.05)
	var W := 60.0
	var wall_h := 9.0
	var wall_t := 3.0
	# أسوار
	_box(self, Vector3(0, wall_h / 2, -W / 2), Vector3(W, wall_h, wall_t), "stone_blocks", "stone", 0.35)
	_box(self, Vector3(0, wall_h / 2, W / 2), Vector3(W, wall_h, wall_t), "stone_blocks", "stone", 0.35)
	_box(self, Vector3(-W / 2, wall_h / 2, 0), Vector3(wall_t, wall_h, W), "stone_blocks", "stone", 0.35)
	# الجدار الشرقي مع بوابة مقوسة
	_box(self, Vector3(W / 2, wall_h / 2, -W / 4 - 4), Vector3(wall_t, wall_h, W / 2 - 8), "stone_blocks", "stone", 0.35)
	_box(self, Vector3(W / 2, wall_h / 2, W / 4 + 4), Vector3(wall_t, wall_h, W / 2 - 8), "stone_blocks", "stone", 0.35)
	_box(self, Vector3(W / 2, wall_h - 1.0, 0), Vector3(wall_t, 2.0, 8.0), "stone_blocks", "stone", 0.35)
	# أبراج زاوية
	for c in [Vector3(-W / 2, 0, -W / 2), Vector3(W / 2, 0, -W / 2), Vector3(-W / 2, 0, W / 2), Vector3(W / 2, 0, W / 2)]:
		_cyl(self, c + Vector3(0, 7, 0), 5.0, 14.0, "stone_blocks", "stone")
		_cyl(self, c + Vector3(0, 14.5, 0), 5.8, 1.0, "stone_blocks", "stone")
	# برجان حول البوابة
	_cyl(self, Vector3(W / 2, 6, -7), 3.5, 12, "stone_blocks", "stone")
	_cyl(self, Vector3(W / 2, 6, 7), 3.5, 12, "stone_blocks", "stone")
	# مبانٍ داخلية
	_ruined_block(Vector3(-18, 0, -14))
	_ruined_block(Vector3(14, 0, 16))
	_ruined_block(Vector3(-16, 0, 18))
	# برج مركزي
	_cyl(self, Vector3(0, 8, 0), 6.0, 16, "stone_blocks", "stone")
	# جسر خشبي فوق الخندق خارج البوابة
	_box(self, Vector3(W / 2 + 8, 0.2, 0), Vector3(14, 0.4, 5), "wood", "wood", 0.5)
	# أكياس رمل ودفاعات
	for i in 10:
		_sandbags(Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-25, 25)))
	spawn_markers.alpha = _ring_spawns(Vector3(W / 2 + 25, 0, 0), 8)
	spawn_markers.bravo = _ring_spawns(Vector3(0, 0, 15), 8)
	capture_points = {"A": Vector3(-18, 0, -14), "B": Vector3(0, 0, 8), "C": Vector3(14, 0, 16)}

# ---------- الجزيرة الاستوائية ----------
func _build_island() -> void:
	_ground(240.0, "grass", "grass", 0.06)
	# شاطئ رملي حول المركز
	_box(self, Vector3(0, -0.2, 0), Vector3(90, 0.6, 90), "sand", "sand", 0.1)
	# تلال
	for i in 6:
		var a := rng.randf_range(0, TAU)
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(35, 80)
		_cyl(self, p + Vector3(0, 2, 0), rng.randf_range(8, 15), rng.randf_range(3, 7), "rock", "stone")
	# نخيل (جذع + سعف)
	for i in 26:
		var a := rng.randf_range(0, TAU)
		var r := rng.randf_range(15, 95)
		_palm(Vector3(cos(a) * r, 0, sin(a) * r))
	# قرية
	for i in range(3):
		var p := Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
		_hut(p)
	for i in 8:
		_sandbags(Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)))
	spawn_markers.alpha = _ring_spawns(Vector3(-60, 0, -60), 8)
	spawn_markers.bravo = _ring_spawns(Vector3(60, 0, 60), 8)
	capture_points = {"A": Vector3(-25, 0, 25), "B": Vector3(0, 0, 0), "C": Vector3(25, 0, -25)}

func _palm(p: Vector3) -> void:
	var h := rng.randf_range(5, 8)
	var trunk := _cyl(self, p + Vector3(0, h / 2, 0), 0.22, h, "wood", "wood")
	trunk.rotation.z = rng.randf_range(-0.08, 0.08)
	for i in 6:
		var leaf := MeshInstance3D.new()
		var lm := PrismMesh.new()
		lm.size = Vector3(2.8, 0.1, 0.7)
		leaf.mesh = lm
		var mat := Fx.material_pbr("grass", 1.0)
		mat.albedo_color = Color(0.25, 0.5, 0.2)
		leaf.material_override = mat
		leaf.position = p + Vector3(0, h, 0)
		leaf.rotation.y = i * TAU / 6
		leaf.rotation.z = 0.4
		leaf.translate_object_local(Vector3(1.3, 0.4, 0))
		add_child(leaf)

func _hut(p: Vector3) -> void:
	_box(self, p + Vector3(0, 1.4, 0), Vector3(5, 2.8, 4), "wood", "wood", 0.6)
	var roof := MeshInstance3D.new()
	var rm := PrismMesh.new()
	rm.size = Vector3(6.0, 1.6, 5.0)
	roof.mesh = rm
	roof.material_override = Fx.material_pbr("camo", 0.8)
	roof.position = p + Vector3(0, 3.6, 0)
	add_child(roof)

# ---------- مشترك ----------
func _ring_spawns(center: Vector3, n: int) -> Array:
	var out := []
	for i in n:
		var a := i * TAU / n
		out.append(center + Vector3(cos(a) * 4.0, 1.2, sin(a) * 4.0))
	return out

func _build_bounds() -> void:
	var H := 60.0
	var S := 130.0
	var mat_wall := Fx.material_pbr("concrete", 1.0)
	mat_wall.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_wall.albedo_color = Color(0, 0, 0, 0)
	for d in [Vector3(0, 0, -S), Vector3(0, 0, S)]:
		var b := _box(self, d + Vector3(0, H / 2, 0), Vector3(S * 2.2, H, 1), "concrete", "stone")
		b.get_child(0).visible = false
	for d in [Vector3(-S, 0, 0), Vector3(S, 0, 0)]:
		var b := _box(self, d + Vector3(0, H / 2, 0), Vector3(1, H, S * 2.2), "concrete", "stone")
		b.get_child(0).visible = false

func _setup_sky() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	match map_id:
		"city":
			psm.sky_top_color = Color(0.45, 0.55, 0.68)
			psm.sky_horizon_color = Color(0.85, 0.75, 0.6)
			psm.ground_bottom_color = Color(0.4, 0.33, 0.25)
			psm.ground_horizon_color = Color(0.8, 0.7, 0.55)
			psm.sun_angle_max = 30.0
		"castle":
			psm.sky_top_color = Color(0.3, 0.4, 0.6)
			psm.sky_horizon_color = Color(0.75, 0.7, 0.62)
			psm.ground_bottom_color = Color(0.35, 0.3, 0.26)
			psm.ground_horizon_color = Color(0.7, 0.65, 0.55)
		"island":
			psm.sky_top_color = Color(0.2, 0.5, 0.85)
			psm.sky_horizon_color = Color(0.75, 0.85, 0.9)
			psm.ground_bottom_color = Color(0.3, 0.4, 0.25)
			psm.ground_horizon_color = Color(0.85, 0.85, 0.7)
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	# جودة حسب الإعداد
	var q: int = GameState.settings.graphics
	if q >= 2:
		env.ssao_enabled = true
		env.glow_enabled = true
		env.glow_intensity = 0.35
	if q >= 3:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.015
		env.sdfgi_enabled = false  # الجوال: نستخدم الانعكاسات فقط
		env.ssil_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# شمس اتجاهية بظلال cascade
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	add_child(sun)
	# انعكاسات
	if q >= 2:
		var rp := ReflectionProbe.new()
		rp.position = Vector3(0, 3, 0)
		rp.size = Vector3(120, 40, 120)
		add_child(rp)

func _setup_nav() -> void:
	nav_region = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.8
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	# بناء هندسة المصدر يدويًا من كل المجسمات ثم الخَبز (حتمي، بلا اعتماد على العارض)
	var geom := NavigationMeshSourceGeometryData3D.new()
	_collect_nav_geometry(self, geom)
	NavigationMeshGenerator.bake_from_source_geometry_data(nm, geom)
	print("[MapBuilder] NavMesh baked for ", map_id, " polys=", nm.get_polygon_count())

func _collect_nav_geometry(node: Node, geom: NavigationMeshSourceGeometryData3D) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.visible and child.mesh:
			var arrays: Array = []
			if child.mesh is PrimitiveMesh:
				arrays = child.mesh.get_mesh_arrays()
			elif child.mesh is ArrayMesh and child.mesh.get_surface_count() > 0:
				arrays = child.mesh.surface_get_arrays(0)
			if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] != null:
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var faces := PackedVector3Array()
				faces.resize(idx.size())
				for i in idx.size():
					faces[i] = verts[idx[i]]
				geom.add_faces(faces, child.global_transform)
			elif arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] != null:
				geom.add_faces(arrays[Mesh.ARRAY_VERTEX], child.global_transform)
		_collect_nav_geometry(child, geom)
