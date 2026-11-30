extends Node3D
## 설거'쥐' — gather in human house → through hole → nest kitchen sink → pistol-wash.
## Tiny nest in SW corner · ONE passable hole · photoreal PBR.

enum State { START, PLAYING, OVER }

const FLAVORS := ["치즈 덫이 딱!", "인간의 큰 손이…", "끈끈이에 발 묶임", "설거지하다 들켰다"]
## Spawn in nest bedroom (annex west of human kitchen)
const PLAYER_SPAWN := Vector3(-10.3, 0.36, -5.0)
## Wash station = nest kitchen sink (NOT the human kitchen sink)
const WASH_SINK_POS := Vector3(-8.7, 0.0, -6.75)
const WASH_SINK_RADIUS := 0.95
const WASH_DROP_Y := 0.40
## Decorative human kitchen sink (props only)
const HUMAN_SINK_POS := Vector3(-3.2, 0.0, -4.2)
const HOLE_POS := Vector3(-8.0, 0.42, -5.2) ## arched doorway nest ↔ human kitchen
const NEST_MIRROR_POS := Vector3(-10.85, 0.45, -5.0)
const CAPTURE_MAX_SEC := 3.5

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
var carried_dish: Node3D = null

var mat_white_wood: StandardMaterial3D
var mat_oak: StandardMaterial3D
var mat_beam: StandardMaterial3D
var mat_plaster: StandardMaterial3D
var mat_tile: StandardMaterial3D
var mat_rug: StandardMaterial3D
var mat_steel: StandardMaterial3D
var mirror_viewport: SubViewport
var mirror_cam: Camera3D
var _grab_pending_hurt := false
var _capture_timer := 0.0

## Scatter zones (room centers / extents) for dish spawns — away from wash sink
var dish_zones: Array[Dictionary] = []

func _ready() -> void:
	_make_materials()
	_build_lights()
	_build_human_house()
	_build_tiny_nest()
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
	_seed_dishes(8)


func _make_materials() -> void:
	mat_white_wood = PbrFactory.wood_painted_white()
	mat_oak = PbrFactory.wood_oak_floor()
	mat_beam = PbrFactory.wood_beam()
	mat_plaster = PbrFactory.plaster_interior()
	mat_tile = PbrFactory.ceramic_tile()
	mat_rug = PbrFactory.fabric_rug()
	mat_steel = PbrFactory.stainless()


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
	env.background_color = Color(0.45, 0.52, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.55)
	env.ambient_light_energy = 0.2
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.ssao_enabled = true
	env.ssao_intensity = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env_node.environment = env
	world.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, 35, 0)
	world.add_child(sun)

	for p in [
		Vector3(-4, 2.6, -3.5), # kitchen
		Vector3(2, 2.6, 1.0), # living
		Vector3(-5, 2.6, 3.5), # hall/bed
		Vector3(2, 2.6, 4.5), # bath
	]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.92, 0.78)
		lamp.light_energy = 0.7
		lamp.omni_range = 6.5
		lamp.shadow_enabled = true
		lamp.position = p
		world.add_child(lamp)

	# Nest annex warm bulb (near arched doorway)
	var nest_lamp := OmniLight3D.new()
	nest_lamp.light_color = Color(1.0, 0.8, 0.5)
	nest_lamp.light_energy = 0.85
	nest_lamp.omni_range = 3.0
	nest_lamp.position = Vector3(-9.2, 0.75, -5.2)
	world.add_child(nest_lamp)


