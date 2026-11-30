extends CharacterBody3D
class_name HumanNPC

signal place_trap(kind: int, pos: Vector3)
signal grab_player
signal carry_rat_done

enum Mode { PATROL, ALERT, APPROACH, GRAB_WINDUP, GRAB_STRIKE, PLACE, CARRY }

## Giant relative to rat — ~1.45× adult scale + slow lumbering gait.
const BODY_SCALE := 1.45
const PATROL_SPD := 0.42
const APPROACH_SPD := 0.72
const CARRY_SPD := 0.52
const PLACE_SPD := 0.55
const ALERT_SPD := 0.18
## Tight vision — hard to spot the rat unless close and in front.
const SEE_RANGE := 2.6
const DISCOVER_RANGE := 1.7
const HOLE_ALERT_RANGE := 0.7
const FOV_DOT := 0.72 ## ~44° half-angle cone in front
const GRAB_RANGE := 1.55
const GRAB_STRIKE_RANGE := 1.85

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
var head: Node3D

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
	# High-contrast clothing: warm front shirt vs cool dark back; dark pants
	var shirt_front := StandardMaterial3D.new()
	shirt_front.albedo_color = Color(0.92, 0.55, 0.28) # terracotta front
	shirt_front.roughness = 0.7
	var shirt_back := StandardMaterial3D.new()
	shirt_back.albedo_color = Color(0.12, 0.22, 0.38) # navy back
	shirt_back.roughness = 0.75
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.88, 0.69, 0.54)
	skin.roughness = 0.65
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.14, 0.14, 0.16)
	pants.roughness = 0.85
	var hair_m := StandardMaterial3D.new()
	hair_m.albedo_color = Color(0.18, 0.12, 0.08)
	var eye_white := StandardMaterial3D.new()
	eye_white.albedo_color = Color(0.95, 0.95, 0.93)
	var eye_iris := StandardMaterial3D.new()
	eye_iris.albedo_color = Color(0.12, 0.18, 0.28)
	eye_iris.roughness = 0.35
	var lip_m := StandardMaterial3D.new()
	lip_m.albedo_color = Color(0.72, 0.35, 0.32)

	# Front torso panel (faces -Z, human forward)
	torso = MeshInstance3D.new()
	torso.mesh = CapsuleMesh.new()
	(torso.mesh as CapsuleMesh).radius = 0.34
	(torso.mesh as CapsuleMesh).height = 1.05
	torso.material_override = shirt_front
	torso.position.y = 1.2
	add_child(torso)
	# Back panel — darker, offset +Z so front/back read clearly
	var back := MeshInstance3D.new()
	back.mesh = BoxMesh.new()
	(back.mesh as BoxMesh).size = Vector3(0.62, 0.95, 0.12)
	back.material_override = shirt_back
	back.position = Vector3(0, 1.2, 0.28)
	add_child(back)
	# Collar / V contrast on chest
	var collar := MeshInstance3D.new()
	collar.mesh = BoxMesh.new()
	(collar.mesh as BoxMesh).size = Vector3(0.28, 0.18, 0.08)
	collar.material_override = shirt_back
	collar.position = Vector3(0, 1.55, -0.28)
	add_child(collar)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = 1.92
	add_child(head)
	var skull := MeshInstance3D.new()
	skull.mesh = SphereMesh.new()
	(skull.mesh as SphereMesh).radius = 0.27
	skull.material_override = skin
	head.add_child(skull)
	# Hair cap — sits more on back/top so face stays clear
	var hair := MeshInstance3D.new()
	hair.mesh = SphereMesh.new()
	(hair.mesh as SphereMesh).radius = 0.28
	hair.scale = Vector3(1.0, 0.55, 1.05)
	hair.material_override = hair_m
	hair.position = Vector3(0, 0.12, 0.06)
	head.add_child(hair)
	# Face on -Z (forward)
	for side in [-1.0, 1.0]:
		var white := MeshInstance3D.new()
		white.mesh = SphereMesh.new()
		(white.mesh as SphereMesh).radius = 0.055
		white.material_override = eye_white
		white.position = Vector3(0.09 * side, 0.04, -0.22)
		head.add_child(white)
		var iris := MeshInstance3D.new()
		iris.mesh = SphereMesh.new()
		(iris.mesh as SphereMesh).radius = 0.028
		iris.material_override = eye_iris
		iris.position = Vector3(0.09 * side, 0.04, -0.26)
		head.add_child(iris)
	var nose := MeshInstance3D.new()
	nose.mesh = BoxMesh.new()
	(nose.mesh as BoxMesh).size = Vector3(0.05, 0.07, 0.08)
	nose.material_override = skin
	nose.position = Vector3(0, -0.02, -0.28)
	head.add_child(nose)
	var mouth := MeshInstance3D.new()
	mouth.mesh = BoxMesh.new()
	(mouth.mesh as BoxMesh).size = Vector3(0.12, 0.03, 0.04)
	mouth.material_override = lip_m
	mouth.position = Vector3(0, -0.12, -0.24)
	head.add_child(mouth)
	# Ears
	for side2 in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = SphereMesh.new()
		(ear.mesh as SphereMesh).radius = 0.06
		ear.scale = Vector3(0.5, 1.0, 0.7)
		ear.material_override = skin
		ear.position = Vector3(0.26 * side2, 0.02, 0.0)
		head.add_child(ear)

	hips = MeshInstance3D.new()
	hips.mesh = CapsuleMesh.new()
	(hips.mesh as CapsuleMesh).radius = 0.3
	(hips.mesh as CapsuleMesh).height = 0.5
	hips.material_override = pants
	hips.position.y = 0.52
	add_child(hips)
	# Back pocket cue on pants (+Z)
	var pocket := MeshInstance3D.new()
	pocket.mesh = BoxMesh.new()
	(pocket.mesh as BoxMesh).size = Vector3(0.18, 0.16, 0.04)
	pocket.material_override = shirt_back
	pocket.position = Vector3(0.12, 0.55, 0.28)
	add_child(pocket)

	arm_r = _make_arm(Vector3(0.48, 1.5, 0), skin, shirt_front, true)
	arm_l = _make_arm(Vector3(-0.48, 1.5, 0), skin, shirt_front, false)
	add_child(arm_r)
	add_child(arm_l)

	# Legs
	for lx in [-0.16, 0.16]:
		var leg := MeshInstance3D.new()
		leg.mesh = CapsuleMesh.new()
		(leg.mesh as CapsuleMesh).radius = 0.11
		(leg.mesh as CapsuleMesh).height = 0.7
		leg.material_override = pants
		leg.position = Vector3(lx, 0.22, 0.02)
		add_child(leg)
		var shoe := MeshInstance3D.new()
		shoe.mesh = BoxMesh.new()
		(shoe.mesh as BoxMesh).size = Vector3(0.16, 0.08, 0.28)
		shoe.material_override = hair_m
		shoe.position = Vector3(lx, 0.04, -0.06) # toe toward front (-Z)
		add_child(shoe)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.75
	col.shape = cap
	col.position.y = 1.05
	add_child(col)

	scale = Vector3.ONE * BODY_SCALE


