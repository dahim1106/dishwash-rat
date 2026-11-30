extends Area3D

var velocity := Vector3.ZERO
var life := 1.2
var _dir := Vector3.FORWARD

func launch(dir: Vector3) -> void:
	_dir = dir.normalized()
	velocity = _dir * 28.0
	# Immediate ray hit so fast projectiles don't tunnel past small dishes
	_ray_hit(0.85)


func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_layer = 8
	collision_mask = 4
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var mi := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mi:
		mi.mesh = CapsuleMesh.new()
		(mi.mesh as CapsuleMesh).radius = 0.02
		(mi.mesh as CapsuleMesh).height = 0.08
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.78, 0.62, 0.28)
		mat.metallic = 0.85
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.7, 0.85)
		mat.emission_energy_multiplier = 0.6
		mi.material_override = mat
		mi.rotation.x = PI * 0.5


func _physics_process(delta: float) -> void:
	var step: Vector3 = velocity * delta
	_ray_hit(step.length() + 0.05)
	global_position += step
	life -= delta
	if life <= 0.0:
		queue_free()


func _ray_hit(dist: float) -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + _dir * dist)
	q.collision_mask = 4
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	_try_hit(hit.collider)


func _on_body_entered(body: Node) -> void:
	_try_hit(body)


func _on_area_entered(area: Area3D) -> void:
	_try_hit(area)


func _try_hit(node: Node) -> void:
	if node == null or not is_instance_valid(self):
		return
	if node.has_method("take_hit"):
		node.take_hit()
		queue_free()
	elif node.get_parent() and node.get_parent().has_method("take_hit"):
		node.get_parent().take_hit()
		queue_free()
