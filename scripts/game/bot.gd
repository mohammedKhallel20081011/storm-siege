class_name Bot
extends CharacterBody3D
## روبوت — NavMesh مع حالات: دورية / اشتباك / غطاء / التفاف / انسحاب / علاج.
## رؤية Raycast بلا غش، زمن رد فعل ودقة حسب الصعوبة.

signal died(bot: Bot, killer_name: String)
signal health_changed(hp: int, armor: int)

enum State { PATROL, ENGAGE, COVER, FLANK, RETREAT, HEAL }

const DIFFICULTY := {
	"soldier": {"reaction": 0.55, "accuracy": 0.35, "hp_mult": 0.85, "damage_mult": 0.7, "speed": 3.2},
	"pro": {"reaction": 0.32, "accuracy": 0.6, "hp_mult": 1.0, "damage_mult": 1.0, "speed": 3.8},
	"elite": {"reaction": 0.18, "accuracy": 0.82, "hp_mult": 1.15, "damage_mult": 1.3, "speed": 4.3},
}

var team := "bravo"
var display_name := "جندي"
var difficulty := "pro"
var hp := 100
var armor := 50
var alive := true
var is_bot := true

var _state := State.PATROL
var _diff: Dictionary
var _nav: NavigationAgent3D
var _target: Node3D = null
var _reaction_t := 0.0
var _fire_t := 0.0
var _burst_left := 0
var _state_t := 0.0
var _patrol_center := Vector3.ZERO
var _weapon: Dictionary
var _mesh: Node3D
var _step_t := 0.0
var game: Node = null
var capture_targets := []

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("bots")
	_diff = DIFFICULTY.get(difficulty, DIFFICULTY.pro)
	hp = int(100 * _diff.hp_mult)
	_weapon = WeaponDB.get_weapon(["rifle", "smg", "rifle", "shotgun"][randi() % 4])
	_patrol_center = global_position
	_nav = NavigationAgent3D.new()
	_nav.path_desired_distance = 1.5
	_nav.target_desired_distance = 1.5
	_nav.avoidance_enabled = false
	_nav.radius = 0.5
	add_child(_nav)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	_mesh = Fx.build_soldier_mesh(team)
	add_child(_mesh)
	# لافتة اسم
	var lbl := Label3D.new()
	lbl.text = display_name
	lbl.font_size = 48
	lbl.pixel_size = 0.008
	lbl.position = Vector3(0, 2.2, 0)
	lbl.modulate = Color(0.4, 0.7, 1.0) if team == "alpha" else Color(1.0, 0.5, 0.3)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return  # انتظر مزامنة NavMesh
	if _nav.is_navigation_finished() and _state == State.PATROL:
		_pick_patrol_point()
	_state_t += delta
	_fire_t -= delta
	_scan_enemies()
	match _state:
		State.PATROL: _do_patrol(delta)
		State.ENGAGE: _do_engage(delta)
		State.COVER: _do_cover(delta)
		State.FLANK: _do_flank(delta)
		State.RETREAT: _do_retreat(delta)
		State.HEAL: _do_heal(delta)
	if is_on_floor():
		velocity.y = -0.5  # التصاق بالأرض بلا تراكم
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()
	# خطوات
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 0.5:
		_step_t -= delta * hs
		if _step_t <= 0.0:
			_step_t = 3.4
			AudioMan.play3d("step_sand", global_position, 2, 0.08, -4.0)

func _scan_enemies() -> void:
	var best: Node3D = null
	var best_d := 90.0
	for p in get_tree().get_nodes_in_group("players"):
		if not p.alive or p.team == team:
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_d and _can_see(p):
			best = p
			best_d = d
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or not b.alive or b.team == team:
			continue
		var d := global_position.distance_to(b.global_position)
		if d < best_d and _can_see(b):
			best = b
			best_d = d
	if best:
		if _target != best:
			_target = best
			_reaction_t = _diff.reaction  # زمن رد الفعل قبل إطلاق النار
			_state = State.ENGAGE
	elif _target and (_state == State.ENGAGE):
		if _state_t > 3.0:
			_target = null
			_state = State.PATROL

