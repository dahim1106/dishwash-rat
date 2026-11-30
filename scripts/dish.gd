extends Area3D
class_name DirtyDish

signal cleaned(points: int)

enum Kind { PLATE, CUP, PAN }

var kind: Kind = Kind.PLATE
var hp := 2
var max_hp := 2
var base_y := 0.0
var bob := 0.0
var dirt_mesh: MeshInstance3D

func setup(k: Kind, pos: Vector3) -> void:
	kind = k
	match kind:
		Kind.PAN:
			hp = 3
		Kind.CUP:
			hp = 2
		_:
			hp = 2
	max_hp = hp
	global_position = pos
	base_y = pos.y
	bob = randf() * TAU
	_build_mesh()


func _build_mesh() -> void:
	for c in get_children():
		if c is MeshInstance3D or c is CollisionShape3D:
			c.queue_free()

	var body := MeshInstance3D.new()
	var dirt := MeshInstance3D.new()
	var shape := CollisionShape3D.new()
	var mat_body := StandardMaterial3D.new()
	var mat_dirt := StandardMaterial3D.new()
	mat_dirt.albedo_color = Color(0.45, 0.28, 0.14, 0.85)
	mat_dirt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	match kind:
		Kind.PLATE:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.38
			(body.mesh as CylinderMesh).bottom_radius = 0.38
			(body.mesh as CylinderMesh).height = 0.06
			mat_body.albedo_color = Color(0.98, 0.96, 0.92)
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.3
			(dirt.mesh as CylinderMesh).bottom_radius = 0.3
			(dirt.mesh as CylinderMesh).height = 0.025
			dirt.position.y = 0.04
			rotation.z = 0.5
			var cs := SphereShape3D.new()
			cs.radius = 0.4
			shape.shape = cs
		Kind.CUP:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.15
			(body.mesh as CylinderMesh).bottom_radius = 0.12
			(body.mesh as CylinderMesh).height = 0.36
			mat_body.albedo_color = Color(0.9, 0.94, 0.97)
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.11
			(dirt.mesh as CylinderMesh).bottom_radius = 0.09
			(dirt.mesh as CylinderMesh).height = 0.18
			var cs2 := CapsuleShape3D.new()
			cs2.radius = 0.18
			cs2.height = 0.4
			shape.shape = cs2
		Kind.PAN:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.4
			(body.mesh as CylinderMesh).bottom_radius = 0.38
			(body.mesh as CylinderMesh).height = 0.1
			mat_body.albedo_color = Color(0.35, 0.4, 0.45)
			mat_body.metallic = 0.5
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.28
			(dirt.mesh as CylinderMesh).bottom_radius = 0.26
			(dirt.mesh as CylinderMesh).height = 0.04
			dirt.position.y = 0.05
			var cs3 := SphereShape3D.new()
			cs3.radius = 0.45
			shape.shape = cs3

	body.material_override = mat_body
	dirt.material_override = mat_dirt
	dirt_mesh = dirt
	add_child(body)
	add_child(dirt)
	add_child(shape)
	collision_layer = 4
	collision_mask = 8
	monitoring = true
	monitorable = true


func _process(delta: float) -> void:
	bob += delta * 1.8
	position.y = base_y + sin(bob) * 0.02
	rotate_y(delta * 0.25)


func take_hit() -> void:
	hp -= 1
	AudioFx.splash()
	if dirt_mesh and dirt_mesh.material_override:
		var m: StandardMaterial3D = dirt_mesh.material_override
		m.albedo_color.a = maxf(0.05, float(hp) / float(max_hp) * 0.85)
		dirt_mesh.scale = Vector3.ONE * (0.85 + float(hp) / float(max_hp) * 0.15)
	scale = Vector3.ONE * 1.08
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.12)
	if hp <= 0:
		_finish_clean()


func _finish_clean() -> void:
	AudioFx.clean()
	var pts := 20
	match kind:
		Kind.CUP:
			pts = 25
		Kind.PAN:
			pts = 40
	cleaned.emit(pts)
	queue_free()
