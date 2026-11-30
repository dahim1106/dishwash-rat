extends CharacterBody3D
class_name HumanNPC

signal place_trap(kind: int, pos: Vector3)
signal grab_player
signal carry_rat_done

enum Mode { PATROL, ALERT, APPROACH, GRAB_WINDUP, GRAB_STRIKE, PLACE, CARRY }

var mode: Mode = Mode.PATROL
var path_i := 0
var mode_t := 0.0
var grab_t := 0.0
var place_t := 0.0
var place_kind := 0
var step_t := 0.0
var arm_r: Node3D
var arm_l: Node3D
var hand_r: Node3D
var hand_l: Node3D
var player: Node3D
var holes: Array[Vector3] = []
var patrol: Array[Vector3] = []
var grab_cd := 0.0
var torso: MeshInstance3D
var hips: MeshInstance3D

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
		Vector3(-4.5, 0, -3.8),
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

	torso = MeshInstance3D.new()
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

	hips = MeshInstance3D.new()
	hips.mesh = CapsuleMesh.new()
	(hips.mesh as CapsuleMesh).radius = 0.28
	(hips.mesh as CapsuleMesh).height = 0.45
	hips.material_override = pants
	hips.position.y = 0.5
	add_child(hips)

	arm_r = _make_arm(Vector3(0.42, 1.45, 0), skin, true)
	arm_l = _make_arm(Vector3(-0.42, 1.45, 0), skin, false)
	add_child(arm_r)
	add_child(arm_l)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	col.shape = cap
	col.position.y = 1.0
	add_child(col)


func _make_arm(pos: Vector3, skin: Material, is_right: bool) -> Node3D:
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
	if is_right:
		hand_r = hand
	else:
		hand_l = hand
	for fx in [-0.06, 0.0, 0.06]:
		var finger := MeshInstance3D.new()
		finger.mesh = CapsuleMesh.new()
		(finger.mesh as CapsuleMesh).radius = 0.025
		(finger.mesh as CapsuleMesh).height = 0.12
		finger.material_override = skin
		finger.position = Vector3(fx, -0.72, 0.08)
		arm.add_child(finger)
	return arm


func get_carry_anchor() -> Node3D:
	return hand_r if hand_r else self


func notify_shot_near_hole() -> void:
	_discover()


func _discover() -> void:
	if mode in [Mode.GRAB_WINDUP, Mode.GRAB_STRIKE, Mode.CARRY]:
		return
	if mode == Mode.PATROL or mode == Mode.PLACE:
		mode = Mode.ALERT
		mode_t = 0.0
		AudioFx.alert()


