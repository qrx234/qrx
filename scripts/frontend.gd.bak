extends Node3D
## 前厅：游客登录 → 大厅（角色站位 / 选阵营 / 右下开始）→ 加载页 → 进入 dust2

const MAIN_SCENE := "res://scenes/main.tscn"

var _layer: CanvasLayer
var _root: Control
var _login: Control
var _lobby: Control
var _loading: Control
var _bar: ColorRect
var _bar_track: Control
var _pct: Label
var _status: Label
var _anim: AnimationPlayer
var _rim: OmniLight3D
var _cam: Camera3D
var _cam_base: Transform3D
var _time := 0.0
var _busy := false
var _prog := 0.0
var _side_seg: GlassSegmented


func _ready() -> void:
	_rim = $Rim
	_cam = $Camera3D
	_cam_base = _cam.transform
	_anim = $Soldier.find_child("AnimationPlayer", true, false)
	_build()
	_play_idle()


func _play_idle() -> void:
	if _anim == null:
		return
	var names := _anim.get_animation_list()
	var pick := ""
	for n in names:
		if "idle" in String(n).to_lower():
			pick = String(n)
			break
	if pick == "" and names.size() > 0:
		pick = String(names[0])
	if pick == "":
		return
	var a := _anim.get_animation(pick)
	if a != null:
		a.loop_mode = Animation.LOOP_LINEAR
	_anim.play(pick)


# ────────────────────────── UI ──────────────────────────

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)

	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_layer.add_child(bb)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UIKit.theme()
	_layer.add_child(_root)

	_build_login()
	_build_lobby()
	_build_loading()


func _build_login() -> void:
	_login = Control.new()
	_login.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_login)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_right = -640
	_login.add_child(center)

	var card := GlassPanel.new()
	card.corner_radius = 48.0
	card.blur_lod = 3.6
	card.tint_strength = 0.20
	card.rim_strength = 0.9
	card.custom_minimum_size = Vector2(580, 400)
	center.add_child(card)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(k, 46)
	m.add_theme_constant_override("margin_top", 44)
	m.add_theme_constant_override("margin_bottom", 40)
	card.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)

	var t := UIKit.title("沙镇突击", 52)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	var sub := UIKit.caption("COUNTER-STRIKE 风格 · DE_DUST2")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 54)
	vb.add_child(sp)

	var btn := UIKit.pill_button("游客登录", true, 62)
	btn.pressed.connect(_on_login)
	vb.add_child(btn)

	var tip := UIKit.caption("仅支持游客登录，无需注册与手机号")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)


func _build_lobby() -> void:
	_lobby = Control.new()
	_lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby.visible = false
	_root.add_child(_lobby)

	# 左上角玩家名片
	var chip := PanelContainer.new()
	chip.position = Vector2(44, 40)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1, 1, 1, 0.09)
	csb.set_corner_radius_all(24)
	csb.content_margin_left = 20
	csb.content_margin_right = 20
	csb.content_margin_top = 9
	csb.content_margin_bottom = 9
	csb.border_color = Color(1, 1, 1, 0.10)
	csb.set_border_width_all(1)
	chip.add_theme_stylebox_override("panel", csb)
	chip.add_child(UIKit.label(GameSettings.player_name, 19, UIKit.TEXT))
	_lobby.add_child(chip)

	# 右上角设置
	var gear := UIKit.round_button("⚙", 60)
	gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -104
	gear.offset_top = 34
	gear.offset_right = -44
	gear.offset_bottom = 94
	gear.pressed.connect(func(): SettingsPanel.open(self))
	_lobby.add_child(gear)

	# 底部：阵营 + 开始
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 48
	bottom.offset_top = -186
	bottom.offset_right = -48
	bottom.offset_bottom = -44
	bottom.add_theme_constant_override("separation", 24)
	_lobby.add_child(bottom)

	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 8)
	var sl := UIKit.caption("选择阵营")
	side_box.add_child(sl)
	_side_seg = GlassSegmented.new()
	_side_seg.setup(["匪徒", "反恐精英"], 0 if GameSettings.side == "T" else 1)
	_side_seg.custom_minimum_size = Vector2(320, 60)
	_side_seg.size = Vector2(320, 60)
	_side_seg.changed.connect(_on_side_changed)
	side_box.add_child(_side_seg)
	bottom.add_child(side_box)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)

	var start := UIKit.pill_button("开始游戏", true, 70)
	start.custom_minimum_size = Vector2(280, 70)
	start.size_flags_vertical = Control.SIZE_SHRINK_END
	start.pressed.connect(_start_game)
	bottom.add_child(start)


func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	_root.add_child(_loading)

	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.014, 0.02, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -80
	_loading.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	center.add_child(vb)

	var t := UIKit.title("正在加载战场", 34)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := UIKit.caption("de_dust2 · 沙镇")
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)

	_status = UIKit.caption("")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(_status)

	_bar_track = Control.new()
	_bar_track.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_track.offset_top = -6
	_bar_track.clip_contents = true
	_loading.add_child(_bar_track)

	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.10)
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_track.add_child(track)

	_bar = ColorRect.new()
	_bar.color = Color(1, 0.62, 0.16, 1)
	_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_bar.offset_right = 0
	_bar_track.add_child(_bar)

	_pct = UIKit.label("0%", 18, Color(1, 1, 1, 0.75))
	_pct.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_pct.offset_left = -130
	_pct.offset_top = -46
	_pct.offset_right = -24
	_pct.offset_bottom = -14
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loading.add_child(_pct)


func _on_side_changed(i: int) -> void:
	GameSettings.side = "T" if i == 0 else "CT"
	GameSettings.save_cfg()
	if _rim != null:
		_rim.light_color = Color(1, 0.55, 0.22) if i == 0 else Color(0.32, 0.62, 1.0)


func _on_login() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_login, "modulate:a", 0.0, 0.22)
	tw.tween_property(_login, "position:y", -26.0, 0.22)
	tw.chain().tween_callback(func():
		_login.visible = false
		_lobby.visible = true
		_fade_in_lobby())


func _fade_in_lobby() -> void:
	_lobby.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_lobby, "modulate:a", 1.0, 0.28)


func _start_game() -> void:
	if _busy:
		return
	_busy = true
	_lobby.hide()
	_loading.show()
	_bar.size = Vector2(0, 6)
	_status.text = "解压战场资源…"
	ResourceLoader.load_threaded_request(MAIN_SCENE, "PackedScene", true)


func _process(delta: float) -> void:
	_time += delta
	if _cam != null:
		var b := Basis.from_euler(Vector3(sin(_time * 0.42) * 0.012, sin(_time * 0.26) * 0.022, 0))
		_cam.transform = Transform3D(_cam_base.basis * b, _cam_base.origin)

	if not _busy:
		return

	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(MAIN_SCENE, prog)
	var target: float = prog[0] if prog.size() > 0 else 0.0
	_prog = lerp(_prog, target, min(1.0, delta * 6.0))
	_set_progress(_prog)

	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_status.text = "进入战场"
		_set_progress(1.0)
		var ps: PackedScene = ResourceLoader.load_threaded_get(MAIN_SCENE)
		await get_tree().create_timer(0.25).timeout
		get_tree().change_scene_to_packed(ps)
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_status.text = "加载失败，请重启游戏"
		_busy = false


func _set_progress(p: float) -> void:
	if _bar_track == null:
		return
	var w := _bar_track.size.x
	_bar.size = Vector2(max(0.0, w * p), 6)
	_pct.text = "%d%%" % int(round(p * 100.0))
