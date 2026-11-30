extends CharacterBody3D
class_name HumanNPC

signal place_trap(kind: int, pos: Vector3)
signal grab_player

enum Mode { PATROL, ALERT, APPROACH, GRAB_WINDUP, GRAB_STRIKE, PLACE }

var mode: Mode = Mode.PATROL
var path_i := 0
var mode_t := 0.0
var grab_t := 0.0
var place_kind := 0
var step_t := 0.0
var arm_r: Node3D
var arm_l: Node3D
var player: Node3D
var holes: Array[Vector3] = []
var patrol: Array[Vector3] = []
var grab_cd := 0.0

func setup(player_ref: Node3D, hole_positions: Array[Vector3]) -> void:
	player = player_ref
	holes = hole_positions
	patrol = [
		Vector3(-3.0, 0, -3.5),
		Vector3(2.5, 0, -3.0),
		Vector3(4.5, 0, 0.5),
		Vector3(-4.5, 0, 1.0),
		Vector3(-4.0, 0, 4.0),
		Vector3(1.5, 0, 4.2),
		Vector3(-4.5, 0, -3.8), # kitchen, clear of hole threshold
	]
	_build_body()
	global_position = Vector3(2.0, 0, -2.0)


func _build_body() -> void:
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(0.25, 0.43, 0.51)
	shirt.roughness = 0.75
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.88, 0.69, 0.54)
	skin.roughness = 0.65
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.2, 0.22, 0.26)

	var torso := MeshInstance3D.new()
	torso.mesh = CapsuleMesh.new()
	(torso.mesh as CapsuleMesh).radius = 0.32
	(torso.mesh as CapsuleMesh).height = 1.0
	torso.material_override = shirt
	torso.position.y = 1.15
	add_child(torso)

	var head := MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	(head.mesh as SphereMesh).radius = 0.26
	head.material_override = skin
	head.position.y = 1.85
	add_child(head)

	var hips := MeshInstance3D.new()
	hips.mesh = CapsuleMesh.new()
	(hips.mesh as CapsuleMesh).radius = 0.28
	(hips.mesh as CapsuleMesh).height = 0.45
	hips.material_override = pants
	hips.position.y = 0.5
	add_child(hips)

	arm_r = _make_arm(Vector3(0.42, 1.45, 0), skin)
	arm_l = _make_arm(Vector3(-0.42, 1.45, 0), skin)
	add_child(arm_r)
	add_child(arm_l)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	col.shape = cap
	col.position.y = 1.0
	add_child(col)


func _make_arm(pos: Vector3, skin: Material) -> Node3D:
	var arm := Node3D.new()
	arm.position = pos
	var arm_mesh := MeshInstance3D.new()
	arm_mesh.mesh = CapsuleMesh.new()
	(arm_mesh.mesh as CapsuleMesh).radius = 0.09
	(arm_mesh.mesh as CapsuleMesh).height = 0.55
	arm_mesh.material_override = skin
	arm_mesh.position.y = -0.28
	arm.add_child(arm_mesh)
	var hand := MeshInstance3D.new()
	hand.name = "Hand"
	hand.mesh = SphereMesh.new()
	(hand.mesh as SphereMesh).radius = 0.13
	hand.material_override = skin
	hand.position = Vector3(0, -0.58, 0.05)
	arm.add_child(hand)
	# open palm fingers hint
	for fx in [-0.06, 0.0, 0.06]:
		var finger := MeshInstance3D.new()
		finger.mesh = CapsuleMesh.new()
		(finger.mesh as CapsuleMesh).radius = 0.025
		(finger.mesh as CapsuleMesh).height = 0.12
		finger.material_override = skin
		finger.position = Vector3(fx, -0.72, 0.08)
		arm.add_child(finger)
	return arm


func notify_shot_near_hole() -> void:
	_discover()


func _discover() -> void:
	if mode in [Mode.GRAB_WINDUP, Mode.GRAB_STRIKE]:
		return
	if mode == Mode.PATROL or mode == Mode.PLACE:
		mode = Mode.ALERT
		mode_t = 0.0
		AudioFx.alert()


func _player_in_nest(p: Vector3) -> bool:
	return p.x < -6.75 and p.z < -4.7 and p.z > -6.0