## Believable human home (meters). Origin near house center.
## Rooms:
##   Kitchen  SW  x -8..0 , z -6..-1   (sink inside)
##   Living   SE  x  0..8 , z -6..2
##   Hall     W   x -8..-2, z -1..3
##   Bedroom  NW  x -8..0 , z  3..6
##   Bath     N   x  0..4 , z  3..6
## Outer footprint ≈ 16 × 12 m (x -8..8, z -6..6)
func _build_human_house() -> void:
	# Floors per room (oak / tile)
	_box(Vector3(8.0, 0.12, 5.0), Vector3(-4.0, -0.06, -3.5), mat_tile) # kitchen floor
	_box(Vector3(8.0, 0.12, 8.0), Vector3(4.0, -0.06, -2.0), mat_oak) # living
	_box(Vector3(6.0, 0.12, 4.0), Vector3(-5.0, -0.06, 1.0), mat_oak) # hall
	_box(Vector3(8.0, 0.12, 3.0), Vector3(-4.0, -0.06, 4.5), mat_oak) # bedroom
	_box(Vector3(4.0, 0.12, 3.0), Vector3(2.0, -0.06, 4.5), mat_tile) # bath

	# Ceiling
	_box(Vector3(16.2, 0.15, 12.2), Vector3(0, 2.85, 0), mat_white_wood, null, false)

	# Outer walls — west wall split to leave nest arched doorway clear
	_box(Vector3(16.2, 2.9, 0.25), Vector3(0, 1.4, 6.1), mat_white_wood) # north
	_box(Vector3(16.2, 2.9, 0.25), Vector3(0, 1.4, -6.1), mat_white_wood) # south
	_box(Vector3(0.25, 2.9, 12.2), Vector3(8.1, 1.4, 0), mat_white_wood) # east
	# West wall with gap around HOLE_POS (z ≈ -5.2, open ~0.9m for arch)
	_box(Vector3(0.25, 2.9, 10.4), Vector3(-8.1, 1.4, 0.9), mat_white_wood) # z -4.3..6.1
	_box(Vector3(0.25, 2.9, 0.55), Vector3(-8.1, 1.4, -5.95), mat_white_wood) # z -6.225..-5.675
	_box(Vector3(0.25, 1.85, 1.05), Vector3(-8.1, 2.0, -5.2), mat_white_wood) # lintel over arch

	# Interior partitions
	# Kitchen | Living (x=0, z -6..-1) with doorway
	_box(Vector3(0.2, 2.7, 2.0), Vector3(0, 1.35, -5.0), mat_plaster)
	_box(Vector3(0.2, 2.7, 1.4), Vector3(0, 1.35, -1.7), mat_plaster)
	_box(Vector3(0.2, 0.6, 1.6), Vector3(0, 2.4, -3.35), mat_plaster) # lintel
	# Kitchen/Hall | Bedroom (z=3)
	_box(Vector3(3.5, 2.7, 0.2), Vector3(-6.25, 1.35, 3.0), mat_plaster)
	_box(Vector3(2.5, 2.7, 0.2), Vector3(-1.25, 1.35, 3.0), mat_plaster)
	_box(Vector3(1.5, 0.55, 0.2), Vector3(-3.5, 2.4, 3.0), mat_plaster) # door lintel bedroom
	# Living | Bath (z=3, x 0..4) + hall opening
	_box(Vector3(2.2, 2.7, 0.2), Vector3(2.9, 1.35, 3.0), mat_plaster)
	_box(Vector3(1.2, 0.55, 0.2), Vector3(0.7, 2.4, 3.0), mat_plaster)
	# Hall | Living (x=-2, z -1..3)
	_box(Vector3(0.2, 2.7, 1.6), Vector3(-2.0, 1.35, -0.2), mat_plaster)
	_box(Vector3(0.2, 2.7, 1.2), Vector3(-2.0, 1.35, 2.4), mat_plaster)
	_box(Vector3(0.2, 0.55, 1.2), Vector3(-2.0, 2.4, 1.1), mat_plaster)
	# Bedroom | Bath (x=0, z 3..6)
	_box(Vector3(0.2, 2.7, 1.2), Vector3(0, 1.35, 3.8), mat_plaster)
	_box(Vector3(0.2, 2.7, 1.0), Vector3(0, 1.35, 5.5), mat_plaster)
	_box(Vector3(0.2, 0.55, 0.9), Vector3(0, 2.4, 4.65), mat_plaster)

	# Beams
	for i in range(-3, 4):
		_box(Vector3(0.16, 0.18, 11.5), Vector3(i * 2.2, 2.7, 0), mat_beam, null, false)

	# Human kitchen sink (decorative only — wash station is nest kitchen)
	_box(Vector3(2.4, 0.9, 1.1), Vector3(HUMAN_SINK_POS.x, 0.45, HUMAN_SINK_POS.z), mat_steel)
	_box(Vector3(2.5, 0.06, 1.15), Vector3(HUMAN_SINK_POS.x, 0.93, HUMAN_SINK_POS.z), mat_tile)
	var basin := MeshInstance3D.new()
	basin.mesh = BoxMesh.new()
	(basin.mesh as BoxMesh).size = Vector3(1.1, 0.25, 0.7)
	basin.material_override = mat_steel
	basin.position = Vector3(HUMAN_SINK_POS.x, 0.85, HUMAN_SINK_POS.z + 0.05)
	world.add_child(basin)

	# Furniture
	_box(Vector3(2.0, 0.75, 0.8), Vector3(3.5, 0.4, -4.5), mat_beam) # living sofa table
	_box(Vector3(2.2, 0.55, 0.9), Vector3(5.0, 0.3, 0.5), mat_beam) # sofa
	_box(Vector3(1.6, 0.02, 1.2), Vector3(4.5, 0.02, -1.5), mat_rug, null, false)
	_box(Vector3(2.0, 0.45, 1.4), Vector3(-5.0, 0.25, 4.5), mat_beam) # bed
	_box(Vector3(0.7, 1.2, 0.5), Vector3(-2.5, 0.6, 4.8), mat_beam) # wardrobe
	_box(Vector3(1.2, 0.9, 0.6), Vector3(2.2, 0.45, 4.6), mat_steel) # bath vanity

	# Dish scatter zones (no sink)
	dish_zones = [
		{"name": "living", "x0": 1.0, "x1": 7.0, "z0": -5.0, "z1": 1.5},
		{"name": "bedroom", "x0": -7.0, "x1": -1.0, "z0": 3.4, "z1": 5.6},
		{"name": "hall", "x0": -7.5, "x1": -2.5, "z0": -0.5, "z1": 2.5},
		{"name": "kitchen_far", "x0": -5.5, "x1": -0.5, "z0": -5.5, "z1": -2.8}, # keep clear of hole
		{"name": "bath", "x0": 0.5, "x1": 3.5, "z0": 3.4, "z1": 5.5},
	]


