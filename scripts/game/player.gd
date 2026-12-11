class_name Player
extends CharacterBody3D
## اللاعب — منظور أول/ثالث، حركة سلسة بتسارع، أسلحة، خطوات حسب السطح.

signal died(killer_name: String)
signal health_changed(hp: int, armor: int)
signal ammo_changed(mag: int, reserve: int)
signal weapon_changed(id: String)
signal hit_confirmed(killed: bool)
signal camera_shake(amount: float)

const WALK_SPEED := 4.2
const SPRINT_SPEED := 6.8
const CROUCH_SPEED := 2.2
const ACCEL := 22.0
const AIR_ACCEL := 4.0
const JUMP_VELOCITY := 6.4
const GRAVITY := 18.0
const STEP_RAY_LENGTH := 0.62

var team := "alpha"
var display_name := "لاعب"
var hp := 100
var armor := 100
var is_bot := false
var alive := true

var weapons: Array = []
var weapon_index := 0
var mag_ammo: Array = []
var reserve_ammo: Array = []
var reloading := false
var _reload_t := 0.0
var _fire_cooldown := 0.0
var aiming := false
var crouching := false
var sprinting := false
var third_person := false

# مدخلات مُغذاة من TouchControls أو لوحة المفاتيح
var input_move := Vector2.ZERO
var input_look := Vector2.ZERO
var want_fire := false
var want_jump := false
var grenades := 3

var _pitch := 0.0
var _step_timer := 0.0
var _bob_phase := 0.0
var _recoil := Vector2.ZERO
var _base_fov := 75.0
var game: Node = null

var head: Node3D
var cam: Camera3D
var muzzle: Marker3D
var mesh_root: Node3D
var collision: CollisionShape3D

func _init() -> void:
	# بناء العقد برمجيًا (اللاعب يُنشأ بـ Player.new())
	collision = CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	collision.shape = cap
	collision.position.y = 0.9
	add_child(collision)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.62
	add_child(head)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.current = true
	head.add_child(cam)
	muzzle = Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.28, -0.2, -0.8)
	cam.add_child(muzzle)
	mesh_root = Node3D.new()
	mesh_root.name = "MeshRoot"
	mesh_root.visible = false  # منظور أول افتراضيًا
	add_child(mesh_root)

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("players")
	_base_fov = GameState.settings.get("fov", 75.0)
	cam.fov = _base_fov
	equip_loadout(GameState.equipped_weapons)

func equip_loadout(ids: Array) -> void:
	weapons = ids.duplicate()
	mag_ammo.clear()
	reserve_ammo.clear()
	for id in weapons:
		var w: Dictionary = WeaponDB.get_weapon(id)
		mag_ammo.append(w.mag)
		reserve_ammo.append(w.reserve)
	weapon_index = 0
	_update_weapon_visual()
	weapon_changed.emit(current_weapon_id())
	ammo_changed.emit(current_mag(), current_reserve())

func current_weapon_id() -> String:
	if weapons.is_empty():
		return "rifle"
	return weapons[weapon_index]

func current_weapon() -> Dictionary:
	return WeaponDB.get_weapon(current_weapon_id())

func current_mag() -> int:
	return mag_ammo[weapon_index] if weapon_index < mag_ammo.size() else 0

func current_reserve() -> int:
	return reserve_ammo[weapon_index] if weapon_index < reserve_ammo.size() else 0

func switch_weapon() -> void:
	if weapons.size() < 2 or reloading:
		return
	weapon_index = (weapon_index + 1) % weapons.size()
	_fire_cooldown = max(_fire_cooldown, 0.35)
	_update_weapon_visual()
	AudioMan.play3d("reload_pistol", global_position, 0, 0.02, -8.0)
	weapon_changed.emit(current_weapon_id())
	ammo_changed.emit(current_mag(), current_reserve())

func _update_weapon_visual() -> void:
	var holder := cam.get_node_or_null("WeaponModel")
	if holder:
		holder.queue_free()
	var wm := Fx.build_weapon_mesh(current_weapon_id())
	wm.name = "WeaponModel"
	cam.add_child(wm)
	wm.position = Vector3(0.28, -0.24, -0.55)

