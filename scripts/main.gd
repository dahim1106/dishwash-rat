extends Node3D
## 설거'쥐' — photoreal nested rat-house FP (Godot 4).

enum State { START, PLAYING, OVER }

const FLAVORS := ["치즈 덫이 딱!", "인간의 큰 손이…", "끈끈이에 발 묶임", "설거지하다 들켰다"]
const PLAYER_SPAWN := Vector3(0.0, 0.36, 5.2) # living room of rat house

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

var mat_white_wood: StandardMaterial3D
var mat_oak: StandardMaterial3D
var mat_beam: StandardMaterial3D
var mat_plaster: StandardMaterial3D
var mat_tile: StandardMaterial3D
var mat_rug: StandardMaterial3D
var mat_steel: StandardMaterial3D
var mat_outside: StandardMaterial3D

func _ready() -> void:
	_make_materials()
	_build_lights()
	_build_human_house()
	_build_rat_home()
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
	mat_white_wood = PbrFactory.wood_painted_white()
	mat_oak = PbrFactory.wood_oak_floor()
	mat_beam = PbrFactory.wood_beam()
	mat_plaster = PbrFactory.plaster_interior()
	mat_tile = PbrFactory.ceramic_tile()
	mat_rug = PbrFactory.fabric_rug()
	mat_steel = PbrFactory.stainless()
	mat_outside = StandardMaterial3D.new()
	mat_outside.albedo_color = Color(0.42, 0.48, 0.38)
	mat_outside.roughness = 0.95


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = null, collide: bool = true) -> Node3D:
	if collide:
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
		return body
	else:
		var mi2 := MeshInstance3D.new()
		var mesh2 := BoxMesh.new()
		mesh2.size = size
		mi2.mesh = mesh2
		mi2.material_override = mat
		mi2.position = pos
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(parent if parent else world).add_child(mi2)
		return mi2


func _build_lights() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.15
	env_node.environment = env
	world.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.rotation_degrees = Vector3(-48, 40, 0)
	world.add_child(sun)

	# Human-house ceiling cans
	for p in [Vector3(-4, 3.1, 4), Vector3(4, 3.1, 4), Vector3(0, 3.1, -2), Vector3(0, 3.1, 6)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.92, 0.78)
		lamp.light_energy = 0.55
		lamp.omni_range = 7.0
		lamp.shadow_enabled = true
		lamp.position = p
		world.add_child(lamp)

	# Warm lamps inside rat home rooms
	for p in [Vector3(0.2, 0.85, 5.0), Vector3(-1.6, 0.85, 6.4), Vector3(1.5, 0.85, 6.5)]:
		var rl := OmniLight3D.new()
		rl.light_color = Color(1.0, 0.82, 0.55)
		rl.light_energy = 0.85
		rl.omni_range = 3.2
		rl.shadow_enabled = true
		rl.position = p
		world.add_child(rl)
		var shade := MeshInstance3D.new()
		shade.mesh = CylinderMesh.new()
		(shade.mesh as CylinderMesh).top_radius = 0.08
		(shade.mesh as CylinderMesh).bottom_radius = 0.12
		(shade.mesh as CylinderMesh).height = 0.1
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.95, 0.9, 0.8)
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.85, 0.55)
		sm.emission_energy_multiplier = 1.2
		shade.material_override = sm
		shade.position = p + Vector3(0, 0.05, 0)
		world.add_child(shade)