## Multi-room rat nest annex west of human kitchen: Living / Kitchen / Bedroom + ONE arched hole.
func _build_tiny_nest() -> void:
	var nest := Node3D.new()
	nest.name = "RatNest"
	world.add_child(nest)

	# Footprint ≈ x -11.2..-8.15, z -7.0..-4.3, ceil 0.95
	# Floors
	_box(Vector3(3.1, 0.05, 2.75), Vector3(-9.7, 0.025, -5.65), mat_oak, nest)
	_box(Vector3(3.15, 0.05, 2.8), Vector3(-9.7, 0.95, -5.65), mat_white_wood, nest) # ceil
	# Outer shell
	_box(Vector3(0.08, 0.95, 2.8), Vector3(-11.25, 0.48, -5.65), mat_white_wood, nest) # west
	_box(Vector3(3.2, 0.95, 0.08), Vector3(-9.7, 0.48, -7.05), mat_white_wood, nest) # south
	_box(Vector3(3.2, 0.95, 0.08), Vector3(-9.7, 0.48, -4.25), mat_white_wood, nest) # north
	# East face against house — opening only at arch (jambs handled by arch)
	_box(Vector3(0.08, 0.95, 0.85), Vector3(-8.15, 0.48, -4.55), mat_white_wood, nest)
	_box(Vector3(0.08, 0.95, 0.85), Vector3(-8.15, 0.48, -6.75), mat_white_wood, nest)
	_box(Vector3(0.08, 0.35, 1.15), Vector3(-8.15, 0.78, -5.2), mat_white_wood, nest) # east lintel

	# Interior partitions — Living | Kitchen | Bedroom
	# Living (west): x -11.2..-9.7 · Kitchen (east-south): -9.7..-8.2, z -7.0..-5.5 · Bedroom (east-north): -9.7..-8.2, z -5.5..-4.3
	_box(Vector3(0.07, 0.9, 1.0), Vector3(-9.7, 0.45, -6.5), mat_plaster, nest) # living/kitchen wall south
	_box(Vector3(0.07, 0.9, 0.7), Vector3(-9.7, 0.45, -4.7), mat_plaster, nest) # living/bedroom wall north
	_box(Vector3(0.07, 0.35, 0.55), Vector3(-9.7, 0.78, -5.5), mat_plaster, nest) # doorway lintel living↔east
	_box(Vector3(1.2, 0.9, 0.07), Vector3(-8.9, 0.45, -5.5), mat_plaster, nest) # kitchen | bedroom
	_box(Vector3(0.45, 0.35, 0.07), Vector3(-9.55, 0.78, -5.5), mat_plaster, nest) # door lintel kit↔bed

	# Rugs / room cues
	_box(Vector3(1.1, 0.02, 1.4), Vector3(-10.45, 0.06, -5.7), mat_rug, nest, false) # living rug
	_box(Vector3(0.7, 0.02, 0.5), Vector3(-8.9, 0.06, -4.8), mat_rug, nest, false) # bedroom rug

	_add_arched_entrance(HOLE_POS, nest)
	_build_nest_furnishings(nest)
	_build_nest_mirror(nest)

	for lamp_pos in [Vector3(-10.4, 0.85, -5.7), Vector3(-8.9, 0.85, -6.3), Vector3(-8.9, 0.85, -4.8)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.92, 0.8)
		lamp.light_energy = 0.7
		lamp.omni_range = 2.4
		lamp.position = lamp_pos
		nest.add_child(lamp)


