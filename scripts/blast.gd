extends Area3D

var velocity := Vector3.ZERO
var life := 1.05

func launch(dir: Vector3) -> void:
	velocity = dir.normalized() * 16.0
	AudioFx.shoot()


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var mi := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mi:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.72, 0.92, 1.0, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.35, 0.75, 0.9)
		mat.emission_energy_multiplier = 1.4
		mi.material_override = mat


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	_try_hit(body)


func _on_area_entered(area: Area3D) -> void:
	_try_hit(area)


func _try_hit(node: Node) -> void:
	var dish := node
	if dish.has_method("take_hit"):
		dish.take_hit()
		queue_free()
	elif dish.get_parent() and dish.get_parent().has_method("take_hit"):
		dish.get_parent().take_hit()
		queue_free()