func _build_human_house() -> void:
	# Large white wooden outer house (human scale)
	_box(Vector3(22, 0.25, 20), Vector3(0, -0.125, 0), mat_oak) # floor
	_box(Vector3(22, 0.2, 20), Vector3(0, 3.5, 0), mat_white_wood) # ceiling
	# Exterior walls
	_box(Vector3(22, 3.6, 0.45), Vector3(0, 1.7, 10), mat_white_wood) # north
	_box(Vector3(0.45, 3.6, 20), Vector3(11, 1.7, 0), mat_white_wood) # east
	_box(Vector3(0.45, 3.6, 20), Vector3(-11, 1.7, 0), mat_white_wood) # west
	# South wall of human house: open toward kitchen wing (visual beams only at sides)
	_box(Vector3(7, 3.6, 0.45), Vector3(-7.5, 1.7, -10), mat_white_wood)
	_box(Vector3(7, 3.6, 0.45), Vector3(7.5, 1.7, -10), mat_white_wood)
	_box(Vector3(8, 1.8, 0.45), Vector3(0, 2.7, -10), mat_white_wood) # lintel over kitchen opening

	# Ceiling beams (human house)
	for i in range(-4, 5):
		_box(Vector3(0.2, 0.25, 19), Vector3(i * 2.2, 3.3, 0), mat_beam, null, false)
	for i in range(-4, 5):
		_box(Vector3(21, 0.16, 0.18), Vector3(0, 3.32, i * 2.0), mat_beam, null, false)

	# Human furniture (scale contrast vs rat home)
	_box(Vector3(2.2, 0.9, 1.0), Vector3(-7, 0.45, 6), mat_beam) # cabinet
	_box(Vector3(1.2, 1.4, 1.2), Vector3(8, 0.7, 7), mat_beam) # fridge-ish
	_box(Vector3(3.0, 0.08, 1.4), Vector3(-6, 0.85, 3), mat_oak) # table top
	_box(Vector3(0.12, 0.8, 0.12), Vector3(-7.2, 0.4, 2.5), mat_beam)
	_box(Vector3(0.12, 0.8, 0.12), Vector3(-4.8, 0.4, 2.5), mat_beam)
	_box(Vector3(0.12, 0.8, 0.12), Vector3(-7.2, 0.4, 3.5), mat_beam)
	_box(Vector3(0.12, 0.8, 0.12), Vector3(-4.8, 0.4, 3.5), mat_beam)

	# Outdoor/kitchen apron ground
	_box(Vector3(16, 0.18, 8), Vector3(0, -0.09, -14), mat_outside)


