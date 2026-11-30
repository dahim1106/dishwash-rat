extends CharacterBody3D
class_name Player

signal shot
signal interact
signal died_request

const SPEED := 3.2
const ACCEL := 18.0
const FRICTION := 14.0
const MOUSE_SENS := 0.0022
const PLAYER_H := 0.36

@onready var camera: Camera3D = $Camera3D
@onready var gun: Node3D = $Camera3D/Gun
@onready var muzzle: Marker3D = $Camera3D/Gun/Muzzle

var can_control := false
var shoot_cd := 0.0
var recoil := 0.0
var bob_phase := 0.0
var foot_t := 0.0
var invuln := 0.0

func _ready() -> void:
	add_to_group("player")
	position.y = PLAYER_H
	# Interact action if missing
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		InputMap.action_add_event("interact", key)


func set_playing(active: bool) -> void:
	can_control = active
	if active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		velocity = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not can_control:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		camera.rotate_x(-event.relative.y * MOUSE_SENS)
		camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-70.0), deg_to_rad(70.0))
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			try_shoot()
	if event.is_action_pressed("shoot"):
		try_shoot()
	if event.is_action_pressed("interact"):
		interact.emit()


func try_shoot() -> void:
	if not can_control or shoot_cd > 0.0:
		return
	shoot_cd = 0.22
	recoil = 1.0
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
	if gun:
		gun.position.z = recoil * 0.08
		gun.rotation.x = -recoil * 0.18
	if not can_control:
		return
	if Input.is_action_pressed("shoot"):
		try_shoot()
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if wish.length() > 0.01:
		horiz = horiz.move_toward(wish * SPEED, ACCEL * delta)
		bob_phase += delta * (9.0 + horiz.length())
		camera.position.y = sin(bob_phase) * 0.012
		if gun:
			gun.position.x = cos(bob_phase * 0.5) * 0.006
		foot_t -= delta
		if foot_t <= 0.0:
			AudioFx.foot()
			foot_t = 0.34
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
	else:
		camera.fov = lerpf(camera.fov, 76.0, 1.0 - exp(-6.0 * delta))
