extends Node3D
## de_dust2 结构重建（T 家 / CT 家 / 中路 / 中门 / A 大 / A 小 / B 洞 / A、B 包点）
## 几何按 dust2 平面图布置，墙面使用 Poly Haven 2K PBR（三平面映射，不拉伸）。

const TEX := "res://assets/pbr/%s/%s.jpg"
const HQ := "res://models/hq/%s/%s.gltf"

var mat_ground: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_brick: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_concrete: StandardMaterial3D

var _cache: Dictionary = {}


func _ready() -> void:
	_make_materials()
	_build()


func _tex(id: String, sub: String) -> Texture2D:
	var p := TEX % [id, sub]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


func _pbr(id: String, tile: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(id, "albedo")
	m.albedo_color = Color(1, 1, 1)
	var n := _tex(id, "normal")
	if n != null:
		m.normal_enabled = true
		m.normal_texture = n
	var arm := _tex(id, "arm")
	if arm != null:
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _make_materials() -> void:
	mat_ground = _pbr("dirt", 0.16)
	mat_wall = _pbr("concrete_wall_008", 0.30)
	mat_wall.albedo_color = Color(0.98, 0.88, 0.70)
	mat_brick = _pbr("brick_wall_04", 0.34)
	mat_brick.albedo_color = Color(0.98, 0.90, 0.76)
	mat_concrete = _pbr("concrete_wall_008", 0.45)
	mat_concrete.albedo_color = Color(0.92, 0.85, 0.72)
	mat_metal = _pbr("metal_plate_02", 0.6)


# ───────────────────────── 构件 ─────────────────────────

func _solid(mi: MeshInstance3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	mi.position = Vector3.ZERO
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	return body


## 两点之间的墙（带石基与压顶，避免整面平板）
func wall(a: Vector2, b: Vector2, h: float, mat: Material, thick := 0.6, base := 0.0) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.1:
		return
	var mid := Vector3((a.x + b.x) * 0.5, 0.0, (a.y + b.y) * 0.5)
	var ang := -atan2(d.y, d.x)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ln, h, thick)
	mi.mesh = bm
	mi.material_override = mat
	_solid(mi, bm.size, Vector3(mid.x, base + h * 0.5, mid.z), ang)
	# 石基
	var bmi := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	var bh := minf(1.1, h * 0.35)
	bbm.size = Vector3(ln, bh, thick + 0.12)
	bmi.mesh = bbm
	bmi.material_override = mat_brick
	_solid(bmi, bbm.size, Vector3(mid.x, base + bh * 0.5, mid.z), ang)
	# 压顶
	var tmi := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(ln, 0.18, thick + 0.18)
	tmi.mesh = tbm
	tmi.material_override = mat_brick
	_solid(tmi, tbm.size, Vector3(mid.x, base + h + 0.09, mid.z), ang)


## 地板块（可抬高）
func slab(cx: float, cz: float, sx: float, sz: float, top: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sx, 1.0, sz)
	mi.mesh = bm
	mi.material_override = mat
	_solid(mi, bm.size, Vector3(cx, top - 0.5, cz))


## 台阶（沿 +x 或 +z 方向）
func stairs(start: Vector3, dir: Vector3, steps: int, rise: float, run: float, width: float, mat: Material) -> void:
	for i in steps:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var h := rise * (i + 1)
		bm.size = Vector3(width, h, run) if abs(dir.z) > 0.5 else Vector3(run, h, width)
		mi.mesh = bm
		mi.material_override = mat
		var p := start + dir * (run * i) + Vector3(0, h * 0.5, 0)
		_solid(mi, bm.size, p)


func prop(id: String, pos: Vector3, rot := 0.0, s := 1.0) -> void:
	var ps: PackedScene
	if _cache.has(id):
		ps = _cache[id]
	else:
		var path := HQ % [id, id]
		ps = load(path) as PackedScene if ResourceLoader.exists(path) else null
		_cache[id] = ps
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot
	inst.scale = Vector3(s, s, s)
	add_child(inst)


func crate(x: float, z: float, rot := 0.0, s := 1.0) -> void:
	prop(["wooden_crate_01", "wooden_crate_02", "old_military_crate"][int(abs(x + z)) % 3], Vector3(x, 0, z), rot, s)


# ───────────────────────── 地图 ─────────────────────────

func _build() -> void:
	# 地面
	var g := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(110, 110)
	g.mesh = plane
	g.material_override = mat_ground
	g.position = Vector3(0, 0, 0)
	add_child(g)
	var gb := StaticBody3D.new()
	var gc := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(110, 0.5, 110)
	gc.shape = gs
	gb.position = Vector3(0, -0.25, 0)
	gb.add_child(gc)
	add_child(gb)

	# 外围
	wall(Vector2(-54, 54), Vector2(54, 54), 7.0, mat_wall, 1.0)
	wall(Vector2(-54, -54), Vector2(54, -54), 7.0, mat_wall, 1.0)
	wall(Vector2(54, -54), Vector2(54, 54), 7.0, mat_wall, 1.0)
	wall(Vector2(-54, -54), Vector2(-54, 54), 7.0, mat_wall, 1.0)

	# ── T 家（南）────────────────────────────
	wall(Vector2(8, 46), Vector2(30, 46), 5.0, mat_wall)          # 背墙
	wall(Vector2(8, 30), Vector2(8, 46), 5.0, mat_wall)           # 西墙
	wall(Vector2(30, 30), Vector2(30, 46), 5.0, mat_wall)         # 东墙
	wall(Vector2(30, 30), Vector2(34, 30), 5.0, mat_wall)         # 东北缺口 → A 大

	# ── 中路（x -8..8，z -20..30）────────────
	wall(Vector2(-8, -20), Vector2(-8, 30), 4.6, mat_wall)
	wall(Vector2(8, -20), Vector2(8, 30), 4.6, mat_wall)
	# 中门：两扇，中间留 3 米
	wall(Vector2(-8, -14), Vector2(-1.6, -14), 4.6, mat_brick, 0.35)
	wall(Vector2(1.6, -14), Vector2(8, -14), 4.6, mat_brick, 0.35)
	wall(Vector2(-1.6, -14), Vector2(-1.6, -13.2), 4.6, mat_brick, 0.35)
	wall(Vector2(1.6, -14), Vector2(1.6, -13.2), 4.6, mat_brick, 0.35)
	# 中门顶部横梁
	wall(Vector2(-8, -13.9), Vector2(-1.6, -13.9), 1.2, mat_brick, 0.4, 3.4)
	wall(Vector2(1.6, -13.9), Vector2(8, -13.9), 1.2, mat_brick, 0.4, 3.4)

	# ── A 大（x 30..44，z 30..-24）────────────
	wall(Vector2(30, 30), Vector2(30, -24), 5.2, mat_wall)        # 内墙
	wall(Vector2(44, 30), Vector2(44, -24), 5.2, mat_wall)        # 外墙
	# long doors：z=18 处留 7 米门洞
	wall(Vector2(30, 18), Vector2(33.5, 18), 5.2, mat_brick, 0.5)
	wall(Vector2(40.5, 18), Vector2(44, 18), 5.2, mat_brick, 0.5)
	wall(Vector2(30, 18), Vector2(33.5, 18), 1.0, mat_brick, 0.45, 4.2)
	wall(Vector2(40.5, 18), Vector2(44, 18), 1.0, mat_brick, 0.45, 4.2)
	# 拐角 pit
	slab(38.5, 6.0, 7.0, 9.0, -0.9, mat_ground)
	stairs(Vector3(37.0, 0, 11.2), Vector3(0, 0, 1), 4, 0.22, 0.6, 6.0, mat_concrete)

	# ── A 包点（x 16..44，z -46..-24）────────
	wall(Vector2(16, -24), Vector2(30, -24), 5.4, mat_wall)       # 南墙西段
	wall(Vector2(44, -24), Vector2(44, -46), 5.4, mat_wall)       # 东墙
	wall(Vector2(16, -24), Vector2(16, -46), 5.4, mat_wall)       # 西墙
	wall(Vector2(16, -46), Vector2(44, -46), 5.4, mat_wall)       # 北墙
	# A 平台（goose）
	slab(23.0, -41.0, 11.0, 8.0, 1.3, mat_concrete)
	stairs(Vector3(28.8, 0, -38.0), Vector3(1, 0, 0), 5, 0.26, 0.7, 5.0, mat_concrete)
	# A 点掩体
	crate(34.0, -34.0, 12, 1.0)
	crate(36.2, -32.2, -25, 0.9)
	crate(20.5, -30.0, 40, 0.9)
	prop("barrel_03", Vector3(39.0, 0, -40.0))
	prop("barrel_03", Vector3(40.2, 0, -39.0))

	# ── A 小 / CT 连接 ───────────────────────
	wall(Vector2(8, -20), Vector2(16, -20), 4.8, mat_wall)        # 短道南墙
	wall(Vector2(8, -24), Vector2(16, -24), 4.8, mat_wall)
	wall(Vector2(-8, -24), Vector2(8, -24), 5.0, mat_wall)        # CT 走廊南墙（中门北）
	wall(Vector2(-8, -32), Vector2(-8, -24), 5.0, mat_wall)
	wall(Vector2(8, -32), Vector2(8, -24), 5.0, mat_wall)

	# ── CT 家（西北）────────────────────────
	wall(Vector2(-34, -46), Vector2(-8, -46), 5.6, mat_wall)
	wall(Vector2(-34, -32), Vector2(-34, -46), 5.6, mat_wall)
	wall(Vector2(-34, -32), Vector2(-14, -32), 5.6, mat_wall)     # 东段
	wall(Vector2(-8, -32), Vector2(-8, -46), 5.6, mat_wall)
	# CT → B 通道口（-34..-26 之间开放）

	# ── B 包点（西，x -50..-26，z -20..0）──
	wall(Vector2(-26, 0), Vector2(-26, -20), 5.4, mat_wall)
	wall(Vector2(-50, -20), Vector2(-26, -20), 5.4, mat_wall)
	wall(Vector2(-50, 0), Vector2(-40, 0), 5.4, mat_wall)
	wall(Vector2(-34, 0), Vector2(-26, 0), 5.4, mat_wall)
	wall(Vector2(-26, -20), Vector2(-26, -32), 5.4, mat_wall)
	# B 平台 + 平台台阶
	slab(-44.0, -6.0, 10.0, 10.0, 1.2, mat_concrete)
	stairs(Vector3(-38.6, 0, -6.0), Vector3(-1, 0, 0), 5, 0.24, 0.7, 5.0, mat_concrete)
	crate(-30.0, -4.0, 20, 1.0)
	crate(-30.8, -8.5, -15, 0.85)
	prop("barrel_03", Vector3(-45.5, 0, -12.0))

	# ── B 洞（隧道）──────────────────────────
	# 上洞：T 家西侧 → 西
	wall(Vector2(8, 30), Vector2(8, 36), 4.4, mat_brick)
	wall(Vector2(-30, 30), Vector2(-30, 36), 4.4, mat_brick)
	wall(Vector2(-30, 36), Vector2(8, 36), 4.4, mat_brick)
	wall(Vector2(-30, 30), Vector2(-14, 30), 4.4, mat_brick)
	wall(Vector2(-10, 30), Vector2(8, 30), 4.4, mat_brick)
	# 下洞：向北 → B
	wall(Vector2(-36, 30), Vector2(-36, 4), 4.4, mat_brick)
	wall(Vector2(-30, 24), Vector2(-30, 4), 4.4, mat_brick)
	wall(Vector2(-36, 30), Vector2(-30, 30), 4.4, mat_brick)
	wall(Vector2(-36, 24), Vector2(-30, 24), 4.4, mat_brick)
	# 下洞顶部
	wall(Vector2(-36, 24), Vector2(-30, 24), 0.5, mat_brick, 0.6, 4.0)

	# ── 中路与 A 大之间的隔断（留 6 米通道）──
	wall(Vector2(8, 6), Vector2(16, 6), 5.0, mat_wall)
	wall(Vector2(22, 6), Vector2(30, 6), 5.0, mat_wall)
	wall(Vector2(8, 24), Vector2(16, 24), 5.0, mat_wall)
	wall(Vector2(22, 24), Vector2(30, 24), 5.0, mat_wall)
	# mid 的 xbox
	crate(0.0, 2.0, 0, 1.0)
	crate(1.4, 3.2, 20, 0.9)

	# ── T 家出口拱门 ────────────────────────
	wall(Vector2(8, 30), Vector2(9.4, 30), 5.6, mat_brick, 1.1)
	wall(Vector2(28.6, 30), Vector2(30, 30), 5.6, mat_brick, 1.1)
	wall(Vector2(8, 30), Vector2(30, 30), 1.0, mat_brick, 1.1, 4.6)

	# ── 堆叠木箱（T 家 / 通道 / A 大）────────
	crate(23.0, 35.5, 8, 1.0)
	crate(24.1, 34.4, 30, 0.85)
	prop("old_military_crate", Vector3(17.5, 0, 33.0), 15, 1.0)
	crate(17.0, 16.0, -12, 1.0)
	crate(18.2, 17.2, 22, 0.9)
	prop("barrel_03", Vector3(15.6, 0, 17.5))
	crate(37.0, 19.0, 5, 1.0)
	crate(38.2, 20.2, 35, 0.85)
	prop("metal_jerrycan", Vector3(36.4, 0, 21.0), 20)

	# ── 出生点、包点标记 ────────────────────
	_marker(Vector3(19, 0.02, 40), Color(0.9, 0.75, 0.2), 9.0)     # T 出生
	_marker(Vector3(-21, 0.02, -40), Color(0.25, 0.55, 0.95), 9.0) # CT 出生
	_marker(Vector3(31, 0.02, -35), Color(0.95, 0.35, 0.2), 7.0)   # A 包点
	_marker(Vector3(-35, 0.02, -9), Color(0.95, 0.35, 0.2), 7.0)   # B 包点


func _marker(pos: Vector3, col: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.rotation.x = -PI / 2
	add_child(mi)