## Nested rat home: multi-room layout scaled for a rat (ceiling ~1.05m).
## Floor plan (x across, z along):
##   Bedroom (-2..0, z 6.2..7.6) | Storage (0.3..2.2, z 6.2..7.6)
##   Hall (-2.4..-1.4, z 3.5..6.2) | Living ( -1.2..2.2, z 3.5..6.0)
##   Entry corridor to holes ( -2.0..2.0, z 2.0..3.5) with SOUTH holes at z≈2.0
func _build_rat_home() -> void:
	var rh := Node3D.new()
	rh.name = "RatHome"
	world.add_child(rh)

	var ceil_y := 1.05
	var wall_h := 1.0
	var t := 0.1 # wall thickness

	# Floors per room (slightly raised oak for nested read)
	_box(Vector3(4.6, 0.06, 5.8), Vector3(0.0, 0.03, 4.9), mat_oak, rh)
	# Living rug
	_box(Vector3(1.6, 0.02, 1.2), Vector3(0.3, 0.07, 4.7), mat_rug, rh, false)

	# Ceiling of rat home
	_box(Vector3(4.8, 0.08, 6.0), Vector3(0.0, ceil_y, 4.9), mat_white_wood, rh)

	# Outer shell walls of rat house (except south hole band)
	# North
	_box(Vector3(4.8, wall_h, t), Vector3(0.0, wall_h * 0.5, 7.75), mat_white_wood, rh)
	# East / West
	_box(Vector3(t, wall_h, 5.9), Vector3(2.35, wall_h * 0.5, 4.85), mat_white_wood, rh)
	_box(Vector3(t, wall_h, 5.9), Vector3(-2.35, wall_h * 0.5, 4.85), mat_white_wood, rh)

	# South wall with THREE passable holes (actual gaps in collision)
	_box(Vector3(1.15, wall_h, t), Vector3(-1.7, wall_h * 0.5, 2.05), mat_white_wood, rh)
	_box(Vector3(1.15, wall_h, t), Vector3(1.7, wall_h * 0.5, 2.05), mat_white_wood, rh)
	# lintel above holes
	_box(Vector3(2.2, 0.35, t), Vector3(0.0, 0.85, 2.05), mat_white_wood, rh)
	# baseboard under holes (low — player can step over / through)
	_box(Vector3(2.2, 0.08, t), Vector3(0.0, 0.04, 2.05), mat_white_wood, rh)
	# pillars between holes
	_box(Vector3(0.14, 0.7, t), Vector3(-0.55, 0.43, 2.05), mat_white_wood, rh)
	_box(Vector3(0.14, 0.7, t), Vector3(0.55, 0.43, 2.05), mat_white_wood, rh)

	# Interior partitions
	# Bedroom / living divider (with doorway)
	_box(Vector3(1.4, wall_h, t), Vector3(-1.6, wall_h * 0.5, 6.15), mat_plaster, rh)
	_box(Vector3(1.5, wall_h, t), Vector3(1.4, wall_h * 0.5, 6.15), mat_plaster, rh)
	_box(Vector3(0.9, 0.3, t), Vector3(0.0, 0.85, 6.15), mat_plaster, rh) # door lintel
	# Hall west wall
	_box(Vector3(t, wall_h, 2.5), Vector3(-1.35, wall_h * 0.5, 4.85), mat_plaster, rh)
	# Storage / bedroom split
	_box(Vector3(t, wall_h, 1.5), Vector3(0.15, wall_h * 0.5, 6.9), mat_plaster, rh)

	# Furniture (rat-scale)
	_box(Vector3(0.7, 0.25, 0.45), Vector3(-1.7, 0.2, 6.9), mat_beam, rh) # bed
	_box(Vector3(0.75, 0.06, 0.5), Vector3(-1.7, 0.34, 6.9), mat_rug, rh, false) # blanket
	_box(Vector3(0.35, 0.4, 0.3), Vector3(1.5, 0.28, 6.9), mat_beam, rh) # crate
	_box(Vector3(0.8, 0.08, 0.4), Vector3(0.6, 0.28, 4.3), mat_oak, rh) # coffee table
	_box(Vector3(0.55, 0.35, 0.35), Vector3(1.5, 0.25, 5.2), mat_beam, rh) # sofa block
	_box(Vector3(0.25, 0.45, 0.2), Vector3(-1.8, 0.3, 4.0), mat_beam, rh) # shelf

	# Tunnel sleeves through south holes (passable hollow — walls only, no center collision)
	_add_passable_hole(Vector3(-1.1, 0.42, 2.05), rh)
	_add_passable_hole(Vector3(0.0, 0.42, 2.05), rh)
	_add_passable_hole(Vector3(1.1, 0.42, 2.05), rh)

	# Daylight from kitchen side into holes
	for hx in [-1.1, 0.0, 1.1]:
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.95, 0.88)
		spot.light_energy = 2.4
		spot.spot_range = 8.0
		spot.spot_angle = 28.0
		spot.shadow_enabled = true
		spot.position = Vector3(hx, 0.9, 0.6)
		spot.rotation_degrees = Vector3(-15, 180, 0)
		rh.add_child(spot)


func _add_passable_hole(origin: Vector3, parent: Node) -> void:
	## Visual tunnel frame only — collision already gapped in south wall.
	var g := Node3D.new()
	g.position = origin
	parent.add_child(g)
	var frame := mat_beam
	var open_w := 0.85
	var open_h := 0.7
	var depth := 0.55
	# Hollow tunnel boards
	for part in [
		[Vector3(open_w + 0.16, 0.08, depth), Vector3(0, open_h * 0.5 + 0.04, -depth * 0.5)],
		[Vector3(open_w + 0.16, 0.08, depth), Vector3(0, -open_h * 0.5 - 0.04, -depth * 0.5)],
		[Vector3(0.08, open_h, depth), Vector3(-open_w * 0.5 - 0.04, 0, -depth * 0.5)],
		[Vector3(0.08, open_h, depth), Vector3(open_w * 0.5 + 0.04, 0, -depth * 0.5)],
	]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mi.mesh = mesh
		mi.material_override = frame
		mi.position = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		g.add_child(mi)
	# Outer trim
	for f in [
		[Vector3(open_w + 0.28, 0.1, 0.06), Vector3(0, open_h * 0.5 + 0.05, 0.03)],
		[Vector3(open_w + 0.28, 0.1, 0.06), Vector3(0, -open_h * 0.5 - 0.05, 0.03)],
		[Vector3(0.1, open_h, 0.06), Vector3(-open_w * 0.5 - 0.05, 0, 0.03)],
		[Vector3(0.1, open_h, 0.06), Vector3(open_w * 0.5 + 0.05, 0, 0.03)],
	]:
		var mi2 := MeshInstance3D.new()
		var m2 := BoxMesh.new()
		m2.size = f[0]
		mi2.mesh = m2
		mi2.material_override = mat_white_wood
		mi2.position = f[1]
		g.add_child(mi2)

	hole_positions.append(origin)


