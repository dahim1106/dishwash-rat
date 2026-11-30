extends CharacterBody3D
class_name Player

signal shot
signal interact
signal died_request
signal stamina_changed(value: float, maximum: float)

const SPEED := 3.2
const SPRINT_SPEED := 5.4
const ACCEL := 18.0
const FRICTION := 14.0
const MOUSE_SENS := 0.0022
const PLAYER_H := 0.36
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 32.0
const STAMINA_REGEN := 22.0

@onready var camera: Camera3D = $Camera3D
@onready var gun: Node3D = $Camera3D/Gun
@onready var muzzle: Marker3D = $Camera3D/Gun/Muzzle

var can_control := false
var shoot_cd := 0.0
var recoil := 0.0
var bob_phase := 0.0
var foot_t := 0.0
var invuln := 0.0
## Pistol drawn only during sink wash context (set by main).
var pistol_armed := false
var stamina := STAMINA_MAX
var _was_armed := false

func _ready() -> void:
	add_to_group("player")
	position.y = PLAYER_H
	_ensure_action("interact", KEY_E)
	_ensure_action("sprint", KEY_SHIFT)
	if camera:
		camera.current = true
	if gun:
		gun.visible = false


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
	if active:
		if camera:
			camera.current = true
		# Capture AFTER the Play button click finishes — same-frame capture often fails in editor/F5.
		call_deferred("_capture_mouse")
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		velocity = Vector3.ZERO
		set_pistol_armed(false)


func _capture_mouse() -> void:
	if not can_control:
		return
	var vp := get_viewport()
	if vp:
		vp.gui_release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Second pass next idle: some hosts (editor game view) need an extra frame.
	call_deferred("_ensure_captured")


func _ensure_captured() -> void:
	if can_control and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_pistol_armed(armed: bool) -> void:
	pistol_armed = armed
	if gun:
		gun.visible = armed
	if armed and not _was_armed:
		AudioFx.draw_gun()
	elif not armed and _was_armed:
		AudioFx.holster()
	_was_armed = armed


## Use _input (not _unhandled_input) so HUD Controls cannot swallow mouse motion.
func _input(event: InputEvent) -> void:
	if not can_control:
		return

	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var motion := event as InputEventMouseMotion
			rotate_y(-motion.relative.x * MOUSE_SENS)
			camera.rotate_x(-motion.relative.y * MOUSE_SENS)
			camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-70.0), deg_to_rad(70.0))
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_capture_mouse()
				get_viewport().set_input_as_handled()
			else:
				try_shoot()
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("shoot"):
		try_shoot()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		interact.emit()
		get_viewport().set_input_as_handled()


func try_shoot() -> void:
	if not can_control or not pistol_armed or shoot_cd > 0.0:
		return
	shoot_cd = 0.28
	recoil = 1.0
	AudioFx.shoot()
	shot.emit()
	var blast_scene: PackedScene = preload("res://scenes/blast.tscn")
	var blast: Node3D = blast_scene.instantiate()
	get_tree().current_scene.add_child(blast)
	blast.global_position = muzzle.global_position
	var aim := -camera.global_transform.basis.z
	if aim.length_squared() > 0.001:
		blast.look_at(muzzle.global_position + aim, Vector3.UP)
	if blast.has_method("launch"):
		blast.launch(aim)


func hurt_knockback() -> void:
	invuln = 1.4
	var back := -global_transform.basis.z
	back.y = 0.0
	back = back.normalized() * -0.65
	global_position += back
	AudioFx.hurt()


func _physics_process(delta: float) -> void:
	shoot_cd = maxf(0.0, shoot_cd - delta)
	recoil = maxf(0.0, recoil - delta * 5.5)
	invuln = maxf(0.0, invuln - delta)
	if gun and pistol_armed:
		# One-hand hold pose + recoil
		gun.position = Vector3(0.22, -0.16, -0.34)
		gun.rotation_degrees = Vector3(-2.0 - recoil * 10.0, 6.0, 8.0)
		gun.position.z += recoil * 0.07
	if not can_control:
		return

	if pistol_armed and Input.is_action_pressed("shoot"):
		try_shoot()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var moving := wish.length() > 0.01
	var wants_sprint := Input.is_action_pressed("sprint") and moving and stamina > 1.0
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
		bob_phase += delta * (9.0 + horiz.length() * (1.35 if wants_sprint else 1.0))
		camera.position.y = sin(bob_phase) * (0.018 if wants_sprint else 0.012)
		if gun and pistol_armed:
			gun.position.x = 0.22 + cos(bob_phase * 0.5) * 0.006
		foot_t -= delta
		if foot_t <= 0.0:
			AudioFx.foot()
			foot_t = 0.26 if wants_sprint else 0.34
	else:
		horiz = horiz.move_toward(Vector3.ZERO, FRICTION * delta)
		camera.position.y = move_toward(camera.position.y, 0.0, delta * 0.2)
	velocity.x = horiz.x
	velocity.z = horiz.z
	velocity.y = 0.0
	move_and_slide()
	global_position.y = PLAYER_H
	if invuln > 1.1:
		camera.fov = lerpf(camera.fov, 82.0, 1.0 - exp(-8.0 * delta))
	elif wants_sprint:
		camera.fov = lerpf(camera.fov, 80.0, 1.0 - exp(-6.0 * delta))
	else:
		camera.fov = lerpf(camera.fov, 76.0, 1.0 - exp(-6.0 * delta))
