extends CharacterBody3D
class_name Player

signal shot
signal interact
signal died_request
signal stamina_changed(value: float, maximum: float)

const SPEED := 1.05 ## rat-scale walk
const SPRINT_SPEED := 1.85 ## rat-scale sprint
const ACCEL := 10.0
const FRICTION := 12.0
## Radians per pixel — tuned for Godot 4.7 editor + exported window.
const MOUSE_SENS := 0.0035
const PITCH_MIN := -1.22173 ## ~-70 deg
const PITCH_MAX := 1.22173
const PLAYER_H := 0.36
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 32.0
const STAMINA_REGEN := 22.0

@onready var camera: Camera3D = $Camera3D
@onready var gun: Node3D = $Camera3D/Gun
@onready var muzzle: Marker3D = $Camera3D/Gun/Muzzle

var can_control := false
## After Esc, stop auto re-capture until the player clicks.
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

func _ready() -> void:
	add_to_group("player")
	process_mode = Node.PROCESS_MODE_ALWAYS
	position.y = PLAYER_H
	_yaw = rotation.y
	_pitch = 0.0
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
		mouse_freed = false
		_yaw = rotation.y
		_pitch = camera.rotation.x if camera else 0.0
		if camera:
			camera.current = true
		# Same-frame capture after PLAY often fails — defer + per-frame retry.
		call_deferred("capture_mouse")
	else:
		mouse_freed = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		velocity = Vector3.ZERO
		set_pistol_armed(false)


func capture_mouse() -> void:
	if not can_control:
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
	if camera == null:
		return
	_yaw -= dx * MOUSE_SENS
	_pitch -= dy * MOUSE_SENS
	_pitch = clampf(_pitch, PITCH_MIN, PITCH_MAX)
	rotation.y = _yaw
	camera.rotation.x = _pitch
	camera.rotation.y = 0.0
	camera.rotation.z = 0.0


## _input runs before GUI; do not gate look on capture (relative still works).
func _input(event: InputEvent) -> void:
	if not can_control:
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		# Prefer relative; fall back to absolute delta if relative is zeroed (rare hosts).
		var dx := motion.relative.x
		var dy := motion.relative.y
		if dx != 0.0 or dy != 0.0:
			_apply_look(dx, dy)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		mouse_freed = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or mouse_freed:
				capture_mouse()
				get_viewport().set_input_as_handled()
			else:
				try_shoot()
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("shoot"):
		# Space / other shoot bindings (not LMB — handled above)
		if not (event is InputEventMouseButton):
			try_shoot()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		interact.emit()
		get_viewport().set_input_as_handled()


func try_shoot() -> void:
	if not can_control or not pistol_armed or shoot_cd > 0.0:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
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


func _process(_delta: float) -> void:
	# Every-frame capture retry while playing (skip after Esc until click).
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
	# Keep yaw authoritative (move_and_slide shouldn't touch it, but sync).
	rotation.y = _yaw
	if invuln > 1.1:
		camera.fov = lerpf(camera.fov, 82.0, 1.0 - exp(-8.0 * delta))
	elif wants_sprint:
		camera.fov = lerpf(camera.fov, 80.0, 1.0 - exp(-6.0 * delta))
	else:
		camera.fov = lerpf(camera.fov, 76.0, 1.0 - exp(-6.0 * delta))