## Rat-scale kitchenette in nest Kitchen room + bedroom cushion.
## Nest kitchen sink IS the wash station (E place · click shoot-wash).
func _build_nest_furnishings(nest: Node) -> void:
	# Kitchen counter along south wall of nest kitchen
	_box(Vector3(1.0, 0.28, 0.32), Vector3(-8.85, 0.16, -6.75), mat_beam, nest)
	_box(Vector3(1.05, 0.03, 0.34), Vector3(-8.85, 0.31, -6.75), mat_tile, nest, false)
	var basin := MeshInstance3D.new()
	basin.mesh = BoxMesh.new()
	(basin.mesh as BoxMesh).size = Vector3(0.28, 0.07, 0.2)
	basin.material_override = mat_steel
	basin.position = Vector3(WASH_SINK_POS.x, 0.35, WASH_SINK_POS.z)
	nest.add_child(basin)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.45, 0.65, 0.75, 0.55)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var basin_in := MeshInstance3D.new()
	basin_in.mesh = BoxMesh.new()
	(basin_in.mesh as BoxMesh).size = Vector3(0.22, 0.04, 0.14)
	basin_in.material_override = water
	basin_in.position = Vector3(WASH_SINK_POS.x, 0.36, WASH_SINK_POS.z)
	nest.add_child(basin_in)
	_box(Vector3(0.03, 0.14, 0.03), Vector3(-8.58, 0.42, -6.82), mat_steel, nest, false)
	_box(Vector3(0.1, 0.03, 0.03), Vector3(-8.64, 0.48, -6.82), mat_steel, nest, false)
	_box(Vector3(0.1, 0.025, 0.07), Vector3(-9.05, 0.33, -6.75), mat_tile, nest, false)
	# Wash-station zone ring (readable cue after coming through the hole)
	var zone := MeshInstance3D.new()
	zone.name = "WashZone"
	zone.mesh = TorusMesh.new()
	(zone.mesh as TorusMesh).inner_radius = WASH_SINK_RADIUS - 0.08
	(zone.mesh as TorusMesh).outer_radius = WASH_SINK_RADIUS
	var zm := StandardMaterial3D.new()
	zm.albedo_color = Color(0.25, 0.75, 0.95, 0.4)
	zm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zm.emission_enabled = true
	zm.emission = Color(0.15, 0.45, 0.6)
	zm.emission_energy_multiplier = 0.6
	zone.material_override = zm
	zone.rotation.x = PI * 0.5
	zone.position = Vector3(WASH_SINK_POS.x, 0.05, WASH_SINK_POS.z)
	nest.add_child(zone)
	# Living: tiny sofa
	_box(Vector3(0.7, 0.18, 0.35), Vector3(-10.5, 0.12, -6.5), mat_beam, nest)
	_box(Vector3(0.7, 0.22, 0.08), Vector3(-10.5, 0.25, -6.65), mat_rug, nest, false)
	# Bedroom: mattress
	_box(Vector3(0.7, 0.1, 0.45), Vector3(-8.85, 0.1, -4.65), mat_rug, nest)


## Real reflecting mirror via SubViewport + mirrored camera (shows the rat body).
func _build_nest_mirror(nest: Node) -> void:
	var frame_pos := NEST_MIRROR_POS
	_box(Vector3(0.05, 0.42, 0.32), frame_pos + Vector3(-0.02, 0, 0), mat_beam, nest, false)
	_box(Vector3(0.04, 0.44, 0.04), frame_pos + Vector3(-0.02, 0, 0.16), mat_beam, nest, false)
	_box(Vector3(0.04, 0.44, 0.04), frame_pos + Vector3(-0.02, 0, -0.16), mat_beam, nest, false)

	mirror_viewport = SubViewport.new()
	mirror_viewport.name = "MirrorViewport"
	mirror_viewport.size = Vector2i(512, 640)
	mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_viewport.transparent_bg = false
	nest.add_child(mirror_viewport)

	mirror_cam = Camera3D.new()
	mirror_cam.fov = 60.0
	mirror_cam.near = 0.05
	mirror_cam.far = 40.0
	mirror_cam.current = true # current inside its viewport
	mirror_viewport.add_child(mirror_cam)

	var glass := MeshInstance3D.new()
	glass.name = "MirrorGlass"
	glass.mesh = QuadMesh.new()
	(glass.mesh as QuadMesh).size = Vector2(0.28, 0.38)
	var mirror_mat := StandardMaterial3D.new()
	mirror_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mirror_mat.albedo_texture = mirror_viewport.get_texture()
	mirror_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glass.material_override = mirror_mat
	# Face into the nest (+X)
	glass.position = frame_pos + Vector3(0.01, 0, 0)
	glass.rotation.y = deg_to_rad(90)
	nest.add_child(glass)

	# Seed light so viewport isn't black before first frame
	var fill := OmniLight3D.new()
	fill.light_energy = 0.4
	fill.omni_range = 2.0
	fill.position = frame_pos + Vector3(0.4, 0.1, 0)
	nest.add_child(fill)


