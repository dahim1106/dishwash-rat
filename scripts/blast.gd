extends Area3D

var velocity := Vector3.ZERO
var life := 1.05

func launch(dir: Vector3) -> void:
	# Gunshot SFX played by player.try_shoot() — avoid double report.
	velocity = dir.normalized() * 22.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var mi := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mi:
		# Cleaning round: brass casing look with soap tip
		mi.mesh = CapsuleMesh.new()
		(mi.mesh as CapsuleMesh).radius = 0.018
		(mi.mesh as CapsuleMesh).height = 0.07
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