func _can_see(p: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.6
	var to := p.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [self.get_rid(), p.get_rid()]
	q.collision_mask = 0b001  # الرؤية لا تخترق الجدران
	return space.intersect_ray(q).is_empty()

func _move_toward(target_pos: Vector3, speed: float, delta: float) -> void:
	_nav.target_position = target_pos
	var next := _nav.get_next_path_position()
	var dir := (next - global_position)
	dir.y = 0
	if dir.length() > 0.1:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		var look := global_position + dir
		look.y = global_position.y
		look_at(look)
	else:
		velocity.x = 0
		velocity.z = 0

func _do_patrol(_delta: float) -> void:
	_move_toward(_nav.target_position, _diff.speed * 0.7, _delta)
	# في نمط السيطرة: التوجه للنقاط
	if capture_targets.size() > 0 and _state_t > 4.0:
		_nav.target_position = capture_targets[randi() % capture_targets.size()]
		_state_t = 0.0

func _pick_patrol_point() -> void:
	var p := _patrol_center + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
	_nav.target_position = p

func _do_engage(delta: float) -> void:
	if not _target or not _target.alive:
		_target = null
		_state = State.PATROL
		return
	var d := global_position.distance_to(_target.global_position)
	_reaction_t -= delta
	if hp < 30 and randf() < 0.01:
		_state = State.RETREAT
		return
	# حافظ على مسافة مثالية
	var ideal := 14.0
	if d > ideal + 6.0:
		_move_toward(_target.global_position, _diff.speed, delta)
	elif d < ideal - 6.0:
		_move_toward(global_position + (global_position - _target.global_position).normalized() * 6.0, _diff.speed * 0.7, delta)
	else:
		velocity.x = 0
		velocity.z = 0
		var look := _target.global_position
		look.y = global_position.y
		look_at(look)
	# إطلاق بعد رد الفعل
	if _reaction_t <= 0.0 and _can_see(_target):
		if _fire_t <= 0.0:
			_fire_at(_target)
		if randf() < 0.002:
			_state = State.FLANK
			_state_t = 0.0
		elif randf() < 0.003 and hp < 60:
			_state = State.COVER
			_state_t = 0.0

func _fire_at(t: Node3D) -> void:
	_fire_t = 60.0 / _weapon.rpm
	AudioMan.play3d(_weapon.sound, global_position, 1)
	# دقة حسب الصعوبة
	var err: float = (1.0 - _diff.accuracy) * 0.15
	var aim := (t.global_position + Vector3.UP * 1.2) - (global_position + Vector3.UP * 1.6)
	aim = aim.normalized()
	aim += Vector3(randf_range(-err, err), randf_range(-err, err), randf_range(-err, err))
	aim = aim.normalized()
	var from := global_position + Vector3.UP * 1.6
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + aim * _weapon.range)
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	if hit.collider.is_in_group("damageable") and hit.collider != self and hit.collider.team != team:
		var dmg: float = _weapon.damage * _diff.damage_mult
		hit.collider.take_damage(dmg, display_name, aim)
		Fx.spawn_impact(hit.position, hit.normal, "flesh")
	else:
		var mat := "stone"
		if hit.collider.has_meta("surface"):
			mat = hit.collider.get_meta("surface")
		Fx.spawn_impact(hit.position, hit.normal, mat)
		AudioMan.play3d("impact_" + mat, hit.position, 2)

func _do_cover(delta: float) -> void:
	# ابحث عن أقرب عائق بينه وبين الهدف
	if _state_t > 5.0 or hp > 70:
		_state = State.ENGAGE
		return
	if _target:
		var away := (global_position - _target.global_position).normalized()
		var side := away.rotated(Vector3.UP, PI / 4)
		_move_toward(global_position + side * 8.0, _diff.speed, delta)
	else:
		_state = State.PATROL

func _do_flank(delta: float) -> void:
	if _state_t > 6.0 or not _target:
		_state = State.ENGAGE if _target else State.PATROL
		return
	var to_t := (_target.global_position - global_position).normalized()
	var side := to_t.rotated(Vector3.UP, PI / 2)
	_move_toward(_target.global_position + side * 10.0, _diff.speed, delta)
	if _can_see(_target) and _fire_t <= 0.0:
		_fire_at(_target)

func _do_retreat(delta: float) -> void:
	if hp >= 45:
		_state = State.ENGAGE
		return
	if _state_t > 6.0:
		_state = State.HEAL
		_state_t = 0.0
		return
	if _target:
		var away := (global_position - _target.global_position).normalized()
		_move_toward(global_position + away * 20.0, _diff.speed, delta)

func _do_heal(delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	if _state_t > 3.0:
		hp = mini(100, hp + 40)
		_state = State.PATROL

func take_damage(amount: float, from_name: String, _dir := Vector3.ZERO) -> void:
	if not alive:
		return
	var absorbed: float = min(armor, amount * 0.5)
	armor -= int(absorbed)
	hp -= int(amount - absorbed)
	health_changed.emit(hp, armor)
	AudioMan.play3d("pain", global_position, 1)
	# الاشتباك مع المهاجم حتى بدون رؤية كاملة (سمع الطلقة)
	if _state == State.PATROL and randf() < 0.6:
		_state = State.ENGAGE
	if hp <= 0:
		_die(from_name)

func _die(killer_name: String) -> void:
	alive = false
	AudioMan.play3d("death", global_position, 1)
	died.emit(self, killer_name)
	# سقوط بسيط ثم اختفاء
	var tw := create_tween()
	tw.tween_property(self, "rotation:x", PI / 2, 0.4)
	tw.tween_interval(2.5)
	tw.tween_callback(queue_free)
	collision_layer = 0
	collision_mask = 0
