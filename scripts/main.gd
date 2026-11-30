extends Node3D
## 설거'쥐' — Godot 4 FP prototype. Builds the plank house & game loop.

enum State { START, PLAYING, OVER }

const FLAVORS := ["치즈 덫이 딱!", "인간의 큰 손이…", "끈끈이에 발 묶임", "설거지하다 들켰다"]

@onready var world: Node3D = $World
@onready var ui: CanvasLayer = $UI

var state: State = State.START
var score := 0
var lives := 3
var combo := 0
var dish_timer := 0.0
var player: CharacterBody3D
var human: CharacterBody3D
var dishes_root: Node3D
var traps_root: Node3D
var hole_positions: Array[Vector3] = []
var mat_plank: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_beam: StandardMaterial3D
var mat_trim: StandardMaterial3D
var mat_outside: StandardMaterial3D
var mat_kitchen: StandardMaterial3D

func _ready() -> void:
	_make_materials()
	_build_lights()
	_build_house()
	_build_kitchen()
	_spawn_player()
	_spawn_human()
	dishes_root = Node3D.new()
	dishes_root.name = "Dishes"
	world.add_child(dishes_root)
	traps_root = Node3D.new()
	traps_root.name = "Traps"
	world.add_child(traps_root)
	ui.play_pressed.connect(_start_game)
	ui.restart_pressed.connect(_start_game)
	for i in 6:
		_spawn_dish(i < 4)


func _make_materials() -> void:
	mat_plank = StandardMaterial3D.new()
	mat_plank.albedo_color = Color(0.94, 0.91, 0.86)
	mat_plank.roughness = 0.85
	mat_floor = StandardMaterial3D.new()
	mat_floor.albedo_color = Color(0.88, 0.82, 0.72)
	mat_floor.roughness = 0.9
	mat_beam = StandardMaterial3D.new()
	mat_beam.albedo_color = Color(0.85, 0.78, 0.68)
	mat_trim = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.9, 0.85, 0.76)
	mat_outside = StandardMaterial3D.new()
	mat_outside.albedo_color = Color(0.56, 0.68, 0.5)
	mat_kitchen = StandardMaterial3D.new()
	mat_kitchen.albedo_color = Color(0.82, 0.86, 0.88)
	mat_kitchen.metallic = 0.2


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)
	(parent if parent else world).add_child(body)
	return mi


func _box_visual(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	world.add_child(mi)
	return mi


func _build_lights() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.76, 0.84, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env_node.environment = env
	world.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 35, 0)
	world.add_child(sun)
	for p in [Vector3(-3.5, 2.6, 2), Vector3(3.2, 2.6, -1), Vector3(0.5, 2.55, 5)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.85, 0.62)
		lamp.light_energy = 0.75
		lamp.omni_range = 8.0
		lamp.shadow_enabled = true
		lamp.position = p
		world.add_child(lamp)
		var bulb := MeshInstance3D.new()
		bulb.mesh = SphereMesh.new()
		(bulb.mesh as SphereMesh).radius = 0.12
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(1.0, 0.9, 0.7)
		bm.emission_enabled = true
		bm.emission = Color(1.0, 0.8, 0.45)
		bm.emission_energy_multiplier = 2.0
		bulb.material_override = bm
		bulb.position = p
		world.add_child(bulb)


func _build_house() -> void:
	_box(Vector3(18, 0.22, 16), Vector3(0, -0.11, 1), mat_floor)
	_box(Vector3(18, 0.18, 16), Vector3(0, 3.35, 1), mat_plank)
	_box(Vector3(16, 0.16, 11), Vector3(0, -0.08, -12), mat_outside)

	# Walls
	_box(Vector3(18, 3.5, 0.4), Vector3(0, 1.65, 9), mat_plank)
	_box(Vector3(0.4, 3.5, 16), Vector3(9, 1.65, 1), mat_plank)
	# West with hole gap
	_box(Vector3(0.4, 3.5, 7.2), Vector3(-9, 1.65, 4.4), mat_plank)
	_box(Vector3(0.4, 3.5, 5.5), Vector3(-9, 1.65, -5.25), mat_plank)
	_box(Vector3(0.4, 2.2, 1.6), Vector3(-9, 2.4, -2), mat_plank)
	_box(Vector3(0.4, 0.22, 1.6), Vector3(-9, 0.11, -2), mat_plank)
	# South with three openings
	_box(Vector3(6.2, 3.5, 0.4), Vector3(-5.9, 1.65, -7), mat_plank)
	_box(Vector3(6.2, 3.5, 0.4), Vector3(5.9, 1.65, -7), mat_plank)
	_box(Vector3(5.6, 2.15, 0.4), Vector3(0, 2.42, -7), mat_plank)
	_box(Vector3(5.6, 0.22, 0.4), Vector3(0, 0.11, -7), mat_plank)
	_box(Vector3(0.28, 1.05, 0.4), Vector3(-0.95, 0.72, -7), mat_plank)
	_box(Vector3(0.28, 1.05, 0.4), Vector3(0.95, 0.72, -7), mat_plank)

	# Pantry divider
	_box(Vector3(0.35, 3.2, 6), Vector3(3.5, 1.6, 4.5), mat_plank)
	_box(Vector3(4, 3.2, 0.35), Vector3(5.5, 1.6, 1.5), mat_plank)

	# Beams
	for i in range(-3, 4):
		_box_visual(Vector3(0.22, 0.28, 15.5), Vector3(i * 2.2, 3.15, 1), mat_beam)
	for i in range(-2, 4):
		_box_visual(Vector3(17, 0.18, 0.2), Vector3(0, 3.18, i * 2.2), mat_beam)

	# Furniture
	_box(Vector3(1.4, 0.7, 0.9), Vector3(-5.5, 0.35, 5), mat_beam)
	_box(Vector3(0.9, 1.1, 0.9), Vector3(6.2, 0.55, 6.5), mat_beam)

	_build_hole_tunnel(Vector3(-1.9, 0.55, -7), 0.0)
	_build_hole_tunnel(Vector3(0, 0.58, -7), 0.0)
	_build_hole_tunnel(Vector3(1.9, 0.52, -7), 0.0)
	_build_hole_tunnel(Vector3(-9, 0.55, -2), PI * 0.5)