## Architectural arched doorway. Visual CSG arch + collision that leaves a clear walk corridor.
## Clear opening ~0.70 W × ~0.70 H (fits rat capsule). Tunnel along +X into kitchen.
func _add_arched_entrance(origin: Vector3, parent: Node) -> void:
	var g := Node3D.new()
	g.name = "ArchedHole"
	g.position = origin
	parent.add_child(g)

	var arch_r := 0.35
	var open_h := 0.36 ## shaft under spring line
	var open_w := arch_r * 2.0 ## 0.70
	var wall_h := 0.92
	var wall_w := 1.15
	var depth := 0.5

	# Visual only — never enable CSG collision (it was blocking the passage)
	var surround := CSGCombiner3D.new()
	surround.use_collision = false
	var plaster_slab := CSGBox3D.new()
	plaster_slab.size = Vector3(depth + 0.06, wall_h, wall_w)
	plaster_slab.material = mat_plaster
	surround.add_child(plaster_slab)
	_csg_arch_void(surround, open_w, open_h, arch_r, depth + 0.12, Vector3(0, -wall_h * 0.5 + open_h * 0.5 + 0.05, 0))
	g.add_child(surround)

	var frame := CSGCombiner3D.new()
	frame.use_collision = false
	var wood_slab := CSGBox3D.new()
	wood_slab.size = Vector3(depth * 0.85, wall_h - 0.1, wall_w - 0.14)
	wood_slab.material = mat_beam
	frame.add_child(wood_slab)
	_csg_arch_void(
		frame,
		open_w - 0.06,
		open_h - 0.02,
		arch_r - 0.03,
		depth,
		Vector3(0, -wall_h * 0.5 + open_h * 0.5 + 0.06, 0)
	)
	g.add_child(frame)

	var tun_floor := MeshInstance3D.new()
	tun_floor.mesh = BoxMesh.new()
	(tun_floor.mesh as BoxMesh).size = Vector3(depth + 0.1, 0.03, open_w + 0.06)
	tun_floor.material_override = mat_oak
	tun_floor.position = Vector3(0, -wall_h * 0.5 + 0.02, 0)
	g.add_child(tun_floor)

	var step := MeshInstance3D.new()
	step.mesh = BoxMesh.new()
	(step.mesh as BoxMesh).size = Vector3(0.16, 0.03, open_w + 0.08)
	step.material_override = mat_oak
	step.position = Vector3(depth * 0.5 + 0.05, -wall_h * 0.5 + 0.03, 0)
	g.add_child(step)

	var lip := MeshInstance3D.new()
	lip.mesh = BoxMesh.new()
	(lip.mesh as BoxMesh).size = Vector3(0.05, 0.04, open_w + 0.1)
	lip.material_override = mat_beam
	lip.position = Vector3(-depth * 0.5 - 0.02, -wall_h * 0.5 + 0.04, 0)
	g.add_child(lip)

	var arch_light := OmniLight3D.new()
	arch_light.light_color = Color(1.0, 0.95, 0.88)
	arch_light.light_energy = 0.55
	arch_light.omni_range = 1.6
	arch_light.position = Vector3(0.05, 0.05, 0)
	g.add_child(arch_light)

	# --- Walk corridor collision ONLY outside the opening ---
	# Clear zone: |z-oz| < open_w/2 - margin, y from 0..0.72 — nothing solid here.
	var ox := origin.x
	var oy := origin.y
	var oz := origin.z
	var clear_half := open_w * 0.5 - 0.02 ## ~0.33; player radius 0.09 → fits
	var jamb_thick := 0.18
	var jamb_z := clear_half + jamb_thick * 0.5 + 0.02 ## centers outside clear zone
	var col_h := open_h + arch_r * 0.55 ## ~0.55 tall jambs
	var col_y := oy - wall_h * 0.5 + col_h * 0.5 + 0.02
	# Left / right jambs (do NOT span into the clear corridor)
	_collision_only(Vector3(depth + 0.08, col_h, jamb_thick), Vector3(ox, col_y, oz - jamb_z), parent)
	_collision_only(Vector3(depth + 0.08, col_h, jamb_thick), Vector3(ox, col_y, oz + jamb_z), parent)
	# Lintel well above rat head (player capsule top ~0.55)
	_collision_only(Vector3(depth + 0.08, 0.14, wall_w * 0.95), Vector3(ox, oy + 0.38, oz), parent)
	# No sill / floor / arch-segment colliders in the walk path

	hole_positions.clear()
	hole_positions.append(origin)


func _csg_arch_void(combiner: CSGCombiner3D, width: float, rect_h: float, radius: float, depth: float, center: Vector3) -> void:
	## Subtract rectangle + semicylinder to form a classical arched opening.
	var cut_rect := CSGBox3D.new()
	cut_rect.operation = CSGShape3D.OPERATION_SUBTRACTION
	cut_rect.size = Vector3(depth, rect_h, width)
	cut_rect.position = center
	combiner.add_child(cut_rect)
	var cut_cyl := CSGCylinder3D.new()
	cut_cyl.operation = CSGShape3D.OPERATION_SUBTRACTION
	cut_cyl.radius = radius
	cut_cyl.height = depth
	cut_cyl.sides = 24
	cut_cyl.position = center + Vector3(0, rect_h * 0.5, 0)
	cut_cyl.rotation_degrees = Vector3(0, 0, 90) ## axis along tunnel (X)
	combiner.add_child(cut_cyl)


func _collision_only(size: Vector3, pos: Vector3, parent: Node) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _spawn_player() -> void:
	var ps: PackedScene = preload("res://scenes/player.tscn")
	player = ps.instantiate()
	world.add_child(player)
	player.global_position = PLAYER_SPAWN
	player.shot.connect(_on_player_shot)
	if player.has_signal("interact"):
		player.interact.connect(_on_player_interact)
	if player.has_signal("stamina_changed"):
		player.stamina_changed.connect(ui.set_stamina)
	_build_pistol(player)


