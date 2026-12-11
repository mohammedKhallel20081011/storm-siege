class_name RemotePlayer
extends CharacterBody3D
## لاعب بعيد عبر الشبكة — استيفاء حركة (interpolation).

var team := "bravo"
var display_name := "لاعب"
var hp := 100
var armor := 100
var alive := true
var is_bot := false

var _target_pos := Vector3.ZERO
var _target_ry := 0.0
var _target_pitch := 0.0

func _ready() -> void:
	add_to_group("damageable")
	add_to_group("players")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	add_child(Fx.build_soldier_mesh(team))
	_target_pos = global_position

func net_update(pos: Vector3, ry: float, pitch: float, hp_val: int) -> void:
	_target_pos = pos
	_target_ry = ry
	_target_pitch = pitch
	hp = hp_val

func _physics_process(delta: float) -> void:
	global_position = global_position.lerp(_target_pos, delta * 12.0)
	rotation.y = lerp_angle(rotation.y, _target_ry, delta * 12.0)

func take_damage(amount: float, _from: String, _dir := Vector3.ZERO) -> void:
	# الخادم مرجعي: الضرر الفعلي يُحسم لدى المضيف
	hp -= int(amount)
	if hp <= 0:
		alive = false
