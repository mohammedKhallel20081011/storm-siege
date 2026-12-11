class_name Grenade
extends RigidBody3D
## قنبلة يدوية — انفجار بعد 2.2 ثانية، ضرر حسب المسافة.

const FUSE := 2.2
const RADIUS := 7.5
const MAX_DAMAGE := 110.0

var team := "alpha"
var thrower_name := ""
var _timer := 0.0
var _bounced := false

func _ready() -> void:
	var m := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	m.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.2, 0.12)
	mat.metallic = 0.4
	m.material_override = mat
	add_child(m)
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.09
	cs.shape = shape
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_hit)

func _on_hit(_body: Node) -> void:
	if not _bounced:
		_bounced = true
		AudioMan.play3d("grenade_bounce", global_position, 2)

func _physics_process(delta: float) -> void:
	_timer += delta
	if _timer >= FUSE:
		_explode()

func _explode() -> void:
	AudioMan.play3d("explosion", global_position, 1)
	AudioMan.duck(1.0)
	Fx.spawn_explosion(global_position)
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = RADIUS
	q.shape = sph
	q.transform = Transform3D(Basis(), global_position)
	q.collision_mask = 0b111
	var hits := space.intersect_shape(q, 32)
	var damaged := {}
	for h in hits:
		var c: Object = h.collider
		if c.is_in_group("damageable") and not damaged.has(c):
			damaged[c] = true
			# التحقق من خط النظر (الانفجار لا يخترق الجدران)
			var rq := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, c.global_position + Vector3.UP * 0.9)
			rq.exclude = [self]
			var block := space.intersect_ray(rq)
			if not block.is_empty() and block.collider != c:
				continue
			if c.team == team:
				continue
			var d := global_position.distance_to(c.global_position)
			var dmg := MAX_DAMAGE * clampf(1.0 - d / RADIUS, 0.0, 1.0)
			c.take_damage(dmg, thrower_name, (c.global_position - global_position).normalized())
	queue_free()