func _build_pistol(p: Node) -> void:
	## One-handed FP pistol — single right paw gripping the frame.
	var gun: Node3D = p.get_node("Camera3D/Gun")
	var body: MeshInstance3D = gun.get_node("Body")
	for c in gun.get_children():
		if c != body and c.name != "Muzzle":
			c.queue_free()
	var metal: StandardMaterial3D = PbrFactory.metal_gun()
	var slide_mat: StandardMaterial3D = PbrFactory.metal_gun_slide()
	var grip_mat: StandardMaterial3D = PbrFactory.polymer_grip()
	body.mesh = BoxMesh.new()
	(body.mesh as BoxMesh).size = Vector3(0.048, 0.07, 0.20)
	body.material_override = metal
	var slide := MeshInstance3D.new()
	slide.mesh = BoxMesh.new()
	(slide.mesh as BoxMesh).size = Vector3(0.046, 0.04, 0.18)
	slide.material_override = slide_mat
	slide.position = Vector3(0, 0.035, -0.02)
	gun.add_child(slide)
	var barrel := MeshInstance3D.new()
	barrel.mesh = CylinderMesh.new()
	(barrel.mesh as CylinderMesh).top_radius = 0.011
	(barrel.mesh as CylinderMesh).bottom_radius = 0.013
	(barrel.mesh as CylinderMesh).height = 0.15
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0, 0.03, -0.18)
	barrel.material_override = metal
	gun.add_child(barrel)
	var grip := MeshInstance3D.new()
	grip.mesh = BoxMesh.new()
	(grip.mesh as BoxMesh).size = Vector3(0.042, 0.11, 0.06)
	grip.material_override = grip_mat
	grip.position = Vector3(0, -0.075, 0.035)
	grip.rotation.x = deg_to_rad(14)
	gun.add_child(grip)
	var mag := MeshInstance3D.new()
	mag.mesh = BoxMesh.new()
	(mag.mesh as BoxMesh).size = Vector3(0.03, 0.07, 0.04)
	mag.material_override = metal
	mag.position = Vector3(0, -0.11, 0.02)
	gun.add_child(mag)
	# ONE paw wrapping the grip (right hand)
	var paw_mat := StandardMaterial3D.new()
	paw_mat.albedo_color = Color(0.93, 0.9, 0.86)
	paw_mat.roughness = 0.55
	var paw := MeshInstance3D.new()
	paw.name = "RightPaw"
	paw.mesh = SphereMesh.new()
	(paw.mesh as SphereMesh).radius = 0.038
	paw.scale = Vector3(1.15, 0.75, 1.35)
	paw.position = Vector3(0.02, -0.08, 0.02)
	paw.material_override = paw_mat
	gun.add_child(paw)
	for tip_x in [-0.01, 0.025, 0.05]:
		var tip := MeshInstance3D.new()
		tip.mesh = CapsuleMesh.new()
		(tip.mesh as CapsuleMesh).radius = 0.012
		(tip.mesh as CapsuleMesh).height = 0.05
		tip.material_override = paw_mat
		tip.rotation.x = deg_to_rad(70)
		tip.position = Vector3(tip_x, -0.055, -0.02)
		gun.add_child(tip)
	gun.get_node("Muzzle").position = Vector3(0, 0.03, -0.28)
	gun.position = Vector3(0.22, -0.16, -0.34)
	gun.rotation_degrees = Vector3(-2, 6, 8)
	gun.visible = false


func _spawn_human() -> void:
	human = CharacterBody3D.new()
	human.set_script(preload("res://scripts/human.gd"))
	world.add_child(human)
	human.setup(player, hole_positions)
	human.place_trap.connect(_on_place_trap)
	human.grab_player.connect(_on_grab)
	if human.has_signal("carry_rat_done"):
		human.carry_rat_done.connect(_on_carry_done)
	human.global_position = Vector3(2.0, 0, -2.0)


func _seed_dishes(count: int) -> void:
	for i in count:
		_spawn_dish_scattered()


func _spawn_dish_scattered() -> void:
	if dish_zones.is_empty():
		return
	var zone: Dictionary = dish_zones[randi() % dish_zones.size()]
	# Avoid nest wash-sink neighborhood
	var pos := Vector3(
		randf_range(zone["x0"], zone["x1"]),
		0.35,
		randf_range(zone["z0"], zone["z1"])
	)
	if pos.distance_to(WASH_SINK_POS) < WASH_SINK_RADIUS + 0.6:
		pos.x += 2.0
	var dish := Area3D.new()
	dish.set_script(preload("res://scripts/dish.gd"))
	dishes_root.add_child(dish)
	dish.setup(randi() % 3, pos)
	dish.cleaned.connect(_on_dish_cleaned)
	if dish.has_signal("picked"):
		pass


func _on_player_interact() -> void:
	if state != State.PLAYING or player == null:
		return
	if carried_dish != null:
		_try_drop_at_sink()
	else:
		_try_pickup_nearest()