func _build_hole_tunnel(origin: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = Vector3(origin.x, 0, origin.z)
	g.rotation.y = yaw
	world.add_child(g)
	var open_w := 0.95
	var open_h := 0.85
	var depth := 1.0
	var cy := origin.y
	var tunnel_mat := StandardMaterial3D.new()
	tunnel_mat.albedo_color = Color(0.78, 0.7, 0.58)

	var parts := [
		[Vector3(open_w + 0.24, 0.12, depth), Vector3(0, cy + open_h * 0.5 + 0.06, -depth * 0.5)],
		[Vector3(open_w + 0.24, 0.12, depth), Vector3(0, cy - open_h * 0.5 - 0.06, -depth * 0.5)],
		[Vector3(0.12, open_h, depth), Vector3(-open_w * 0.5 - 0.06, cy, -depth * 0.5)],
		[Vector3(0.12, open_h, depth), Vector3(open_w * 0.5 + 0.06, cy, -depth * 0.5)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = p[0]
		mi.mesh = mesh
		mi.material_override = tunnel_mat
		mi.position = p[1]
		g.add_child(mi)

	# Frame strips
	for f in [
		[Vector3(open_w + 0.38, 0.14, 0.1), Vector3(0, cy + open_h * 0.5 + 0.07, 0.04)],
		[Vector3(open_w + 0.38, 0.14, 0.1), Vector3(0, cy - open_h * 0.5 - 0.07, 0.04)],
		[Vector3(0.14, open_h, 0.1), Vector3(-open_w * 0.5 - 0.07, cy, 0.04)],
		[Vector3(0.14, open_h, 0.1), Vector3(open_w * 0.5 + 0.07, cy, 0.04)],
	]:
		var mi2 := MeshInstance3D.new()
		var m2 := BoxMesh.new()
		m2.size = f[0]
		mi2.mesh = m2
		mi2.material_override = mat_trim
		mi2.position = f[1]
		g.add_child(mi2)

	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.95, 0.85)
	spot.light_energy = 2.2
	spot.spot_range = 14.0
	spot.spot_angle = 32.0
	spot.position = Vector3(0, cy + 0.8, -2.2)
	spot.rotation_degrees = Vector3(-20, 0, 0)
	g.add_child(spot)

	hole_positions.append(origin)


func _build_kitchen() -> void:
	_box(Vector3(7.5, 0.7, 1.5), Vector3(0, 0.35, -10.6), mat_kitchen)
	var rack_mat := StandardMaterial3D.new()
	rack_mat.albedo_color = Color(0.36, 0.29, 0.22)
	_box(Vector3(4.2, 0.1, 0.95), Vector3(0, 0.2, -8.15), rack_mat)
	var tile := StandardMaterial3D.new()
	tile.albedo_color = Color(0.9, 0.94, 0.92)
	_box_visual(Vector3(7.8, 1.3, 0.1), Vector3(0, 1.45, -11.3), tile)
	var kit := OmniLight3D.new()
	kit.light_energy = 0.9
	kit.omni_range = 12.0
	kit.position = Vector3(0, 2.2, -9.5)
	world.add_child(kit)


func _spawn_player() -> void:
	var ps: PackedScene = preload("res://scenes/player.tscn")
	player = ps.instantiate()
	world.add_child(player)
	player.global_position = Vector3(0, 0.36, 5.5)
	player.shot.connect(_on_player_shot)
	_style_gun(player)


func _style_gun(p: Node) -> void:
	var gun: Node3D = p.get_node("Camera3D/Gun")
	var body: MeshInstance3D = gun.get_node("Body")
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.11, 0.32)
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.44, 0.39)
	body.material_override = mat
	var barrel := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.028
	bm.bottom_radius = 0.034
	bm.height = 0.36
	barrel.mesh = bm
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0, 0.02, -0.28)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.16, 0.14, 0.11)
	bmat.metallic = 0.4
	barrel.material_override = bmat
	gun.add_child(barrel)
	var paw_mat := StandardMaterial3D.new()
	paw_mat.albedo_color = Color(0.96, 0.95, 0.93)
	for ox in [ -0.06, 0.08 ]:
		var paw := MeshInstance3D.new()
		paw.mesh = SphereMesh.new()
		(paw.mesh as SphereMesh).radius = 0.045
		paw.scale = Vector3(1.1, 0.75, 1.3)
		paw.position = Vector3(ox, -0.06, 0.08)
		paw.material_override = paw_mat
		gun.add_child(paw)


