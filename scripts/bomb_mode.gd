extends Node
## 爆破模式管理器（全局单例 BombMode）
## 阶段：准备(买枪) → 战斗 → 下包 → 引爆/拆除 → 回合结算
## 玩家为进攻方(攻方下包)，敌人为守方机器人。
## 通过 CanvasLayer 自己绘制 HUD，避免改动现有 hud.gd。

signal phase_changed(phase: String)
signal bomb_planted()
signal round_won(attacker: bool)

enum Phase { PREP, COMBAT, PLANTING, PLANTED, EXPLODED, DEFUSED, ENDED }

const PHASE_TIME := {
	Phase.PREP: 20.0,       # 准备/买枪
	Phase.COMBAT: 120.0,    # 战斗阶段
	Phase.PLANTED: 40.0,    # 下包后引爆倒计时
}
const SITE_A := Vector3(28, 0.1, 12)
const SITE_B := Vector3(-28, 0.1, 18)
const PLANT_RANGE := 4.0

var phase: int = Phase.PREP
var time_left: float = PHASE_TIME[Phase.PREP]
var score_attack: int = 0
var score_defend: int = 0
var round: int = 1
var planting_progress: float = 0.0

var _layer: CanvasLayer
var _score_ally: Label
var _score_enemy: Label
var _clock: Label
var _phase_label: Label
var _plant_prompt: Label
var _plant_bar: ColorRect
var _banner: Label
var _killfeed: VBoxContainer
var _weapon_label: Label
var _spike_mesh: Node3D
var _planted_at: Vector3
var _player: Node3D
var _active := false
var _banner_timer: float = 0.0

const RED := Color(1.0, 0.275, 0.333)
const CREAM := Color(0.925, 0.910, 0.878)
const GOLD := Color(1.0, 0.78, 0.18)


func begin(player: Node3D) -> void:
	_player = player
	_active = true
	_build_hud()
	_start_round()


func end() -> void:
	_active = false
	if _layer != null:
		_layer.queue_free()
		_layer = null


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 8
	_layer.name = "BombModeHUD"
	# 挂到当前场景根
	var tree := _player.get_tree()
	tree.root.add_child.call_deferred(_layer)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 340
	top.offset_right = -340
	top.offset_top = 20
	top.offset_bottom = 80
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 24)
	_layer.add_child(top)

	_score_ally = _mk_label("0", 34, CREAM, true)
	_score_enemy = _mk_label("0", 34, CREAM, true)
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_clock = _mk_label("0:20", 30, CREAM, true)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label = _mk_label("准备阶段", 14, RED)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_clock)
	mid.add_child(_phase_label)
	top.add_child(_score_ally)
	top.add_child(mid)
	top.add_child(_score_enemy)

	# 下包提示
	_plant_prompt = _mk_label("前往 A / B 包点安放爆能器", 18, GOLD, true)
	_plant_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_plant_prompt.offset_left = -300
	_plant_prompt.offset_right = 300
	_plant_prompt.offset_top = -220
	_plant_prompt.offset_bottom = -180
	_plant_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_plant_prompt)

	# 下包进度条
	_plant_bar = ColorRect.new()
	_plant_bar.color = RED
	_plant_bar.set_anchors_preset(Control.PRESET_CENTER)
	_plant_bar.offset_left = -120
	_plant_bar.offset_right = -120
	_plant_bar.offset_top = -170
	_plant_bar.offset_bottom = -162
	_layer.add_child(_plant_bar)

	# 大字横幅（回合结果）
	_banner = _mk_label("", 48, RED, true)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = -60
	_banner.offset_bottom = 20
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_banner)

	# 击杀提示（右上角）
	_killfeed = VBoxContainer.new()
	_killfeed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_killfeed.offset_left = -360
	_killfeed.offset_right = -30
	_killfeed.offset_top = 96
	_killfeed.offset_bottom = 200
	_killfeed.alignment = BoxContainer.ALIGNMENT_END
	_layer.add_child(_killfeed)

	# 右下角武器名 + 皮肤
	_weapon_label = _mk_label("幻影 PHANTOM", 20, CREAM, true)
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_weapon_label.offset_left = -360
	_weapon_label.offset_right = -40
	_weapon_label.offset_top = -110
	_weapon_label.offset_bottom = -70
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_layer.add_child(_weapon_label)


func _start_round() -> void:
	phase = Phase.PREP
	time_left = PHASE_TIME[Phase.PREP]
	planting_progress = 0.0
	_clear_spike()
	_show_banner("第 %d 回合 · 准备" % round, 1.6)
	phase_changed.emit("准备")


func _process(delta: float) -> void:
	if not _active or _player == null or not is_instance_valid(_player):
		return
	if _banner_timer > 0:
		_banner_timer -= delta
		if _banner_timer <= 0:
			_banner.text = ""

	time_left -= delta

	match phase:
		Phase.PREP:
			_phase_label.text = "准备阶段 · 购买武器"
			if time_left <= 0:
				_set_phase(Phase.COMBAT)
		Phase.COMBAT:
			_phase_label.text = "战斗阶段 · 安放爆能器"
			if _player_near_site() and Input.is_action_just_pressed("plant"):
				_set_phase(Phase.PLANTING)
			# 全部敌人死亡 → 攻方胜
			if _all_enemies_dead():
				_end_round(true)
		Phase.PLANTING:
			_phase_label.text = "正在安放爆能器…"
			planting_progress += delta / 4.0
			_plant_bar.offset_right = -120 + 240 * clampf(planting_progress, 0, 1)
			if planting_progress >= 1.0:
				_plant_spike()
				_set_phase(Phase.PLANTED)
		Phase.PLANTED:
			_phase_label.text = "爆能器已安放 · 守住它！"
			if time_left <= 0:
				_explode()
		_:
			pass

	_update_hud()