func _try_pickup_nearest() -> void:
	var best: Node3D = null
	var bd := 1.1
	for d in dishes_root.get_children():
		if d.has_method("is_carriable") and not d.is_carriable():
			continue
		var dist: float = player.global_position.distance_to(d.global_position)
		if dist < bd:
			bd = dist
			best = d
	if best:
		carried_dish = best
		if best.has_method("set_carried"):
			best.set_carried(true, player)
		ui.toast("그릇 획득")
		ui.alert("구멍 지나 둥지 싱크 · E 배치")


func _try_drop_at_sink() -> void:
	if carried_dish == null:
		return
	var near_sink := player.global_position.distance_to(WASH_SINK_POS) <= WASH_SINK_RADIUS + 0.35
	if not near_sink:
		ui.toast("둥지 주방 싱크 근처에서 내려놓기")
		return
	# Drop on nest countertop — rat-height hitscan must reach
	var drop := WASH_SINK_POS + Vector3(randf_range(-0.12, 0.12), WASH_DROP_Y, randf_range(-0.08, 0.08))
	if carried_dish.has_method("set_carried"):
		carried_dish.set_carried(false, null)
	if carried_dish.has_method("place_at_sink"):
		carried_dish.place_at_sink(drop)
	else:
		carried_dish.global_position = drop
		carried_dish.set("at_sink", true)
	ui.toast("둥지 싱크 배치 — 클릭으로 세척!")
	ui.alert("권총 장착 · 클릭 사격 · Space 점프")
	carried_dish = null
	_update_pistol_context()


func _on_dish_cleaned(points: int) -> void:
	# Only count if washed at sink (placed)
	combo += 1
	var gain := points + mini(50, (combo - 1) * 8)
	score += gain
	ui.set_score(score)
	ui.toast("+%d%s" % [gain, "  %dCOMBO" % combo if combo > 1 else ""])


func _on_player_shot() -> void:
	# Firing only happens while armed at sink; still alerts human nearby
	if player and player.global_position.distance_to(HOLE_POS) < 3.5 and human:
		human.notify_shot_near_hole()
		ui.alert("들켰다!")
	elif player and human and player.global_position.distance_to(human.global_position) < 8.0:
		human.notify_shot_near_hole()
		ui.alert("들켰다!")


func _on_place_trap(kind: int, _pos: Vector3) -> void:
	# Away from the hole threshold — keep entrance readable (max 2 traps).
	while traps_root.get_child_count() >= 2:
		traps_root.get_child(0).queue_free()
	# Kitchen / living floor spots, not the nest mouth
	var spots: Array[Vector3] = [
		Vector3(-2.5, 0, -3.0),
		Vector3(-1.0, 0, -2.2),
		Vector3(1.5, 0, -3.5),
		Vector3(-4.0, 0, -1.5),
		Vector3(0.5, 0, 0.5),
	]
	var pos: Vector3 = spots[randi() % spots.size()]
	# Never on the arched threshold
	if pos.distance_to(HOLE_POS) < 2.2:
		pos = Vector3(-2.0, 0, -2.5)
	var trap := Area3D.new()
	trap.set_script(preload("res://scripts/trap.gd"))
	traps_root.add_child(trap)
	trap.setup(kind, pos)
	trap.caught.connect(_on_trap_caught)
	ui.toast("치즈 덫!" if kind == 0 else "끈끈이!")


func _on_trap_caught(_kind: int) -> void:
	_hurt("덫!")


func _on_grab() -> void:
	if state != State.PLAYING or player == null or human == null:
		return
	if player.captured or player.invuln > 0.0:
		return
	# Drop dish, start forced carry animation
	if carried_dish and carried_dish.has_method("set_carried"):
		carried_dish.set_carried(false, null)
		carried_dish = null
	var anchor: Node3D = human.get_carry_anchor() if human.has_method("get_carry_anchor") else human
	player.begin_capture(anchor)
	_grab_pending_hurt = true
	_capture_timer = CAPTURE_MAX_SEC
	ui.toast("잡혔다!")
	ui.alert("인간이 쥐를 들어올린다…")


func _on_carry_done() -> void:
	_release_capture_and_restore("손이 잡았다!")


## Drop / escape / life-loss: always clear capture and restore move + mouse look.
func _release_capture_and_restore(hurt_reason: String = "손이 잡았다!") -> void:
	_capture_timer = 0.0
	if player == null:
		return
	var was_captured: bool = player.captured or not player.can_control
	if was_captured:
		player.end_capture(true)
	if _grab_pending_hurt:
		_grab_pending_hurt = false
		_hurt(hurt_reason if hurt_reason != "" else "손이 잡았다!")
	if state == State.PLAYING and lives > 0:
		player.global_position = PLAYER_SPAWN
		player.rotation = Vector3(0, deg_to_rad(90), 0)
		player.set_playing(true)
		player.set_pistol_armed(false)
		_update_pistol_context()