func _physics_process(delta: float) -> void:
	if not alive:
		return
	_fire_cooldown = max(0.0, _fire_cooldown - delta)
	if reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_finish_reload()
	# نظرة
	var sens := _sensitivity()
	rotate_y(-input_look.x * sens * delta)
	_pitch = clampf(_pitch - input_look.y * sens * delta, -1.45, 1.45)
	head.rotation.x = _pitch + _recoil.y
	rotate_y(-_recoil.x)
	_recoil = _recoil.lerp(Vector2.ZERO, delta * 8.0)
	input_look = Vector2.ZERO

	# حركة
	var speed := CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting and not aiming else WALK_SPEED)
	if aiming:
		speed *= 0.55
	var dir := Vector3.ZERO
	if input_move.length() > 0.01:
		var f := -global_transform.basis.z
		var r := global_transform.basis.x
		dir = (r * input_move.x + f * -input_move.y)
		dir.y = 0
		dir = dir.normalized()
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	if is_on_floor():
		if want_jump:
			velocity.y = JUMP_VELOCITY
			want_jump = false
		elif velocity.y < 0.0:
			velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# خطوات
	var h_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and h_speed > 0.6:
		_step_timer -= delta * h_speed
		if _step_timer <= 0.0:
			_step_timer = 3.2
			_play_footstep()
		_bob_phase += delta * h_speed * 1.6
	# اهتزاز الكاميرا الخفيف للخطوات
	var bob := sin(_bob_phase) * 0.035 * clampf(h_speed / WALK_SPEED, 0.0, 1.0)
	cam.position.y = lerpf(cam.position.y, bob, delta * 10.0)

	# إطلاق
	if want_fire:
		_try_fire()

	# FOV
	var w: Dictionary = current_weapon()
	var target_fov: float = _base_fov / (w.ads_zoom if aiming else 1.0)
	if sprinting and not aiming:
		target_fov = _base_fov + 6.0
	cam.fov = lerpf(cam.fov, target_fov, delta * 10.0)

	# مزامنة الشبكة
	if NetMan.in_lobby and game and game.has_method("net_sync_player"):
		game.net_sync_player(self)

func _sensitivity() -> float:
	var s: float = GameState.settings.aim_sensitivity if aiming else GameState.settings.sensitivity
	# منحنى استجابة
	return 0.004 * pow(s * 2.0, 1.6) + 0.0005

func _play_footstep() -> void:
	var surf := _surface_below()
	AudioMan.play3d("step_" + surf, global_position, 1, 0.08, -2.0)

func _surface_below() -> String:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 1.2)
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	if hit and hit.collider.has_meta("surface"):
		return hit.collider.get_meta("surface")
	return "sand"

func _try_fire() -> void:
	var w: Dictionary = current_weapon()
	if _fire_cooldown > 0.0 or reloading:
		return
	if current_mag() <= 0:
		_fire_cooldown = 0.25
		AudioMan.play3d("dry_fire", global_position, 0)
		if current_reserve() > 0:
			start_reload()
		return
	_fire_cooldown = 60.0 / w.rpm
	if not w.auto:
		want_fire = false
	mag_ammo[weapon_index] -= 1
	ammo_changed.emit(current_mag(), current_reserve())
	AudioMan.play3d(w.sound, global_position, 0 if not is_bot else 1)
	Fx.muzzle_flash(muzzle)
	camera_shake.emit(0.25 * w.recoil)
	_recoil += Vector2(randf_range(-0.002, 0.002) * w.recoil, randf_range(0.004, 0.009) * w.recoil)
	var pellets: int = w.get("pellets", 1)
	for i in pellets:
		_fire_ray(w)
	if current_mag() == 0 and current_reserve() > 0:
		start_reload()