func _update_hud() -> void:
	_clock.text = _fmt_time(time_left)
	_score_ally.text = str(score_attack)
	_score_enemy.text = str(score_defend)
	match phase:
		Phase.COMBAT:
			if _player_near_site():
				_plant_prompt.text = "按 E / 点击下包按钮 安放爆能器"
				_plant_prompt.visible = true
			else:
				_plant_prompt.text = "前往 A / B 包点安放爆能器"
				_plant_prompt.visible = true
			_plant_bar.offset_right = -120
		Phase.PLANTING:
			_plant_prompt.text = "安放中… 保持不动"
		Phase.PLANTED:
			_plant_prompt.text = "◆ 爆能器已安放 · 倒计时引爆"
		_:
			_plant_prompt.visible = false


func _set_phase(p: int) -> void:
	phase = p
	time_left = PHASE_TIME.get(p, 0.0)
	phase_changed.emit(["准备", "战斗", "下包", "已安放", "引爆", "拆除", "结束"][p])


func _player_near_site() -> bool:
	if _player == null:
		return false
	var pos: Vector3 = _player.global_position
	return pos.distance_to(SITE_A) < PLANT_RANGE or pos.distance_to(SITE_B) < PLANT_RANGE


func _plant_spike() -> void:
	var nearest := SITE_A if _player.global_position.distance_to(SITE_A) < _player.global_position.distance_to(SITE_B) else SITE_B
	_planted_at = nearest
	# 程序化生成一个爆能器模型（发光红柱 + 底座）
	_spike_mesh = Node3D.new()
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.3
	cyl.height = 0.5
	base.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.14, 0.16)
	m.metallic = 0.7
	base.material_override = m
	_spike_mesh.add_child(base)
	var core := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.14
	core.mesh = sph
	var cm := StandardMaterial3D.new()
	cm.albedo_color = RED
	cm.emission = RED
	cm.emission_energy_multiplier = 3.0
	core.material_override = cm
	core.position.y = 0.35
	core.name = "Core"
	_spike_mesh.add_child(core)
	_player.get_tree().root.add_child(_spike_mesh)
	_spike_mesh.global_position = _planted_at + Vector3(0, 0.25, 0)
	_show_banner("爆能器已安放", 2.0)
	bomb_planted.emit()


func _explode() -> void:
	_show_banner("爆能器引爆！进攻方胜利", 3.0)
	_clear_spike()
	_end_round(true)


func _defuse() -> void:
	_show_banner("爆能器被拆除！防守方胜利", 3.0)
	_clear_spike()
	_end_round(false)


func _all_enemies_dead() -> bool:
	var tree := _player.get_tree()
	var enemies := tree.get_nodes_in_group("enemies")
	for e in enemies:
		if is_instance_valid(e) and e.has_method("damage"):
			return false
	return true


func _end_round(attacker_win: bool) -> void:
	if attacker_win:
		score_attack += 1
	else:
		score_defend += 1
	round += 1
	_set_phase(Phase.ENDED)
	round_won.emit(attacker_win)
	await _player.get_tree().create_timer(3.0).timeout
	if _active:
		_player.get_tree().reload_current_scene()


func _clear_spike() -> void:
	if _spike_mesh != null and is_instance_valid(_spike_mesh):
		_spike_mesh.queue_free()
		_spike_mesh = null


## 更新右下角武器名 + 已装备皮肤
func set_weapon(display_name: String, skin_file: String) -> void:
	if _weapon_label == null:
		return
	var txt := display_name
	if not skin_file.is_empty():
		var skin_name := skin_file.trim_suffix(".png").split("__")
		if skin_name.size() > 1:
			txt += "\n" + String(skin_name[skin_name.size() - 1])
	_weapon_label.text = txt


## 击杀反馈：右上角弹出「捷风头像 ⟶ 击杀」横条
func on_kill(headshot := false) -> void:
	if _killfeed == null:
		return
	var fb := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.13, 0.85)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	fb.add_theme_stylebox_override("panel", sb)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = load("res://valo_assets/agents/jett_killfeed.png") as Texture2D
	inner.add_child(icon)
	var txt := _mk_label("捷风  " + ("☠ 爆头" if headshot else "⟶ 击杀"), 18, CREAM, true)
	inner.add_child(txt)
	fb.add_child(inner)
	_killfeed.add_child(fb)
	while _killfeed.get_child_count() > 4:
		_killfeed.get_child(0).queue_free()
	await _player.get_tree().create_timer(4.0).timeout
	if is_instance_valid(fb):
		fb.queue_free()


func _show_banner(text: String, dur: float) -> void:
	if _banner == null:
		return
	_banner.text = text
	_banner_timer = dur


func _fmt_time(t: float) -> String:
	var s := maxi(0, int(t))
	return "%d:%02d" % [s / 60, s % 60]


func _mk_label(text: String, size: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