func _make_arm(pos: Vector3, skin: Material, sleeve: Material, is_right: bool) -> Node3D:
	var arm := Node3D.new()
	arm.position = pos
	var sleeve_m := MeshInstance3D.new()
	sleeve_m.mesh = CapsuleMesh.new()
	(sleeve_m.mesh as CapsuleMesh).radius = 0.1
	(sleeve_m.mesh as CapsuleMesh).height = 0.35
	sleeve_m.material_override = sleeve
	sleeve_m.position.y = -0.18
	arm.add_child(sleeve_m)
	var arm_mesh := MeshInstance3D.new()
	arm_mesh.mesh = CapsuleMesh.new()
	(arm_mesh.mesh as CapsuleMesh).radius = 0.09
	(arm_mesh.mesh as CapsuleMesh).height = 0.4
	arm_mesh.material_override = skin
	arm_mesh.position.y = -0.42
	arm.add_child(arm_mesh)
	var hand := MeshInstance3D.new()
	hand.name = "Hand"
	hand.mesh = SphereMesh.new()
	(hand.mesh as SphereMesh).radius = 0.13
	hand.material_override = skin
	hand.position = Vector3(0, -0.68, 0.05)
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
		finger.position = Vector3(fx, -0.82, 0.08)
		arm.add_child(finger)
	return arm


func get_carry_anchor() -> Node3D:
	return hand_r if hand_r else self


func _discover() -> void:
	if mode in [Mode.GRAB_WINDUP, Mode.GRAB_STRIKE, Mode.CARRY]:
		return
	if mode == Mode.PATROL or mode == Mode.PLACE:
		mode = Mode.ALERT
		mode_t = 0.0
		AudioFx.alert()


func _player_in_nest(p: Vector3) -> bool:
	return p.x < -8.05 and p.z < -4.2 and p.z > -7.2


