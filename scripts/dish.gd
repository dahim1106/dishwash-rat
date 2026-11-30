extends Area3D
class_name DirtyDish

signal cleaned(points: int)

enum Kind { PLATE, CUP, PAN }

## Rat-scale dish sizes (human dishes were ~0.3m — far too big).
const SCALE_MUL := 0.28

var kind: Kind = Kind.PLATE
var hp := 2
var max_hp := 2
var base_y := 0.0
var bob := 0.0
var dirt_mesh: MeshInstance3D
var at_sink := false
var carried := false
var carrier: Node3D = null

func setup(k: Kind, pos: Vector3) -> void:
	kind = k
	match kind:
		Kind.PAN:
			hp = 3
		_:
			hp = 2
	max_hp = hp
	global_position = pos
	base_y = pos.y
	bob = randf() * TAU
	at_sink = false
	carried = false
	_build_mesh()


func is_carriable() -> bool:
	return not carried and not at_sink and hp > 0


func set_carried(on: bool, who: Node3D) -> void:
	carried = on
	carrier = who if on else null
	monitoring = not on
	monitorable = not on
	if on:
		at_sink = false


func place_at_sink(pos: Vector3) -> void:
	carried = false
	carrier = null
	at_sink = true
	global_position = pos
	base_y = pos.y
	monitoring = true
	monitorable = true
	# Ensure blast layer can see us
	collision_layer = 4
	collision_mask = 8


func _build_mesh() -> void:
	for c in get_children():
		if c is MeshInstance3D or c is CollisionShape3D:
			c.queue_free()
	var body := MeshInstance3D.new()
	var dirt := MeshInstance3D.new()
	var shape := CollisionShape3D.new()
	var mat_body := StandardMaterial3D.new()
	var mat_dirt: StandardMaterial3D = PbrFactory.dirt_film()
	match kind:
		Kind.PLATE:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.09
			(body.mesh as CylinderMesh).bottom_radius = 0.09
			(body.mesh as CylinderMesh).height = 0.015
			mat_body.albedo_color = Color(0.95, 0.93, 0.9)
			mat_body.roughness = 0.28
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.07
			(dirt.mesh as CylinderMesh).bottom_radius = 0.07
			(dirt.mesh as CylinderMesh).height = 0.008
			dirt.position.y = 0.01
			rotation.z = 0.35
			var cs := SphereShape3D.new()
			cs.radius = 0.12
			shape.shape = cs
		Kind.CUP:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.04
			(body.mesh as CylinderMesh).bottom_radius = 0.035
			(body.mesh as CylinderMesh).height = 0.09
			mat_body.albedo_color = Color(0.88, 0.91, 0.93)
			mat_body.roughness = 0.25
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.03
			(dirt.mesh as CylinderMesh).bottom_radius = 0.025
			(dirt.mesh as CylinderMesh).height = 0.05
			var cs2 := CapsuleShape3D.new()
			cs2.radius = 0.05
			cs2.height = 0.11
			shape.shape = cs2
		Kind.PAN:
			body.mesh = CylinderMesh.new()
			(body.mesh as CylinderMesh).top_radius = 0.1
			(body.mesh as CylinderMesh).bottom_radius = 0.095
			(body.mesh as CylinderMesh).height = 0.03
			mat_body.albedo_color = Color(0.28, 0.3, 0.32)
			mat_body.metallic = 0.85
			mat_body.roughness = 0.35
			dirt.mesh = CylinderMesh.new()
			(dirt.mesh as CylinderMesh).top_radius = 0.07
			(dirt.mesh as CylinderMesh).bottom_radius = 0.065
			(dirt.mesh as CylinderMesh).height = 0.012
			dirt.position.y = 0.015
			var cs3 := SphereShape3D.new()
			cs3.radius = 0.12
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
	if carried and carrier:
		var cam: Node = carrier.get_node_or_null("Camera3D")
		if cam:
			global_position = cam.global_position + (-cam.global_transform.basis.z * 0.35) + Vector3(0.1, -0.12, 0)
		else:
			global_position = carrier.global_position + Vector3(0.12, 0.25, -0.15)
		return
	if at_sink:
		bob += delta * 1.2
		position.y = base_y + sin(bob) * 0.008
		return
	bob += delta * 1.8
	position.y = base_y + sin(bob) * 0.012
	rotate_y(delta * 0.2)


func take_hit() -> void:
	if carried:
		return
	if not at_sink:
		return
	hp -= 1
	AudioFx.splash()
	if dirt_mesh and dirt_mesh.material_override:
		var m: StandardMaterial3D = dirt_mesh.material_override
		m.albedo_color.a = maxf(0.05, float(hp) / float(max_hp) * 0.85)
	var base_s := Vector3.ONE
	scale = base_s * 1.15
	var tw := create_tween()
	tw.tween_property(self, "scale", base_s, 0.12)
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