func _player_in_nest(p: Vector3) -> bool:
	# Expanded nest annex west of house
	return p.x < -8.05 and p.z < -4.2 and p.z > -7.2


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
	var can_see := outside_nest and dist_flat < 7.5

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
			if hips:
				hips.position.y = 0.5 + sin(Time.get_ticks_msec() * 0.004) * 0.02
			if mode_t > 7.0:
				mode = Mode.PLACE
				mode_t = 0.0
				place_t = 0.0
				place_kind = 0 if randf() < 0.5 else 1
		Mode.ALERT:
			spd = 0.35
			_face_player(player_pos)
			# Visible startle — arms up, lean back
			_set_arms(-1.4, -1.4)
			if torso:
				torso.rotation.x = -0.25
			if mode_t > 0.6:
				mode = Mode.APPROACH
				mode_t = 0.0
				if torso:
					torso.rotation.x = 0.0
		Mode.APPROACH:
			spd = 2.2
			if outside_nest:
				target = Vector3(player_pos.x, 0, player_pos.z)
			else:
				var h := _nearest_hole(player_pos)
				target = Vector3(h.x + 1.05, 0, h.z)
			# Pumping run arms
			var pump := sin(Time.get_ticks_msec() * 0.02)
			_set_arms(-0.7 + pump * 0.5, -0.7 - pump * 0.5)
			if outside_nest and dist_flat < 1.4 and grab_cd <= 0.0:
				mode = Mode.GRAB_WINDUP
				grab_t = 0.0
				AudioFx.alert()
		Mode.GRAB_WINDUP:
			# Big telegraph: crouch + both arms reach down/forward
			spd = 0.25
			target = Vector3(player_pos.x, 0, player_pos.z) if outside_nest else global_position
			_face_player(player_pos)
			grab_t += delta
			var wind := clampf(grab_t / 0.85, 0.0, 1.0)
			if hips:
				hips.position.y = lerpf(0.5, 0.28, wind) # crouch
			if torso:
				torso.rotation.x = lerpf(0.0, 0.55, wind) # lean over rat
			var pitch := lerpf(-0.1, -2.1, wind)
			var yaw_spread := lerpf(0.2, 0.75, wind)
			if arm_r:
				arm_r.rotation = Vector3(pitch, -yaw_spread, lerpf(0.0, 0.5, wind))
			if arm_l:
				arm_l.rotation = Vector3(pitch, yaw_spread, lerpf(0.0, -0.5, wind))
			if grab_t >= 0.85:
				mode = Mode.GRAB_STRIKE
				grab_t = 0.0
				AudioFx.grab_whoosh()
		Mode.GRAB_STRIKE:
			spd = 0.1
			_face_player(player_pos)
			grab_t += delta
			var clap := clampf(grab_t / 0.25, 0.0, 1.0)
			if arm_r:
				arm_r.rotation = Vector3(-2.15, lerpf(-0.75, -0.08, clap), 0.4)
			if arm_l:
				arm_l.rotation = Vector3(-2.15, lerpf(0.75, 0.08, clap), -0.4)
			if grab_t > 0.06 and grab_t < 0.4:
				if outside_nest and dist_flat < 1.65:
					grab_player.emit()
					mode = Mode.CARRY
					mode_t = 0.0
					grab_t = 0.0
			if grab_t > 0.95 and mode == Mode.GRAB_STRIKE:
				grab_cd = 1.6
				mode = Mode.APPROACH if can_see else Mode.PATROL
				mode_t = 0.0
				_reset_pose()
		Mode.CARRY:
			# Lift rat and walk toward kitchen center (forced-move carry)
			spd = 1.4
			target = Vector3(-2.5, 0, -2.5)
			if hips:
				hips.position.y = 0.5
			if torso:
				torso.rotation.x = -0.15
			# Arms hold rat up in front
			if arm_r:
				arm_r.rotation = Vector3(-1.2, -0.25, 0.3)
			if arm_l:
				arm_l.rotation = Vector3(-1.2, 0.25, -0.3)
			if mode_t > 2.2 or global_position.distance_to(target) < 0.55:
				carry_rat_done.emit()
				grab_cd = 2.0
				mode = Mode.PATROL
				mode_t = 0.0
				_reset_pose()
		Mode.PLACE:
			# Walk to spot then kneel and plant trap with clear arm motion
			spd = 1.5
			target = Vector3(-2.8, 0, -3.0)
			if global_position.distance_to(target) < 0.55:
				spd = 0.0
				place_t += delta
				var plant := clampf(place_t / 1.1, 0.0, 1.0)
				if hips:
					hips.position.y = lerpf(0.5, 0.22, minf(plant * 2.0, 1.0)) # kneel
				if torso:
					torso.rotation.x = lerpf(0.0, 0.65, minf(plant * 1.5, 1.0))
				# Reach down and release
				if arm_r:
					arm_r.rotation = Vector3(lerpf(-0.3, -2.3, plant), -0.2, 0.2)
				if arm_l:
					arm_l.rotation = Vector3(lerpf(-0.2, -0.6, plant), 0.3, 0.0)
				if place_t >= 1.1:
					place_trap.emit(place_kind, global_position + Vector3(0.4, 0, 0.2))
					mode = Mode.PATROL
					mode_t = 0.0
					place_t = 0.0
					_reset_pose()
			else:
				_set_arms(-0.9, -0.3)

	var dir := target - global_position
	dir.y = 0.0
	if dir.length() > 0.08 and spd > 0.05:
		dir = dir.normalized()
		velocity = dir * spd
		move_and_slide()
		if mode not in [Mode.GRAB_WINDUP, Mode.GRAB_STRIKE, Mode.ALERT, Mode.PLACE]:
			look_at(global_position + dir, Vector3.UP)
		elif mode == Mode.CARRY:
			look_at(global_position + dir, Vector3.UP)
		if step_t <= 0.0:
			AudioFx.human_step()
			step_t = 0.32 if mode == Mode.APPROACH or mode == Mode.CARRY else 0.48
	else:
		velocity = Vector3.ZERO


func _reset_pose() -> void:
	_set_arms(0.0, 0.0)
	if hips:
		hips.position.y = 0.5
	if torso:
		torso.rotation.x = 0.0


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
	var swing := sin(Time.get_ticks_msec() * 0.0025) * 0.35
	_set_arms(swing, -swing)


func _nearest_hole(p: Vector3) -> Vector3:
	if holes.is_empty():
		return Vector3(-8.0, 0, -5.2)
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
