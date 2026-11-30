extends CharacterBody3D
class_name HumanNPC

signal place_trap(kind: int, pos: Vector3)
signal grab_player

enum Mode { PATROL, ALERT, APPROACH, REACH, PLACE }

var mode: Mode = Mode.PATROL
var path_i := 0
var mode_t := 0.0
var reach_t := 0.0
var place_kind := 0
var step_t := 0.0
var arm_r: Node3D
var player: Node3D
var holes: Array[Vector3] = []
var patrol: Array[Vector3] = []

func setup(player_ref: Node3D, hole_positions: Array[Vector3]) -> void:
	player = player_ref
	holes = hole_positions
	patrol = [
		Vector3(3.5, 0, 0.2),
		Vector3(2.0, 0, -2.5),
		Vector3(-1.5, 0, -1.0),
		Vector3(-3.0, 0, 0.5),
		Vector3(0.0, 0, -4.0),
		Vector3(2.5, 0, -11.0),
	]
	_build_body()
	global_position = Vector3(2.5, 0, -0.5)


func _build_body() -> void:
	var torso := MeshInstance3D.new()
	torso.mesh = CapsuleMesh.new()
	(torso.mesh as CapsuleMesh).radius = 0.32
	(torso.mesh as CapsuleMesh).height = 1.0
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(0.25, 0.43, 0.51)
	torso.material_override = shirt
	torso.position.y = 1.15
	add_child(torso)

	var head := MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	(head.mesh as SphereMesh).radius = 0.26
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.88, 0.69, 0.54)
	head.material_override = skin
	head.position.y = 1.85
	add_child(head)

	var apron := MeshInstance3D.new()
	apron.mesh = BoxMesh.new()
	(apron.mesh as BoxMesh).size = Vector3(0.55, 0.7, 0.12)
	var am := StandardMaterial3D.new()
	am.albedo_color = Color(0.91, 0.88, 0.82)
	apron.material_override = am
	apron.position = Vector3(0, 1.05, 0.28)
	add_child(apron)

	arm_r = Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.42, 1.45, 0)
	var arm_mesh := MeshInstance3D.new()
	arm_mesh.mesh = CapsuleMesh.new()
	(arm_mesh.mesh as CapsuleMesh).radius = 0.09
	(arm_mesh.mesh as CapsuleMesh).height = 0.55
	arm_mesh.material_override = skin
	arm_mesh.position.y = -0.28
	arm_r.add_child(arm_mesh)
	var hand := MeshInstance3D.new()
	hand.mesh = SphereMesh.new()
	(hand.mesh as SphereMesh).radius = 0.12
	hand.material_override = skin
	hand.position = Vector3(0, -0.58, 0.05)
	arm_r.add_child(hand)
	add_child(arm_r)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	col.shape = cap
	col.position.y = 1.0
	add_child(col)


func notify_shot_near_hole() -> void:
	if mode == Mode.PATROL:
		mode = Mode.ALERT
		mode_t = 0.0
		AudioFx.alert()


func _physics_process(delta: float) -> void:
	if player == null:
		return
	mode_t += delta
	step_t -= delta

	var player_pos: Vector3 = player.global_position
	# Outside rat home = south of hole wall (z < ~2)
	var outside := player_pos.z < 1.85
	var near_hole := _nearest_hole_dist(player_pos) < 1.5

	if near_hole and mode == Mode.PATROL:
		mode = Mode.ALERT
		mode_t = 0.0
		AudioFx.alert()
	if outside and mode != Mode.REACH:
		mode = Mode.APPROACH

	var target := global_position
	var spd := 1.2

	match mode:
		Mode.PATROL:
			target = patrol[path_i]
			if global_position.distance_to(target) < 0.4:
				path_i = (path_i + 1) % patrol.size()
			if arm_r:
				arm_r.rotation.x = sin(Time.get_ticks_msec() * 0.0025) * 0.25
			if mode_t > 5.5:
				mode = Mode.PLACE
				mode_t = 0.0
				place_kind = 0 if randf() < 0.5 else 1
		Mode.ALERT:
			spd = 0.3
			look_at(Vector3(player_pos.x, global_position.y, player_pos.z), Vector3.UP)
			if arm_r:
				arm_r.rotation.x = -0.8
			if mode_t > 0.7:
				mode = Mode.APPROACH
				mode_t = 0.0
		Mode.APPROACH:
			spd = 2.3
			if outside:
				target = Vector3(player_pos.x, 0, player_pos.z)
			else:
				var h := _nearest_hole(player_pos)
				# Approach hole from outside (more negative z)
				target = Vector3(h.x, 0, h.z - 1.3)
				if global_position.distance_to(target) < 0.45:
					mode = Mode.REACH
					reach_t = 0.0
					mode_t = 0.0
					AudioFx.alert()
		Mode.REACH:
			spd = 0.1
			reach_t += delta
			if arm_r:
				var wind := minf(1.0, reach_t / 0.55)
				arm_r.rotation.x = -0.3 - wind * 1.4
				arm_r.position.z = (wind - 0.55) * 0.9 if wind > 0.55 else 0.0
			if reach_t > 0.65 and reach_t < 1.05:
				# Only punish if player is outside / in the hole mouth, not deep in living room
				if outside or (near_hole and player_pos.z < 2.4):
					grab_player.emit()
			if reach_t > 1.7:
				mode = Mode.PATROL
				mode_t = 0.0
				if arm_r:
					arm_r.rotation.x = 0.0
					arm_r.position.z = 0.0
		Mode.PLACE:
			spd = 1.8
			var h2: Vector3 = holes[randi() % mini(3, holes.size())] if holes.size() else Vector3.ZERO
			target = Vector3(h2.x, 0, h2.z - 1.4)
			if arm_r:
				arm_r.rotation.x = -1.1
			if global_position.distance_to(target) < 0.45:
				var pos := Vector3(
					h2.x + randf_range(-0.7, 0.7),
					0.0,
					h2.z - randf_range(0.7, 1.6)
				)
				place_trap.emit(place_kind, pos)
				mode = Mode.PATROL
				mode_t = 0.0

	var dir := target - global_position
	dir.y = 0.0
	if dir.length() > 0.08:
		dir = dir.normalized()
		velocity = dir * spd
		move_and_slide()
		look_at(global_position + dir, Vector3.UP)
		if step_t <= 0.0:
			AudioFx.human_step()
			step_t = 0.35 if mode == Mode.APPROACH else 0.48
	else:
		velocity = Vector3.ZERO

	if outside and global_position.distance_to(Vector3(player_pos.x, 0, player_pos.z)) < 0.95:
		grab_player.emit()


func _nearest_hole(p: Vector3) -> Vector3:
	var best := holes[0] if holes.size() else Vector3.ZERO
	var bd := INF
	for h in holes:
		var d := p.distance_to(h)
		if d < bd:
			bd = d
			best = h
	return best


func _nearest_hole_dist(p: Vector3) -> float:
	if holes.is_empty():
		return INF
	var bd := INF
	for h in holes:
		bd = minf(bd, p.distance_to(h))
	return bd
