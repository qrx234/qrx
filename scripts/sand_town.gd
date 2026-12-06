extends Node3D
## 沙镇风格原创地图生成器：中东沙漠小镇布局，参考 Dust2 的经典结构
## （T 出生 / CT 出生 / A 大道 / B 洞 / 中路 / A、B 包点），但几何全部原创。
## 全部用 BoxMesh + StaticBody 生成，无外部版权素材，移动端性能好。

# 沙色系材质（Dust2 配色）
var mat_sand: StandardMaterial3D
var mat_sand_dark: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_wall_dark: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_crate: StandardMaterial3D
var mat_blue: StandardMaterial3D

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20251206
	_build_materials()
	_build_map()


func _mat(color: Color, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.0
	return m


func _build_materials() -> void:
	mat_sand = _mat(Color(0.72, 0.62, 0.42))
	mat_sand_dark = _mat(Color(0.58, 0.49, 0.33))
	mat_wall = _mat(Color(0.80, 0.72, 0.53))
	mat_wall_dark = _mat(Color(0.64, 0.56, 0.40))
	mat_wood = _mat(Color(0.44, 0.34, 0.22))
	mat_crate = _mat(Color(0.62, 0.50, 0.30))
	mat_blue = _mat(Color(0.24, 0.42, 0.58))


## 生成一个带碰撞的静态盒子
func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	add_child(body)


func _build_map() -> void:
	# 地面
	_box(Vector3(0, -0.5, 0), Vector3(90, 1, 90), mat_sand)

	# 外围围墙（4 面，留出生点缺口）
	_box(Vector3(0, 3, -44), Vector3(90, 6, 2), mat_wall)
	_box(Vector3(0, 3, 44), Vector3(90, 6, 2), mat_wall)
	_box(Vector3(-44, 3, 0), Vector3(2, 6, 90), mat_wall)
	_box(Vector3(44, 3, 0), Vector3(2, 6, 90), mat_wall)

	# ===== 中路（Mid）：从 T 到 CT 的中央通道 =====
	_box(Vector3(-6, 2.5, -8), Vector3(2, 5, 30), mat_wall)     # 中路上左墙
	_box(Vector3(8, 2.5, -8), Vector3(2, 5, 30), mat_wall)      # 中路上右墙
	_box(Vector3(1, 2.5, -24), Vector3(16, 5, 2), mat_wall)     # 中路尽头横墙
	_box(Vector3(1, 1.2, -4), Vector3(6, 2.4, 3), mat_crate)    # 中路箱子
	_box(Vector3(-3, 0.6, 6), Vector3(3, 1.2, 3), mat_crate)    # 中路矮箱

	# ===== A 大道（Long A）：右侧长通道 → A 包点 =====
	_box(Vector3(20, 2.5, -10), Vector3(2, 5, 40), mat_wall)    # A 大道外墙
	_box(Vector3(20, 2.5, 18), Vector3(24, 5, 2), mat_wall)     # A 点后墙
	_box(Vector3(28, 0.75, -6), Vector3(4, 1.5, 4), mat_wood)   # A 大道木箱
	_box(Vector3(30, 0.75, 4), Vector3(5, 1.5, 3), mat_wood)    # A 大道长箱
	_box(Vector3(26, 1.5, 12), Vector3(4, 3, 4), mat_crate)     # A 点大箱
	_box(Vector3(32, 0.75, 14), Vector3(3, 1.5, 3), mat_crate)  # A 点小箱
	# A 点斜坡（用阶梯模拟）
	for i in range(5):
		_box(Vector3(14 + i * 1.2, 0.3 + i * 0.5, 14), Vector3(1.4, 0.6 + i, 6), mat_sand_dark)

	# ===== B 洞 / B 包点：左侧通道 =====
	_box(Vector3(-20, 2.5, -6), Vector3(2, 5, 36), mat_wall)    # B 通道外墙
	_box(Vector3(-20, 2.5, 22), Vector3(24, 5, 2), mat_wall)    # B 点后墙
	_box(Vector3(-28, 0.75, 2), Vector3(4, 1.5, 4), mat_wood)   # B 通道木箱
	_box(Vector3(-30, 0.75, 12), Vector3(5, 1.5, 3), mat_wood)  # B 通道长箱
	_box(Vector3(-26, 1.5, 18), Vector3(4, 3, 4), mat_crate)    # B 点大箱
	_box(Vector3(-32, 0.75, 20), Vector3(3, 1.5, 3), mat_crate) # B 点小箱
	# B 洞门框
	_box(Vector3(-20, 4, -14), Vector3(2, 2, 8), mat_wall_dark)

	# ===== T 出生点（一端）=====
	_box(Vector3(0, 0.3, 32), Vector3(16, 0.6, 10), mat_sand_dark)
	_box(Vector3(-10, 2, 34), Vector3(2, 4, 10), mat_wall)
	_box(Vector3(10, 2, 34), Vector3(2, 4, 10), mat_wall)
	_box(Vector3(0, 2, 40), Vector3(22, 4, 2), mat_wall)

	# ===== CT 出生点（另一端）=====
	_box(Vector3(0, 0.3, -34), Vector3(14, 0.6, 8), mat_sand_dark)
	_box(Vector3(0, 2, -40), Vector3(16, 4, 2), mat_wall)

	# ===== 建筑与掩体（沙镇房屋）=====
	_build_house(Vector3(-30, 0, -20), 8, 6, 8)
	_build_house(Vector3(30, 0, -24), 7, 5, 7)
	_build_house(Vector3(-12, 0, 12), 6, 4, 6)
	_build_house(Vector3(12, 0, -14), 6, 4, 6)

	# 随机散落的小箱（固定种子，保证可复现）
	for i in range(18):
		var x := _rng.randf_range(-38, 38)
		var z := _rng.randf_range(-38, 38)
		if abs(x) < 10 and abs(z) < 10:
			continue
		_box(Vector3(x, 0.4, z), Vector3(1.6, 0.8, 1.6), mat_crate)

	# 包点标记（A 蓝 / B 黄）
	_box(Vector3(28, 0.02, 12), Vector3(6, 0.04, 6), mat_blue)
	_box(Vector3(-28, 0.02, 18), Vector3(6, 0.04, 6), mat_crate)


## 生成一栋沙色房子（四面墙 + 顶）
func _build_house(pos: Vector3, w: float, h: float, d: float) -> void:
	var t := 0.5
	_box(pos + Vector3(0, h / 2, -d / 2), Vector3(w, h, t), mat_wall)
	_box(pos + Vector3(0, h / 2, d / 2), Vector3(w, h, t), mat_wall)
	_box(pos + Vector3(-w / 2, h / 2, 0), Vector3(t, h, d), mat_wall_dark)
	_box(pos + Vector3(w / 2, h / 2, 0), Vector3(t, h, d), mat_wall_dark)
	_box(pos + Vector3(0, h, 0), Vector3(w, t, d), mat_sand_dark)