func _physics_process(delta: float) -> void:
	if player == null:
		return
	mode_t += delta
	step_t -= delta
	grab_cd = maxf(0.0, grab_cd - delta)
	var player_pos: Vector3 = player.global_position
	var in_nest := _player_in_nest(player_pos)
	var outside_nest := not in_nest
	var dist_flat := Vector2(global_position.x - player_pos.x, global_position.z - player_pos.z).length()
	var near_hole := _nearest_hole_dist(player_pos) < 1.5
	var can_see := outside_nest and dist_flat < 7.5 and absf(player_pos.y - 0.36) < 2.0

	# Discover rat out in the house
	if can_see and mode == Mode.PATROL and (near_hole or dist_flat < 4.5):
		_discover()
	if outside_nest and near_hole and mode == Mode.PATROL:
		_discover()

	var target := global_position
	var spd := 1.15

	match mode:
		Mode.PATROL:
			target = patrol[path_i]
			if global_position.distance_to(target) < 0.45:
				path_i = (path_i + 1) % patrol.size()
			_idle_arms(delta)
			if mode_t > 8.0:
				mode = Mode.PLACE
				mode_t = 0.0
				place_kind = 0 if randf() < 0.5 else 1
		Mode.ALERT:
			spd = 0.4
			_face_player(player_pos)
			_set_arms(-0.9, -0.9) # startled hands up
			if mode_t > 0.55:
				mode = Mode.APPROACH
				mode_t = 0.0
		Mode.APPROACH:
			spd = 2.35
			if outside_nest:
				target = Vector3(player_pos.x, 0, player_pos.z)
			else:
				var h := _nearest_hole(player_pos)
				target = Vector3(h.x + 1.05, 0, h.z)
			_set_arms(-0.45 + sin(Time.get_ticks_msec() * 0.01) * 0.15, -0.45)
			# Enter grab telegraph when in reach (anywhere in house)
			if outside_nest and dist_flat < 1.35 and grab_cd <= 0.0:
				mode = Mode.GRAB_WINDUP
				grab_t = 0.0
				AudioFx.alert()
			elif outside_nest and near_hole and dist_flat < 1.6 and grab_cd <= 0.0:
				mode = Mode.GRAB_WINDUP
				grab_t = 0.0
				AudioFx.alert()
		Mode.GRAB_WINDUP:
			# Telegraph: both hands reach forward / down toward rat
			spd = 0.35
			target = Vector3(player_pos.x, 0, player_pos.z) if outside_nest else global_position
			_face_player(player_pos)
			grab_t += delta
			var wind := clampf(grab_t / 0.7, 0.0, 1.0)
			# arms sweep from ready → deep reach
			var pitch := lerpf(-0.2, -1.85, wind)
			var yaw_spread := lerpf(0.15, 0.55, wind)
			if arm_r:
				arm_r.rotation.x = pitch
				arm_r.rotation.y = -yaw_spread
				arm_r.rotation.z = lerpf(0.0, 0.35, wind)
			if arm_l:
				arm_l.rotation.x = pitch
				arm_l.rotation.y = yaw_spread
				arm_l.rotation.z = lerpf(0.0, -0.35, wind)
			if grab_t >= 0.7:
				mode = Mode.GRAB_STRIKE
				grab_t = 0.0
				AudioFx.grab_whoosh()
		Mode.GRAB_STRIKE:
			spd = 0.15
			_face_player(player_pos)
			grab_t += delta
			# Clap / close hands on rat
			var clap := clampf(grab_t / 0.22, 0.0, 1.0)
			if arm_r:
				arm_r.rotation.x = -1.9
				arm_r.rotation.y = lerpf(-0.55, -0.12, clap)
			if arm_l:
				arm_l.rotation.x = -1.9
				arm_l.rotation.y = lerpf(0.55, 0.12, clap)
			if grab_t > 0.08 and grab_t < 0.35:
				if outside_nest and dist_flat < 1.55:
					grab_player.emit()
			if grab_t > 0.85:
				grab_cd = 1.4
				mode = Mode.APPROACH if can_see else Mode.PATROL
				mode_t = 0.0
				_set_arms(0.0, 0.0)
		Mode.PLACE:
			spd = 1.6
			# Place traps in kitchen open floor — not jammed on the hole lip
			target = Vector3(-2.8, 0, -3.0)
			_set_arms(-1.1, -0.4)
			if global_position.distance_to(target) < 0.5:
				place_trap.emit(place_kind, target)
				mode = Mode.PATROL
				mode_t = 0.0

	var dir := target - global_position
	dir.y = 0.0
	if dir.length() > 0.08:
		dir = dir.normalized()
		velocity = dir * spd
		move_and_slide()
		if mode != Mode.GRAB_WINDUP and mode != Mode.GRAB_STRIKE and mode != Mode.ALERT:
			look_at(global_position + dir, Vector3.UP)
		if step_t <= 0.0:
			AudioFx.human_step()
			step_t = 0.34 if mode == Mode.APPROACH else 0.5
	else:
		velocity = Vector3.ZERO


func _face_player(player_pos: Vector3) -> void:
	var look := Vector3(player_pos.x, global_position.y, player_pos.z)
	if look.distance_to(global_position) > 0.05:
		look_at(look, Vector3.UP)


func _set_arms(rx: float, lx: float) -> void:
	if arm_r:
		arm_r.rotation = Vector3(rx, 0, 0)
	if arm_l:
		arm_l.rotation = Vector3(lx, 0, 0)


func _idle_arms(_delta: float) -> void:
	var swing := sin(Time.get_ticks_msec() * 0.0025) * 0.25
	_set_arms(swing, -swing)


func _nearest_hole(p: Vector3) -> Vector3:
	if holes.is_empty():
		return Vector3(-6.55, 0, -5.2)
	var best := holes[0]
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