func _fire_ray(w: Dictionary) -> void:
	var spread: float = w.aim_spread if aiming else w.spread
	var dir := -cam.global_transform.basis.z
	dir = dir.rotated(cam.global_transform.basis.x, randf_range(-spread, spread))
	dir = dir.rotated(cam.global_transform.basis.y, randf_range(-spread, spread))
	var from := cam.global_position
	var to: Vector3 = from + dir * w.range
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [self]
	q.collision_mask = 0b111
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var pos: Vector3 = hit.position
	var collider: Object = hit.collider
	if collider.is_in_group("damageable") and collider != self:
		var victim = collider
		if victim.get("team") != team or victim.get("is_bot") and is_bot and victim.team == team:
			pass
		if victim.team != team:
			var dmg: float = w.damage
			# تخفيف الضرر بالمسافة
			var d := from.distance_to(pos)
			if d > w.range * 0.5:
				dmg *= 0.65
			var was_alive: bool = victim.alive
			victim.take_damage(dmg, display_name, dir)
			AudioMan.play3d("hitmarker", global_position, 0, 0.0, 2.0)
			hit_confirmed.emit(was_alive and not victim.alive)
		Fx.spawn_impact(pos, hit.normal, "flesh")
	else:
		var mat := "stone"
		if collider.has_meta("surface"):
			mat = collider.get_meta("surface")
		Fx.spawn_impact(pos, hit.normal, mat)
		AudioMan.play3d("impact_" + mat, pos, 2)

func start_reload() -> void:
	if reloading or current_mag() >= current_weapon().mag or current_reserve() <= 0:
		return
	reloading = true
	_reload_t = current_weapon().reload_time
	AudioMan.play3d(current_weapon().reload_sound, global_position, 0 if not is_bot else 1)

func _finish_reload() -> void:
	reloading = false
	var w: Dictionary = current_weapon()
	var need: int = w.mag - mag_ammo[weapon_index]
	var take: int = min(need, reserve_ammo[weapon_index])
	mag_ammo[weapon_index] += take
	reserve_ammo[weapon_index] -= take
	ammo_changed.emit(current_mag(), current_reserve())

func throw_grenade() -> void:
	if grenades <= 0 or not alive:
		return
	grenades -= 1
	var g := Grenade.new()
	g.team = team
	g.thrower_name = display_name
	get_tree().current_scene.add_child(g)
	g.global_position = muzzle.global_position
	g.apply_impulse(-cam.global_transform.basis.z * 14.0 + Vector3.UP * 3.5)

func take_damage(amount: float, from_name: String, dir := Vector3.ZERO) -> void:
	if not alive:
		return
	# الدرع يمتص 60%
	var absorbed: float = min(armor, amount * 0.6)
	armor -= int(absorbed)
	hp -= int(amount - absorbed)
	health_changed.emit(hp, armor)
	if is_bot == false:
		AudioMan.duck(0.8)
	AudioMan.play3d("pain", global_position, 0 if not is_bot else 1)
	if hp <= 0:
		die(from_name)

func heal(amount: int) -> void:
	hp = mini(100, hp + amount)
	health_changed.emit(hp, armor)

func die(killer_name: String) -> void:
	if not alive:
		return
	alive = false
	AudioMan.play3d("death", global_position, 1)
	died.emit(killer_name)

func respawn(pos: Vector3) -> void:
	alive = true
	hp = 100
	armor = 100
	grenades = 3
	global_position = pos
	velocity = Vector3.ZERO
	for i in weapons.size():
		var w: Dictionary = WeaponDB.get_weapon(weapons[i])
		mag_ammo[i] = w.mag
		reserve_ammo[i] = w.reserve
	health_changed.emit(hp, armor)
	ammo_changed.emit(current_mag(), current_reserve())

func set_crouch(v: bool) -> void:
	crouching = v
	var h := 1.15 if v else 1.8
	var tw := create_tween()
	tw.tween_property(collision.shape, "height", h, 0.15)
	head.position.y = lerpf(head.position.y, 1.0 if v else 1.62, 0.5)

func toggle_perspective() -> void:
	third_person = not third_person
	if third_person:
		cam.position.z = 3.4
		cam.position.y = 0.3
	else:
		cam.position.z = 0.0
		cam.position.y = 0.0
	mesh_root.visible = third_person