func _build_kitchen() -> void:
	_box(Vector3(8.0, 0.85, 1.6), Vector3(0, 0.42, -12.2), mat_steel)
	_box(Vector3(8.1, 0.06, 1.65), Vector3(0, 0.88, -12.2), mat_tile)
	# Near-hole dish rack on human floor just outside rat holes
	var rack_mat := StandardMaterial3D.new()
	rack_mat.albedo_color = Color(0.25, 0.22, 0.18)
	rack_mat.roughness = 0.7
	rack_mat.metallic = 0.15
	_box(Vector3(3.6, 0.08, 0.9), Vector3(0, 0.12, 0.9), rack_mat)
	_box(Vector3(8.2, 1.4, 0.08), Vector3(0, 1.6, -13.0), mat_tile, null, false)
	var sink := MeshInstance3D.new()
	sink.mesh = BoxMesh.new()
	(sink.mesh as BoxMesh).size = Vector3(1.4, 0.35, 0.85)
	sink.material_override = mat_steel
	sink.position = Vector3(2.5, 1.0, -12.1)
	world.add_child(sink)
	var kit := OmniLight3D.new()
	kit.light_color = Color(0.95, 0.97, 1.0)
	kit.light_energy = 1.0
	kit.omni_range = 10.0
	kit.shadow_enabled = true
	kit.position = Vector3(0, 2.4, -11.5)
	world.add_child(kit)


func _spawn_player() -> void:
	var ps: PackedScene = preload("res://scenes/player.tscn")
	player = ps.instantiate()
	world.add_child(player)
	player.global_position = PLAYER_SPAWN
	player.shot.connect(_on_player_shot)
	_build_pistol(player)


func _build_pistol(p: Node) -> void:
	## Realistic compact pistol FP viewmodel (slide / barrel / grip / trigger).
	var gun: Node3D = p.get_node("Camera3D/Gun")
	# Clear placeholder body mesh content by replacing
	var body: MeshInstance3D = gun.get_node("Body")
	for c in gun.get_children():
		if c != body and c.name != "Muzzle":
			c.queue_free()

	var metal: StandardMaterial3D = PbrFactory.metal_gun()
	var slide_mat: StandardMaterial3D = PbrFactory.metal_gun_slide()
	var grip_mat: StandardMaterial3D = PbrFactory.polymer_grip()

	# Frame
	body.mesh = BoxMesh.new()
	(body.mesh as BoxMesh).size = Vector3(0.055, 0.08, 0.22)
	body.material_override = metal
	body.position = Vector3(0, 0, 0)

	# Slide
	var slide := MeshInstance3D.new()
	slide.mesh = BoxMesh.new()
	(slide.mesh as BoxMesh).size = Vector3(0.052, 0.045, 0.2)
	slide.material_override = slide_mat
	slide.position = Vector3(0, 0.04, -0.02)
	gun.add_child(slide)

	# Barrel
	var barrel := MeshInstance3D.new()
	barrel.mesh = CylinderMesh.new()
	(barrel.mesh as CylinderMesh).top_radius = 0.012
	(barrel.mesh as CylinderMesh).bottom_radius = 0.014
	(barrel.mesh as CylinderMesh).height = 0.16
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0, 0.035, -0.2)
	barrel.material_override = metal
	gun.add_child(barrel)

	# Front sight
	var sight := MeshInstance3D.new()
	sight.mesh = BoxMesh.new()
	(sight.mesh as BoxMesh).size = Vector3(0.008, 0.018, 0.012)
	sight.material_override = metal
	sight.position = Vector3(0, 0.07, -0.16)
	gun.add_child(sight)

	# Grip
	var grip := MeshInstance3D.new()
	grip.mesh = BoxMesh.new()
	(grip.mesh as BoxMesh).size = Vector3(0.048, 0.12, 0.07)
	grip.material_override = grip_mat
	grip.position = Vector3(0, -0.08, 0.04)
	grip.rotation.x = deg_to_rad(12)
	gun.add_child(grip)

	# Trigger guard (simple box ring — torus looked oversized on first frame)
	var guard := MeshInstance3D.new()
	guard.mesh = BoxMesh.new()
	(guard.mesh as BoxMesh).size = Vector3(0.02, 0.045, 0.04)
	guard.material_override = metal
	guard.position = Vector3(0, -0.025, -0.015)
	gun.add_child(guard)

	# Mag
	var mag := MeshInstance3D.new()
	mag.mesh = BoxMesh.new()
	(mag.mesh as BoxMesh).size = Vector3(0.035, 0.08, 0.045)
	mag.material_override = metal
	mag.position = Vector3(0, -0.12, 0.02)
	gun.add_child(mag)

	# White rat paws holding grip
	var paw_mat := StandardMaterial3D.new()
	paw_mat.albedo_color = Color(0.93, 0.9, 0.86)
	paw_mat.roughness = 0.55
	var paw_l := MeshInstance3D.new()
	paw_l.mesh = SphereMesh.new()
	(paw_l.mesh as SphereMesh).radius = 0.035
	paw_l.scale = Vector3(1.0, 0.7, 1.2)
	paw_l.position = Vector3(-0.04, -0.1, 0.02)
	paw_l.material_override = paw_mat
	gun.add_child(paw_l)
	var paw_r := paw_l.duplicate()
	paw_r.position = Vector3(0.045, -0.08, -0.01)
	gun.add_child(paw_r)

	# Muzzle tip further out
	var muzzle: Marker3D = gun.get_node("Muzzle")
	muzzle.position = Vector3(0, 0.035, -0.3)

	# Slight pistol hold pose
	gun.position = Vector3(0.16, -0.14, -0.32)
	gun.rotation_degrees = Vector3(2, 0, 2)