func _facing_player(player_pos: Vector3) -> bool:
	var to_p := Vector3(player_pos.x - global_position.x, 0.0, player_pos.z - global_position.z)
	if to_p.length_squared() < 0.0001:
		return true
	to_p = to_p.normalized()
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return false
	forward = forward.normalized()
	return forward.dot(to_p) >= FOV_DOT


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
	var near_hole := _nearest_hole_dist(player_pos) < HOLE_ALERT_RANGE
	var in_fov := _facing_player(player_pos)
	var can_see := outside_nest and dist_flat < SEE_RANGE and in_fov

	# Only discover when close AND in front — no free hole radar
	if can_see and mode == Mode.PATROL and dist_flat < DISCOVER_RANGE:
		_discover()
	elif can_see and near_hole and mode == Mode.PATROL and dist_flat < DISCOVER_RANGE * 1.15:
		_discover()

	var target := global_position
	var spd := PATROL_SPD

	match mode:
		Mode.PATROL:
			target = patrol[path_i]
			if global_position.distance_to(target) < 0.45:
				path_i = (path_i + 1) % patrol.size()
			_idle_arms(delta)
			if hips:
				hips.position.y = 0.52 + sin(Time.get_ticks_msec() * 0.003) * 0.015
			if mode_t > 11.0:
				mode = Mode.PLACE
				mode_t = 0.0
				place_t = 0.0
				place_kind = 0 if randf() < 0.5 else 1
		Mode.ALERT:
			spd = ALERT_SPD
			_face_player(player_pos)
			_set_arms(-1.4, -1.4)
			if torso:
				torso.rotation.x = -0.25
			if mode_t > 1.1:
				mode = Mode.APPROACH
				mode_t = 0.0
				if torso:
					torso.rotation.x = 0.0
		Mode.APPROACH:
			spd = APPROACH_SPD
			if outside_nest:
				target = Vector3(player_pos.x, 0, player_pos.z)
			else:
				var h := _nearest_hole(player_pos)
				target = Vector3(h.x + 1.05, 0, h.z)
			var pump := sin(Time.get_ticks_msec() * 0.012)
			_set_arms(-0.7 + pump * 0.5, -0.7 - pump * 0.5)
			if outside_nest and dist_flat < GRAB_RANGE and grab_cd <= 0.0:
				mode = Mode.GRAB_WINDUP
				grab_t = 0.0
				AudioFx.alert()
		Mode.GRAB_WINDUP:
			spd = 0.15
			target = Vector3(player_pos.x, 0, player_pos.z) if outside_nest else global_position
			_face_player(player_pos)
			grab_t += delta
			var wind := clampf(grab_t / 1.05, 0.0, 1.0)
			if hips:
				hips.position.y = lerpf(0.52, 0.28, wind)
			if torso:
				torso.rotation.x = lerpf(0.0, 0.55, wind)
			var pitch := lerpf(-0.1, -2.1, wind)
			var yaw_spread := lerpf(0.2, 0.75, wind)
			if arm_r:
				arm_r.rotation = Vector3(pitch, -yaw_spread, lerpf(0.0, 0.5, wind))
			if arm_l:
				arm_l.rotation = Vector3(pitch, yaw_spread, lerpf(0.0, -0.5, wind))
			if grab_t >= 1.05:
				mode = Mode.GRAB_STRIKE
				grab_t = 0.0
				AudioFx.grab_whoosh()
		Mode.GRAB_STRIKE:
			spd = 0.08
			_face_player(player_pos)
			grab_t += delta
			var clap := clampf(grab_t / 0.32, 0.0, 1.0)
			if arm_r:
				arm_r.rotation = Vector3(-2.15, lerpf(-0.75, -0.08, clap), 0.4)
			if arm_l:
				arm_l.rotation = Vector3(-2.15, lerpf(0.75, 0.08, clap), -0.4)
			if grab_t > 0.08 and grab_t < 0.45:
				if outside_nest and dist_flat < GRAB_STRIKE_RANGE:
					grab_player.emit()
					mode = Mode.CARRY
					mode_t = 0.0
					grab_t = 0.0
			if grab_t > 1.1 and mode == Mode.GRAB_STRIKE:
				grab_cd = 2.4
				mode = Mode.APPROACH if can_see else Mode.PATROL
				mode_t = 0.0
				_reset_pose()
		Mode.CARRY:
			spd = CARRY_SPD
			target = Vector3(-2.5, 0, -2.5)
			if hips:
				hips.position.y = 0.52
			if torso:
				torso.rotation.x = -0.15
			if arm_r:
				arm_r.rotation = Vector3(-1.2, -0.25, 0.3)
			if arm_l:
				arm_l.rotation = Vector3(-1.2, 0.25, -0.3)
			if mode_t > 3.2 or global_position.distance_to(target) < 0.55:
				carry_rat_done.emit()
				grab_cd = 3.0
				mode = Mode.PATROL
				mode_t = 0.0
				_reset_pose()
		Mode.PLACE:
			spd = PLACE_SPD
			target = Vector3(-2.8, 0, -3.0)
			if global_position.distance_to(target) < 0.55:
				spd = 0.0
				place_t += delta
				var plant := clampf(place_t / 1.4, 0.0, 1.0)
				if hips:
					hips.position.y = lerpf(0.52, 0.22, minf(plant * 2.0, 1.0))
				if torso:
					torso.rotation.x = lerpf(0.0, 0.65, minf(plant * 1.5, 1.0))
				if arm_r:
					arm_r.rotation = Vector3(lerpf(-0.3, -2.3, plant), -0.2, 0.2)
				if arm_l:
					arm_l.rotation = Vector3(lerpf(-0.2, -0.6, plant), 0.3, 0.0)
				if place_t >= 1.4:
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
			step_t = 0.55 if mode == Mode.APPROACH or mode == Mode.CARRY else 0.72
	else:
		velocity = Vector3.ZERO


func _reset_pose() -> void:
	_set_arms(0.0, 0.0)
	if hips:
		hips.position.y = 0.52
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
	var swing := sin(Time.get_ticks_msec() * 0.0018) * 0.28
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