func _hurt(reason: String) -> void:
	if state != State.PLAYING:
		return
	if player and player.invuln > 0.0 and not _grab_pending_hurt:
		return
	if carried_dish and carried_dish.has_method("set_carried"):
		carried_dish.set_carried(false, null)
		carried_dish = null
	# Life loss mid-carry must free the player
	if player and player.captured:
		player.end_capture(true)
		_capture_timer = 0.0
	lives -= 1
	combo = 0
	ui.set_lives(lives)
	ui.toast(reason)
	if player and not player.captured:
		player.hurt_knockback()
	if lives <= 0:
		_game_over()
	elif player and state == State.PLAYING:
		# Ensure control returns even if capture ended mid-hurt
		player.set_playing(true)


func _start_game() -> void:
	score = 0
	lives = 3
	combo = 0
	carried_dish = null
	ui.set_score(0)
	ui.set_lives(3)
	ui.show_playing()
	ui.alert("E 집기 · 구멍→둥지 싱크 · 클릭 세척 · Space 점프")
	state = State.PLAYING
	for c in dishes_root.get_children():
		c.queue_free()
	for c in traps_root.get_children():
		c.queue_free()
	_grab_pending_hurt = false
	_capture_timer = 0.0
	if player:
		if player.captured:
			player.end_capture(true)
		player.global_position = PLAYER_SPAWN
		player.rotation = Vector3(0, deg_to_rad(90), 0) # face toward hole / house
		if player.camera:
			player.camera.current = true
			player.camera.rotation.x = 0.0
		player.stamina = player.STAMINA_MAX
		player.set_playing(true)
		player.set_pistol_armed(false)
	if human:
		human.global_position = Vector3(2.0, 0, -2.0)
		human.mode = 0
		if human.has_method("_reset_pose"):
			human._reset_pose()
	_seed_dishes(9)


func _game_over() -> void:
	state = State.OVER
	_capture_timer = 0.0
	_grab_pending_hurt = false
	if player:
		if player.captured:
			player.end_capture(false)
		player.set_playing(false)
	ui.show_game_over(score, FLAVORS[randi() % FLAVORS.size()])


func _dishes_at_sink() -> int:
	var n := 0
	if dishes_root == null:
		return 0
	for d in dishes_root.get_children():
		if bool(d.get("at_sink")) and int(d.get("hp")) > 0:
			n += 1
	return n


func _update_pistol_context() -> void:
	if player == null or state != State.PLAYING:
		return
	if player.captured:
		if player.has_method("set_pistol_armed"):
			player.set_pistol_armed(false)
		ui.set_wash_hint(false)
		return
	var near_sink := player.global_position.distance_to(WASH_SINK_POS) <= WASH_SINK_RADIUS + 0.4
	var wash_active := near_sink and _dishes_at_sink() > 0
	if player.has_method("set_pistol_armed"):
		player.set_pistol_armed(wash_active)
	ui.set_wash_hint(wash_active)


func _update_mirror_camera() -> void:
	if mirror_cam == null or player == null:
		return
	var plane_x: float = NEST_MIRROR_POS.x
	# Reflect player eye across mirror plane (normal +X)
	var eye := player.global_position + Vector3(0, 0.28, 0)
	if player.camera:
		eye = player.camera.global_position
	var mirrored := Vector3(2.0 * plane_x - eye.x, eye.y, eye.z)
	mirror_cam.global_position = mirrored
	# Look toward nest interior (through the glass)
	var look_at_pt := Vector3(plane_x + 0.55, eye.y, eye.z)
	if player.camera:
		# Match yaw reflection so the rat faces itself
		var fwd: Vector3 = -player.camera.global_transform.basis.z
		var refl_fwd := Vector3(-fwd.x, fwd.y, fwd.z)
		look_at_pt = mirrored + refl_fwd
	if mirrored.distance_to(look_at_pt) > 0.05:
		mirror_cam.look_at(look_at_pt, Vector3.UP)


func _process(delta: float) -> void:
	_update_mirror_camera()
	if state == State.START and player and not player.captured:
		var t := Time.get_ticks_msec() * 0.001
		player.global_position = PLAYER_SPAWN + Vector3(sin(t * 0.4) * 0.05, 0, 0)
		player.rotation.y = deg_to_rad(90) + sin(t * 0.3) * 0.05
	if state != State.PLAYING:
		return
	# Failsafe: never leave the rat stuck after grab/carry
	if player and player.captured:
		_capture_timer -= delta
		var human_carrying := human != null and int(human.get("mode")) == 6 ## HumanNPC.Mode.CARRY
		if _capture_timer <= 0.0 or (not human_carrying and _capture_timer < CAPTURE_MAX_SEC - 0.3):
			_release_capture_and_restore()
	if Input.is_action_just_pressed("toggle_mute"):
		AudioFx.toggle_mute()
	var unlocked := Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED
	if player:
		unlocked = unlocked or player.mouse_freed or player.captured
	ui.set_lock_hint(unlocked)
	_update_pistol_context()

	dish_timer -= delta
	if dishes_root.get_child_count() < 6 and dish_timer <= 0.0:
		_spawn_dish_scattered()
		dish_timer = 3.5
