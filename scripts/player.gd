extends CharacterBody3D
class_name Player

signal shot
signal interact
signal died_request
signal stamina_changed(value: float, maximum: float)
signal capture_finished

const SPEED := 1.05
const SPRINT_SPEED := 1.85
const ACCEL := 10.0
const FRICTION := 12.0
const JUMP_VELOCITY := 3.6
const GRAVITY := 16.0
const MOUSE_SENS := 0.0035
const PITCH_MIN := -1.22173
const PITCH_MAX := 1.22173
const PLAYER_H := 0.36
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 32.0
const STAMINA_REGEN := 22.0
const RAT_LAYER := 2

@onready var camera: Camera3D = $Camera3D
@onready var gun: Node3D = $Camera3D/Gun
@onready var muzzle: Marker3D = $Camera3D/Gun/Muzzle

var can_control := false
var mouse_freed := false
var shoot_cd := 0.0
var recoil := 0.0
var bob_phase := 0.0
var foot_t := 0.0
var invuln := 0.0
var pistol_armed := false
var stamina := STAMINA_MAX
var _was_armed := false
var _yaw := 0.0
var _pitch := 0.0
var captured := false
var _carry_anchor: Node3D = null
var rat_body: Node3D
var _vert_vel := 0.0
var _airborne := false

func _ready() -> void:
	add_to_group("player")
	process_mode = Node.PROCESS_MODE_ALWAYS
	position.y = PLAYER_H
	_yaw = rotation.y
	_pitch = 0.0
	_ensure_action("interact", KEY_E)
	_ensure_action("sprint", KEY_SHIFT)
	_ensure_action("jump", KEY_SPACE)
	# Shoot is mouse-only (Space is jump) — strip Space from shoot if present
	_ensure_shoot_mouse_only()
	if camera:
		camera.current = true
		camera.cull_mask = camera.cull_mask & ~(1 << (RAT_LAYER - 1))
	if gun:
		gun.visible = false
	_build_rat_body()


func _ensure_shoot_mouse_only() -> void:
	if not InputMap.has_action("shoot"):
		InputMap.add_action("shoot")
	for ev in InputMap.action_get_events("shoot"):
		if ev is InputEventKey:
			InputMap.action_erase_event("shoot", ev)
	var has_mouse := false
	for ev2 in InputMap.action_get_events("shoot"):
		if ev2 is InputEventMouseButton and (ev2 as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			has_mouse = true
	if not has_mouse:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("shoot", mb)


func _build_rat_body() -> void:
	rat_body = Node3D.new()
	rat_body.name = "RatBody"
	add_child(rat_body)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.95, 0.94, 0.92)
	fur.roughness = 0.7
	var torso := MeshInstance3D.new()
	torso.mesh = CapsuleMesh.new()
	(torso.mesh as CapsuleMesh).radius = 0.07
	(torso.mesh as CapsuleMesh).height = 0.22
	torso.material_override = fur
	torso.rotation.x = deg_to_rad(90)
	torso.position = Vector3(0, -0.02, 0.06)
	torso.layers = 1 << (RAT_LAYER - 1)
	rat_body.add_child(torso)
	var head := MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	(head.mesh as SphereMesh).radius = 0.055
	head.material_override = fur
	head.position = Vector3(0, 0.02, -0.1)
	head.layers = 1 << (RAT_LAYER - 1)
	rat_body.add_child(head)
	var ear_m := StandardMaterial3D.new()
	ear_m.albedo_color = Color(0.92, 0.75, 0.78)
	for side in [-1, 1]:
		var ear := MeshInstance3D.new()
		ear.mesh = SphereMesh.new()
		(ear.mesh as SphereMesh).radius = 0.025
		ear.scale = Vector3(1.0, 1.2, 0.4)
		ear.material_override = ear_m
		ear.position = Vector3(0.035 * side, 0.06, -0.08)
		ear.layers = 1 << (RAT_LAYER - 1)
		rat_body.add_child(ear)
	var tail := MeshInstance3D.new()
	tail.mesh = CapsuleMesh.new()
	(tail.mesh as CapsuleMesh).radius = 0.012
	(tail.mesh as CapsuleMesh).height = 0.18
	tail.material_override = ear_m
	tail.rotation.x = deg_to_rad(70)
	tail.position = Vector3(0, -0.02, 0.18)
	tail.layers = 1 << (RAT_LAYER - 1)
	rat_body.add_child(tail)


