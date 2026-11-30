extends Node
## Procedural PBR textures for photoreal-ish wood / plaster / metal (no external assets).
## Autoloaded as PbrFactory.


static func _img(size: int = 512) -> Image:
	return Image.create(size, size, false, Image.FORMAT_RGBA8)


static func _tex(img: Image, repeat: Vector2 = Vector2(2, 2)) -> ImageTexture:
	var t := ImageTexture.create_from_image(img)
	# Note: repeat set on material UV scale instead
	return t


static func wood_painted_white() -> StandardMaterial3D:
	var size := 512
	var albedo := _img(size)
	var rough := _img(size)
	for y in size:
		for x in size:
			var gy := float(y) / size
			var plank := fmod(gy * 10.0, 1.0)
			var seam := 1.0 if plank < 0.035 else 0.0
			var grain := sin(x * 0.085 + y * 0.02) * 0.5 + 0.5
			grain = lerpf(grain, sin(x * 0.35 + y * 0.11) * 0.5 + 0.5, 0.35)
			var n := _hash(x, y)
			var base := 0.90 + grain * 0.05 + n * 0.03 - seam * 0.12
			albedo.set_pixel(x, y, Color(base, base * 0.985, base * 0.96, 1.0))
			var r := 0.62 + grain * 0.18 + seam * 0.2 + n * 0.08
			rough.set_pixel(x, y, Color(r, r, r, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.roughness_texture = _tex(rough)
	mat.roughness = 1.0
	mat.metallic = 0.02
	mat.uv1_scale = Vector3(3.5, 2.5, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func wood_oak_floor() -> StandardMaterial3D:
	var size := 512
	var albedo := _img(size)
	var rough := _img(size)
	for y in size:
		for x in size:
			var plank := fmod(float(x) / size * 8.0, 1.0)
			var seam := 1.0 if plank < 0.04 else 0.0
			var grain := sin(y * 0.12 + x * 0.015) * 0.5 + 0.5
			var n := _hash(x, y)
			var shade := 0.42 + grain * 0.22 + n * 0.06 - seam * 0.15
			albedo.set_pixel(x, y, Color(shade * 1.05, shade * 0.78, shade * 0.48, 1.0))
			var r := 0.55 + grain * 0.25 + seam * 0.15
			rough.set_pixel(x, y, Color(r, r, r, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.roughness_texture = _tex(rough)
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.uv1_scale = Vector3(4, 4, 1)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func wood_beam() -> StandardMaterial3D:
	var size := 256
	var albedo := _img(size)
	var rough := _img(size)
	for y in size:
		for x in size:
			var grain := sin(x * 0.2 + y * 0.05) * 0.5 + 0.5
			var n := _hash(x, y)
			var shade := 0.35 + grain * 0.2 + n * 0.05
			albedo.set_pixel(x, y, Color(shade * 1.1, shade * 0.75, shade * 0.45, 1.0))
			rough.set_pixel(x, y, Color(0.7 + n * 0.2, 0.7, 0.7, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.roughness_texture = _tex(rough)
	mat.roughness = 1.0
	mat.metallic = 0.04
	mat.uv1_scale = Vector3(2, 1, 1)
	return mat


static func plaster_interior() -> StandardMaterial3D:
	var size := 256
	var albedo := _img(size)
	var rough := _img(size)
	for y in size:
		for x in size:
			var n := _hash(x, y)
			var v := 0.93 + n * 0.04
			albedo.set_pixel(x, y, Color(v, v * 0.99, v * 0.96, 1.0))
			rough.set_pixel(x, y, Color(0.82 + n * 0.1, 0.82, 0.82, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.roughness_texture = _tex(rough)
	mat.roughness = 1.0
	mat.uv1_scale = Vector3(2, 2, 1)
	return mat


static func metal_gun() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.19, 0.2)
	mat.metallic = 0.92
	mat.roughness = 0.28
	return mat


static func metal_gun_slide() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.29, 0.31)
	mat.metallic = 0.95
	mat.roughness = 0.22
	return mat


static func polymer_grip() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09)
	mat.metallic = 0.05
	mat.roughness = 0.72
	return mat


static func stainless() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.74, 0.76)
	mat.metallic = 0.88
	mat.roughness = 0.32
	return mat


static func ceramic_tile() -> StandardMaterial3D:
	var size := 256
	var albedo := _img(size)
	for y in size:
		for x in size:
			var tx := fmod(float(x) / size * 4.0, 1.0)
			var ty := fmod(float(y) / size * 4.0, 1.0)
			var grout := 1.0 if tx < 0.06 or ty < 0.06 else 0.0
			var v := 0.9 - grout * 0.25 + _hash(x, y) * 0.02
			albedo.set_pixel(x, y, Color(v * 0.95, v * 0.97, v, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.roughness = 0.35
	mat.metallic = 0.05
	mat.uv1_scale = Vector3(3, 2, 1)
	return mat


static func fabric_rug() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.22, 0.18)
	mat.roughness = 0.92
	mat.metallic = 0.0
	return mat


static func dirt_film() -> StandardMaterial3D:
	var size := 128
	var albedo := _img(size)
	for y in size:
		for x in size:
			var n := _hash(x, y)
			var blob := 1.0 if (x - 50) * (x - 50) + (y - 60) * (y - 55) < 900 else 0.0
			var a := (0.35 + n * 0.4) * maxf(blob, 0.15)
			albedo.set_pixel(x, y, Color(0.35, 0.22, 0.1, a))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _tex(albedo)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.7
	return mat


static func _hash(x: int, y: int) -> float:
	var n := sin(float(x * 127.1 + y * 311.7)) * 43758.5453
	return n - floor(n)
