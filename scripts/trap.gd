extends Area3D
class_name RatTrap

enum Kind { CHEESE, GLUE }

signal caught(kind: Kind)

var kind: Kind = Kind.CHEESE
var armed := false
var anim := 0.0
var life := 50.0

func setup(k: Kind, pos: Vector3) -> void:
	kind = k
	global_position = pos
	scale = Vector3.ONE * 0.25
	position.y = 0.55
	_build()
	AudioFx.place()
	body_entered.connect(_on_body)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var mesh := MeshInstance3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if kind == Kind.CHEESE:
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		(mi.mesh as BoxMesh).size = Vector3(0.42, 0.05, 0.42)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.35, 0.26, 0.18)
		mi.material_override = mat
		add_child(mi)
		var cheese := MeshInstance3D.new()
		cheese.mesh = PrismMesh.new()
		(cheese.mesh as PrismMesh).size = Vector3(0.22, 0.16, 0.22)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.94, 0.78, 0.28)
		cheese.material_override = cm
		cheese.position.y = 0.12
		cheese.name = "Bait"
		add_child(cheese)
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		(bar.mesh as BoxMesh).size = Vector3(0.05, 0.03, 0.36)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.7, 0.72, 0.75)
		bm.metallic = 0.7
		bar.material_override = bm
		bar.position.y = 0.22
		bar.name = "Bar"
		add_child(bar)
		box.size = Vector3(0.45, 0.35, 0.45)
	else:
		mesh.mesh = BoxMesh.new()
		(mesh.mesh as BoxMesh).size = Vector3(0.85, 0.04, 0.85)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.9, 0.82, 0.62, 0.85)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = gm
		add_child(mesh)
		box.size = Vector3(0.85, 0.2, 0.85)
	shape.shape = box
	shape.position.y = 0.1
	add_child(shape)
	collision_layer = 16
	collision_mask = 2
	monitoring = true


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if anim < 1.0:
		anim = minf(1.0, anim + delta * 2.2)
		var e := 1.0 - pow(1.0 - anim, 3.0)
		position.y = lerpf(0.55, 0.0, e)
		scale = Vector3.ONE * lerpf(0.25, 1.0, e)
		if anim >= 1.0:
			armed = true
	elif kind == Kind.CHEESE:
		var bar := get_node_or_null("Bar")
		if bar:
			bar.rotation.x = sin(Time.get_ticks_msec() * 0.003) * 0.08


func _on_body(body: Node) -> void:
	if not armed:
		return
	if body.is_in_group("player"):
		if kind == Kind.CHEESE:
			AudioFx.trap_snap()
			var bar := get_node_or_null("Bar")
			if bar:
				bar.rotation.x = -1.2
		else:
			AudioFx.glue()
		caught.emit(kind)
		queue_free()