func _ensure_action(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var has := false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == keycode:
			has = true
			break
	if not has:
		var key := InputEventKey.new()
		key.physical_keycode = keycode
		InputMap.action_add_event(action, key)


func set_playing(active: bool) -> void:
	can_control = active
	captured = false
	_carry_anchor = null
	_airborne = false
	_vert_vel = 0.0
	if active:
		mouse_freed = false
		_yaw = rotation.y
		_pitch = 0.0
		if camera:
			camera.current = true
			camera.rotation = Vector3.ZERO
		global_position.y = PLAYER_H
		call_deferred("capture_mouse")
	else:
		mouse_freed = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		velocity = Vector3.ZERO
		set_pistol_armed(false)


func begin_capture(anchor: Node3D) -> void:
	captured = true
	can_control = false
	_carry_anchor = anchor
	_airborne = false
	_vert_vel = 0.0
	mouse_freed = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	set_pistol_armed(false)
	velocity = Vector3.ZERO


## Always clears capture and optionally restores full control + mouse look.
func end_capture(restore_control: bool = true) -> void:
	captured = false
	_carry_anchor = null
	_airborne = false
	_vert_vel = 0.0
	if restore_control:
		can_control = true
		mouse_freed = false
		_yaw = rotation.y
		_pitch = 0.0
		if camera:
			camera.rotation = Vector3.ZERO
			camera.current = true
		global_position.y = PLAYER_H
		call_deferred("capture_mouse")
	capture_finished.emit()


func capture_mouse() -> void:
	if not can_control or captured:
		return
	mouse_freed = false
	var vp := get_viewport()
	if vp:
		vp.gui_release_focus()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func set_pistol_armed(armed: bool) -> void:
	pistol_armed = armed
	if gun:
		gun.visible = armed
	if armed and not _was_armed:
		AudioFx.draw_gun()
	elif not armed and _was_armed:
		AudioFx.holster()
	_was_armed = armed


func _apply_look(dx: float, dy: float) -> void:
	if camera == null or captured:
		return
	_yaw -= dx * MOUSE_SENS
	_pitch -= dy * MOUSE_SENS
	_pitch = clampf(_pitch, PITCH_MIN, PITCH_MAX)
	rotation.y = _yaw
	camera.rotation.x = _pitch
	camera.rotation.y = 0.0
	camera.rotation.z = 0.0


func _input(event: InputEvent) -> void:
	if captured or not can_control:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.relative.x != 0.0 or motion.relative.y != 0.0:
			_apply_look(motion.relative.x, motion.relative.y)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		mouse_freed = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("jump"):
		_try_jump()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or mouse_freed:
				capture_mouse()
			else:
				try_shoot()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		interact.emit()
		get_viewport().set_input_as_handled()


func _try_jump() -> void:
	if captured or not can_control or _airborne:
		return
	_airborne = true
	_vert_vel = JUMP_VELOCITY


func try_shoot() -> void:
	if not can_control or not pistol_armed or shoot_cd > 0.0 or captured:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return
	shoot_cd = 0.28
	recoil = 1.0
	AudioFx.shoot()
	shot.emit()
	_hitscan_dishes()
	var blast_scene: PackedScene = preload("res://scenes/blast.tscn")
	var blast: Node3D = blast_scene.instantiate()
	get_tree().current_scene.add_child(blast)
	blast.global_position = muzzle.global_position
	var aim := -camera.global_transform.basis.z
	if aim.length_squared() > 0.001:
		blast.look_at(muzzle.global_position + aim, Vector3.UP)
	if blast.has_method("launch"):
		blast.launch(aim)


func _hitscan_dishes() -> void:
	var space := get_world_3d().direct_space_state
	if space == null or camera == null:
		return
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z) * 6.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 4
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var col: Object = hit.collider
	if col and col.has_method("take_hit"):
		col.take_hit()
	elif col and col.get_parent() and col.get_parent().has_method("take_hit"):
		col.get_parent().take_hit()


func hurt_knockback() -> void:
	if captured:
		return
	invuln = 1.4
	var back := -global_transform.basis.z
	back.y = 0.0
	back = back.normalized() * -0.65
	global_position += back
	AudioFx.hurt()


func _process(_delta: float) -> void:
	if captured and _carry_anchor and is_instance_valid(_carry_anchor):
		global_position = _carry_anchor.global_position + Vector3(0, -0.15, 0)
		return
	if can_control and not mouse_freed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if camera and not camera.current:
			camera.current = true


func _physics_process(delta: float) -> void:
	shoot_cd = maxf(0.0, shoot_cd - delta)
	recoil = maxf(0.0, recoil - delta * 5.5)
	invuln = maxf(0.0, invuln - delta)
	if gun and pistol_armed:
		gun.position = Vector3(0.22, -0.16, -0.34)
		gun.rotation_degrees = Vector3(-2.0 - recoil * 10.0, 6.0, 8.0)
		gun.position.z += recoil * 0.07

	if captured:
		return
	if not can_control:
		return

	# Jump / gravity (Space). Click shoots separately.
	if _airborne:
		_vert_vel -= GRAVITY * delta
		global_position.y += _vert_vel * delta
		if global_position.y <= PLAYER_H:
			global_position.y = PLAYER_H
			_vert_vel = 0.0
			_airborne = false
	else:
		global_position.y = PLAYER_H

	if pistol_armed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		try_shoot()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var moving := wish.length() > 0.01
	var wants_sprint := Input.is_action_pressed("sprint") and moving and stamina > 1.0 and not _airborne
	if wants_sprint:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		if stamina <= 0.0:
			wants_sprint = false
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	stamina_changed.emit(stamina, STAMINA_MAX)

	var speed := SPRINT_SPEED if wants_sprint else SPEED
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if moving:
		horiz = horiz.move_toward(wish * speed, ACCEL * delta)
		bob_phase += delta * (9.0 + horiz.length())
		if not _airborne:
			camera.position.y = sin(bob_phase) * (0.018 if wants_sprint else 0.012)
		if gun and pistol_armed:
			gun.position.x = 0.22 + cos(bob_phase * 0.5) * 0.006
		foot_t -= delta
		if foot_t <= 0.0 and not _airborne:
			AudioFx.foot()
			foot_t = 0.26 if wants_sprint else 0.34
	else:
		horiz = horiz.move_toward(Vector3.ZERO, FRICTION * delta)
		if not _airborne:
			camera.position.y = move_toward(camera.position.y, 0.0, delta * 0.2)
	velocity.x = horiz.x
	velocity.z = horiz.z
	velocity.y = 0.0
	move_and_slide()
	if not _airborne:
		global_position.y = PLAYER_H
	rotation.y = _yaw
	if invuln > 1.1:
		camera.fov = lerpf(camera.fov, 82.0, 1.0 - exp(-8.0 * delta))
	elif wants_sprint:
		camera.fov = lerpf(camera.fov, 80.0, 1.0 - exp(-6.0 * delta))
	else:
		camera.fov = lerpf(camera.fov, 76.0, 1.0 - exp(-6.0 * delta))