func _spawn_human() -> void:
	human = CharacterBody3D.new()
	human.set_script(preload("res://scripts/human.gd"))
	world.add_child(human)
	human.setup(player, hole_positions)
	human.place_trap.connect(_on_place_trap)
	human.grab_player.connect(_on_grab)


func _spawn_dish(prefer_rack: bool = true) -> void:
	var dish := Area3D.new()
	dish.set_script(preload("res://scripts/dish.gd"))
	dishes_root.add_child(dish)
	var kinds := [0, 1, 2]
	var k: int = kinds[randi() % 3]
	var pos: Vector3
	if prefer_rack:
		pos = Vector3(randf_range(-1.6, 1.6), 0.45, randf_range(-8.3, -7.95))
	else:
		pos = Vector3(randf_range(-2.8, 2.8), 0.9, randf_range(-10.6, -10.2))
	dish.setup(k, pos)
	dish.cleaned.connect(_on_dish_cleaned)


func _on_dish_cleaned(points: int) -> void:
	combo += 1
	var gain := points + mini(50, (combo - 1) * 8)
	score += gain
	ui.set_score(score)
	ui.toast("+%d%s" % [gain, "  %dCOMBO" % combo if combo > 1 else ""])


func _on_player_shot() -> void:
	if player == null:
		return
	for h in hole_positions:
		if player.global_position.distance_to(h) < 1.8 and human:
			human.notify_shot_near_hole()
			ui.alert("들켰다!")
			break


func _on_place_trap(kind: int, pos: Vector3) -> void:
	if traps_root.get_child_count() > 7:
		traps_root.get_child(0).queue_free()
	var trap := Area3D.new()
	trap.set_script(preload("res://scripts/trap.gd"))
	traps_root.add_child(trap)
	trap.setup(kind, pos)
	trap.caught.connect(_on_trap_caught)
	ui.toast("치즈 덫!" if kind == 0 else "끈끈이!")


func _on_trap_caught(_kind: int) -> void:
	_hurt("덫!")


func _on_grab() -> void:
	_hurt("큰 손!")


func _hurt(reason: String) -> void:
	if state != State.PLAYING:
		return
	if player and player.invuln > 0.0:
		return
	lives -= 1
	combo = 0
	ui.set_lives(lives)
	ui.toast(reason)
	if player:
		player.hurt_knockback()
	if lives <= 0:
		_game_over()


func _start_game() -> void:
	score = 0
	lives = 3
	combo = 0
	ui.set_score(0)
	ui.set_lives(3)
	ui.show_playing()
	state = State.PLAYING
	for c in dishes_root.get_children():
		c.queue_free()
	for c in traps_root.get_children():
		c.queue_free()
	if player:
		player.global_position = Vector3(0, 0.36, 5.5)
		player.rotation = Vector3.ZERO
		player.set_playing(true)
	if human:
		human.global_position = Vector3(3.2, 0, -9.8)
		human.mode = 0
	for i in 7:
		_spawn_dish(i < 5)


func _game_over() -> void:
	state = State.OVER
	if player:
		player.set_playing(false)
	ui.show_game_over(score, FLAVORS[randi() % FLAVORS.size()])


func _process(delta: float) -> void:
	if state == State.START and player:
		var t := Time.get_ticks_msec() * 0.001
		player.global_position = Vector3(sin(t * 0.35) * 0.4, 0.36, 4.8)
		player.rotation.y = -0.35 + sin(t * 0.25) * 0.08
	if state != State.PLAYING:
		return
	if Input.is_action_just_pressed("toggle_mute"):
		AudioFx.toggle_mute()
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		ui.set_lock_hint(true)
	else:
		ui.set_lock_hint(false)

	dish_timer -= delta
	var on_rack := 0
	for d in dishes_root.get_children():
		if d.global_position.z > -9.0:
			on_rack += 1
	if on_rack < 4 and dish_timer <= 0.0:
		_spawn_dish(true)
		dish_timer = 0.9
	elif dishes_root.get_child_count() < 8 and dish_timer <= 0.0:
		_spawn_dish(randf() < 0.7)
		dish_timer = 2.2