func _spawn_human() -> void:
	human = CharacterBody3D.new()
	human.set_script(preload("res://scripts/human.gd"))
	world.add_child(human)
	human.setup(player, hole_positions)
	human.place_trap.connect(_on_place_trap)
	human.grab_player.connect(_on_grab)
	# Keep human on kitchen / outside rat house
	human.global_position = Vector3(2.5, 0, -0.5)


func _spawn_dish(prefer_rack: bool = true) -> void:
	var dish := Area3D.new()
	dish.set_script(preload("res://scripts/dish.gd"))
	dishes_root.add_child(dish)
	var k: int = randi() % 3
	var pos: Vector3
	if prefer_rack:
		# Just outside rat holes on human floor
		pos = Vector3(randf_range(-1.4, 1.4), 0.32, randf_range(0.7, 1.15))
	else:
		pos = Vector3(randf_range(-2.5, 2.5), 0.98, randf_range(-12.5, -11.8))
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
		if player.global_position.distance_to(h) < 1.6 and human:
			human.notify_shot_near_hole()
			ui.alert("들켰다!")
			break
	# Also alert if already outside
	if player.global_position.z < 1.8 and human:
		human.notify_shot_near_hole()


func _on_place_trap(kind: int, pos: Vector3) -> void:
	# Place traps outside rat house near holes
	pos.z = minf(pos.z, 1.4)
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
		player.global_position = PLAYER_SPAWN
		player.rotation = Vector3.ZERO
		player.set_playing(true)
	if human:
		human.global_position = Vector3(2.5, 0, -0.5)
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
		player.global_position = PLAYER_SPAWN + Vector3(sin(t * 0.35) * 0.15, 0, 0)
		player.rotation.y = PI + sin(t * 0.25) * 0.05 # face toward holes (south)
	if state != State.PLAYING:
		return
	if Input.is_action_just_pressed("toggle_mute"):
		AudioFx.toggle_mute()
	ui.set_lock_hint(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)

	dish_timer -= delta
	var on_rack := 0
	for d in dishes_root.get_children():
		if d.global_position.z > 0.0:
			on_rack += 1
	if on_rack < 4 and dish_timer <= 0.0:
		_spawn_dish(true)
		dish_timer = 0.9
	elif dishes_root.get_child_count() < 8 and dish_timer <= 0.0:
		_spawn_dish(randf() < 0.65)
		dish_timer = 2.2
