extends Node3D
## 瓦洛兰特重制版 · 大厅
## 捷风立绘摆 pose（左右滑动视差转向） + 地图选择 + 军械库换肤 + 爆破模式开始

const MAIN_SCENE := "res://scenes/main.tscn"

var _layer: CanvasLayer
var _root: Control

var _hero: TextureRect          # 捷风立绘
var _heroShadow: ColorRect      # 立绘背后的光晕
var _heroAngle := 0.0           # 当前视差角度（-1..1）
var _heroTarget := 0.0
var _dragging := false
var _dragStart := 0.0

var _mapStrip: HBoxContainer
var _mapNameLabel: Label
var _mapCounter: Label

var _bagPanel: Control          # 军械库抽屉
var _bagWeaponList: VBoxContainer
var _bagSkinGrid: GridContainer
var _bagWeaponTitle: Label
var _bagSkinCount: Label
var _bagCurrentWeapon := "狂徒"

var _loading: Control
var _bar: ColorRect
var _pct: Label
var _status: Label
var _busy := false
var _prog := 0.0
var _time := 0.0

const RED := Color(1.0, 0.275, 0.333)   # 瓦洛兰特红 #ff4655
const CREAM := Color(0.925, 0.910, 0.878) # #ece8e1
const DARK := Color(0.055, 0.098, 0.137)  # #0f1923


func _ready() -> void:
	if OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_refresh_maps()
	_open_bag_weapon(_bagCurrentWeapon)


# ══════════════════════════ UI 构建 ══════════════════════════

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_root)
	# 全局中文字体：让所有 Label/Button 正常显示中文
	var cn_font := load("res://valo_assets/fonts/NotoSansSC.otf") as Font
	if cn_font != null:
		var theme := Theme.new()
		theme.default_font = cn_font
		_root.theme = theme

	var bg := ColorRect.new()
	bg.color = DARK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	# 背景斜纹装饰
	var deco := Label.new()
	deco.text = "VALORANT"
	deco.set_anchors_preset(Control.PRESET_CENTER)
	deco.offset_left = -500
	deco.offset_right = 500
	deco.offset_top = -200
	deco.offset_bottom = 200
	deco.add_theme_font_size_override("font_size", 180)
	deco.add_theme_color_override("font_color", Color(1, 1, 1, 0.025))
	deco.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deco.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(deco)

	_build_hero()
	_build_topbar()
	_build_left_info()
	_build_map_picker()
	_build_start_button()
	_build_bag()
	_build_loading()


# ---- 中央捷风主角 ----
func _build_hero() -> void:
	_heroShadow = ColorRect.new()
	_heroShadow.set_anchors_preset(Control.PRESET_CENTER)
	_heroShadow.offset_left = -240
	_heroShadow.offset_right = 240
	_heroShadow.offset_top = -330
	_heroShadow.offset_bottom = 330
	_heroShadow.color = Color(RED.r, RED.g, RED.b, 0.10)
	_heroShadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_heroShadow)

	_hero = TextureRect.new()
	var tex := _load_tex("res://valo_assets/agents/jett_full.png")
	if tex == null:
		tex = _load_tex("res://valo_assets/agents/full_捷风.png")
	_hero.texture = tex
	_hero.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.custom_minimum_size = Vector2(720, 660)
	_root.add_child(_hero)
	# anchor 固定在左上角(0,0)，实际居中位置由 _layout_hero() 按视口尺寸计算，
	# 避免 Godot 锚点与 position 互相覆盖。
	_hero.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_layout_hero()
	_root.resized.connect(_layout_hero)

	var plate := VBoxContainer.new()
	plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	plate.offset_left = -300
	plate.offset_right = 300
	plate.offset_top = -158
	plate.offset_bottom = -118
	plate.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var role := _label("决斗者 // DUELIST", 16, RED)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(role)
	var nm := _label("J E T T  ·  捷 风", 28, CREAM, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(nm)
	var tip := _label("← 左右滑动 转动角色 →", 14, Color(1, 1, 1, 0.45))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(tip)
	_root.add_child(plate)

	# 全屏拖拽监听层
	var drag := Control.new()
	drag.set_anchors_preset(Control.PRESET_FULL_RECT)
	drag.mouse_filter = Control.MOUSE_FILTER_STOP
	drag.gui_input.connect(_on_hero_drag)
	_root.add_child(drag)


func _build_topbar() -> void:
	var chip := PanelContainer.new()
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 40
	chip.offset_top = 34
	chip.offset_right = 300
	chip.offset_bottom = 100
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.set_corner_radius_all(12)
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.set_border_width_all(1)
	sb.content_margin_left = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	chip.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	chip.add_child(hb)
	var av := PanelContainer.new()
	av.custom_minimum_size = Vector2(38, 38)
	var avsb := StyleBoxFlat.new()
	avsb.bg_color = RED
	avsb.set_corner_radius_all(8)
	av.add_theme_stylebox_override("panel", avsb)
	var avl := _label("V", 22, CREAM, true)
	avl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(avl)
	hb.add_child(av)
	var vb := VBoxContainer.new()
	vb.add_child(_label(GameSettings.player_name, 17, CREAM, true))
	vb.add_child(_label("LV.99 · 不朽", 12, Color(1, 1, 1, 0.5)))
	hb.add_child(vb)
	_root.add_child(chip)

	var vp := PanelContainer.new()
	vp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	vp.offset_left = -250
	vp.offset_top = 34
	vp.offset_right = -150
	vp.offset_bottom = 100
	var vsb := StyleBoxFlat.new()
	vsb.bg_color = Color(1, 1, 1, 0.06)
	vsb.set_corner_radius_all(12)
	vp.add_theme_stylebox_override("panel", vsb)
	vp.add_child(_label("◆ 0 VP", 18, CREAM, true))
	_root.add_child(vp)

	var bag_btn := _icon_button("🎒", Vector2(1035, 34))
	bag_btn.pressed.connect(_open_bag)
	_root.add_child(bag_btn)
	var set_btn := _icon_button("⚙", Vector2(1140, 34))
	set_btn.pressed.connect(func(): SettingsPanel.open(self))
	_root.add_child(set_btn)


func _build_left_info() -> void:
	var info := VBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	info.offset_left = 40
	info.offset_top = 200
	info.offset_right = -900
	info.offset_bottom = -420
	info.add_theme_constant_override("separation", 6)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(_label("// 当前模式", 14, RED))
	info.add_child(_label("爆破模式", 38, CREAM, true))
	info.add_child(_label("STANDARD · 先赢 13 回合", 14, Color(1, 1, 1, 0.5)))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	info.add_child(sp)
	info.add_child(_label("地图：", 15, Color(1, 1, 1, 0.6)))
	_mapNameLabel = _label("亚海悬城", 20, CREAM, true)
	info.add_child(_mapNameLabel)
	info.add_child(_label("Bot 难度：普通", 15, Color(1, 1, 1, 0.6)))
	_root.add_child(info)


func _build_map_picker() -> void:
	var picker := VBoxContainer.new()
	picker.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	picker.offset_left = 40
	picker.offset_right = -320
	picker.offset_top = -230
	picker.offset_bottom = -40
	picker.add_theme_constant_override("separation", 8)

	var head := HBoxContainer.new()
	head.add_child(_label("选择地图 // SELECT MAP", 15, Color(1, 1, 1, 0.7)))
	_mapCounter = _label("01 / 27", 15, RED)
	_mapCounter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_mapCounter)
	picker.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 150)
	_mapStrip = HBoxContainer.new()
	_mapStrip.add_theme_constant_override("separation", 12)
	scroll.add_child(_mapStrip)
	picker.add_child(scroll)
	_root.add_child(picker)


func _build_start_button() -> void:
	var start := Button.new()
	start.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	start.offset_left = -260
	start.offset_top = -190
	start.offset_right = -40
	start.offset_bottom = -40
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	start.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(1.1, 0.35, 0.42)
	start.add_theme_stylebox_override("hover", sbh)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := _label("开始游戏", 30, CREAM, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var st := _label("START  ▶", 14, Color(1, 1, 1, 0.8))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(st)
	start.add_child(vb)
	start.pressed.connect(_start_game)
	_root.add_child(start)


func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.014, 0.02, 0.98)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -100
	_loading.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)
	var t := _label("正在部署战场", 40, CREAM, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	_status = _label("加载资源…", 16, Color(1, 1, 1, 0.6))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status)
	_bar = ColorRect.new()
	_bar.color = RED
	_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bar.offset_left = -520
	_bar.offset_right = 520
	_bar.offset_top = 120
	_bar.offset_bottom = 126
	_loading.add_child(_bar)
	_pct = _label("0%", 18, CREAM)
	_pct.set_anchors_preset(Control.PRESET_CENTER)
	_pct.offset_left = -60
	_pct.offset_right = 60
	_pct.offset_top = 138
	_pct.offset_bottom = 170
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(_pct)
	_root.add_child(_loading)


# ══════════════════════════ 军械库（背包） ══════════════════════════

func _build_bag() -> void:
	_bagPanel = Control.new()
	_bagPanel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bagPanel.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bagPanel.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 60
	panel.offset_right = -60
	panel.offset_top = 50
	panel.offset_bottom = -50
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.07, 0.10, 0.14, 0.98)
	psb.set_corner_radius_all(16)
	psb.content_margin_left = 28
	psb.content_margin_right = 28
	psb.content_margin_top = 22
	psb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", psb)
	_bagPanel.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 14)
	panel.add_child(root_vb)

	var head := HBoxContainer.new()
	head.add_child(_label("军械库 // ARSENAL", 30, CREAM, true))
	var note := _label("点击皮肤卡片装备 · 未装备则使用原皮", 15, Color(1, 1, 1, 0.5))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(note)
	var close := Button.new()
	close.text = "✕ 关闭"
	close.pressed.connect(_close_bag)
	head.add_child(close)
	root_vb.add_child(head)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root_vb.add_child(body)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(180, 0)
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(1, 1, 1, 0.04)
	lsb.set_corner_radius_all(10)
	left.add_theme_stylebox_override("panel", lsb)
	var lscroll := ScrollContainer.new()
	lscroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bagWeaponList = VBoxContainer.new()
	_bagWeaponList.add_theme_constant_override("separation", 4)
	lscroll.add_child(_bagWeaponList)
	left.add_child(lscroll)
	body.add_child(left)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rh := HBoxContainer.new()
	_bagWeaponTitle = _label("狂徒", 24, RED, true)
	rh.add_child(_bagWeaponTitle)
	_bagSkinCount = _label("0 款皮肤", 15, Color(1, 1, 1, 0.5))
	_bagSkinCount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(_bagSkinCount)
	right.add_child(rh)
	var sscroll := ScrollContainer.new()
	sscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bagSkinGrid = GridContainer.new()
	_bagSkinGrid.columns = 5
	_bagSkinGrid.add_theme_constant_override("hseparation", 12)
	_bagSkinGrid.add_theme_constant_override("vseparation", 12)
	sscroll.add_child(_bagSkinGrid)
	right.add_child(sscroll)
	body.add_child(right)

	_root.add_child(_bagPanel)


func _open_bag() -> void:
	_bagPanel.visible = true


func _close_bag() -> void:
	_bagPanel.visible = false


func _open_bag_weapon(weapon: String) -> void:
	_bagCurrentWeapon = weapon
	_bagWeaponTitle.text = weapon
	var skins := ValoData.skins_for(weapon)
	_bagSkinCount.text = "%d 款皮肤" % skins.size()

	for c in _bagWeaponList.get_children():
		c.queue_free()
	for w in ValoData.weapons():
		var b := Button.new()
		b.text = String(w)
		b.toggle_mode = true
		b.button_pressed = (String(w) == weapon)
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(1, 1, 1, 0.05)
		bsb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", bsb)
		var asb := bsb.duplicate()
		asb.bg_color = RED
		b.add_theme_stylebox_override("pressed", asb)
		b.pressed.connect(func(): _open_bag_weapon(String(w)))
		_bagWeaponList.add_child(b)

	for c in _bagSkinGrid.get_children():
		c.queue_free()
	_bagSkinGrid.add_child(_make_skin_card(weapon, "", "原皮"))
	for s in skins:
		var parts: PackedStringArray = String(s).trim_suffix(".png").split("__")
		var skin_name: String = parts[parts.size() - 1]
		_bagSkinGrid.add_child(_make_skin_card(weapon, String(s), skin_name))


func _make_skin_card(weapon: String, file: String, display: String) -> Control:
	var card := Button.new()
	card.custom_minimum_size = Vector2(150, 130)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1, 1, 1, 0.05)
	csb.set_corner_radius_all(8)
	csb.border_color = Color(1, 1, 1, 0.08)
	csb.set_border_width_all(1)
	card.add_theme_stylebox_override("normal", csb)
	var is_eq := (ValoData.equipped_skin(weapon) == file)
	if is_eq:
		csb.border_color = RED
		csb.set_border_width_all(3)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	var img := TextureRect.new()
	img.custom_minimum_size = Vector2(120, 78)
	img.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if file.is_empty():
		img.texture = _load_tex("res://valo_assets/weapons/%s.png" % weapon)
	else:
		img.texture = _load_tex(ValoData.skin_path(weapon, file))
	vb.add_child(img)
	var nm := _label(display, 12, CREAM)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.custom_minimum_size = Vector2(140, 0)
	vb.add_child(nm)
	if is_eq:
		var eq := _label("✓ 已装备", 11, RED)
		eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(eq)
	card.add_child(vb)
	card.pressed.connect(func():
		ValoData.equip(weapon, file)
		_open_bag_weapon(weapon))
	return card


# ══════════════════════════ 地图选择 ══════════════════════════

func _refresh_maps() -> void:
	for c in _mapStrip.get_children():
		c.queue_free()
	for i in range(ValoData.map_count()):
		var m := ValoData.map_at(i)
		var card := Button.new()
		card.custom_minimum_size = Vector2(210, 130)
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(1, 1, 1, 0.05)
		csb.set_corner_radius_all(8)
		card.add_theme_stylebox_override("normal", csb)
		var asb := csb.duplicate()
		asb.border_color = RED
		asb.set_border_width_all(3)
		card.add_theme_stylebox_override("pressed", asb)
		card.button_pressed = (i == ValoData.selected_map)
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		var img := TextureRect.new()
		img.custom_minimum_size = Vector2(200, 90)
		img.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture = _load_tex(m["splash"])
		vb.add_child(img)
		var ml := _label(String(m["name"]), 15, CREAM)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(ml)
		card.add_child(vb)
		card.pressed.connect(func(): _select_map(i))
		_mapStrip.add_child(card)
	_update_map_info()


func _select_map(i: int) -> void:
	ValoData.select_map(i)
	var idx := 0
	for c in _mapStrip.get_children():
		c.button_pressed = (idx == ValoData.selected_map)
		idx += 1
	_update_map_info()


func _update_map_info() -> void:
	var m := ValoData.current_map()
	_mapNameLabel.text = String(m["name"])
	_mapCounter.text = "%02d / %02d" % [ValoData.selected_map + 1, ValoData.map_count()]


# ══════════════════════════ 交互 ══════════════════════════

func _on_hero_drag(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_dragStart = event.position.x
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
		_dragStart = event.position.x
	elif event is InputEventMouseMotion and _dragging:
		var dx: float = event.position.x - _dragStart
		_heroTarget = clampf(_heroTarget + dx / 300.0, -1.0, 1.0)
		_dragStart = event.position.x
	elif event is InputEventScreenDrag and _dragging:
		_heroTarget = clampf(_heroTarget + event.relative.x / 300.0, -1.0, 1.0)


func _start_game() -> void:
	if _busy:
		return
	_busy = true
	_loading.visible = true
	_bar.size.x = 0
	_status.text = "部署战场资源…"
	ResourceLoader.load_threaded_request(MAIN_SCENE, "PackedScene", true)


# 按视口尺寸把捷风立绘放到屏幕正中（偏右一点，给左侧信息面板留空间）
func _layout_hero() -> void:
	if _hero == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var h: float = clampf(vp.y * 0.92, 360, 900)
	var w: float = h
	_hero.size = Vector2(w, h)
	var center_x: float = vp.x * 0.56
	var center_y: float = vp.y * 0.50
	_hero.position = Vector2(center_x - w / 2.0, center_y - h / 2.0)
	_hero.pivot_offset = Vector2(w / 2.0, h / 2.0)


func _process(delta: float) -> void:
	_time += delta
	_heroAngle = lerp(_heroAngle, _heroTarget, clampf(delta * 6, 0, 1))
	_heroTarget = lerp(_heroTarget, 0.0, clampf(delta * 0.25, 0, 1))
	_hero.scale.x = 1.0 - abs(_heroAngle) * 0.15
	_hero.rotation = deg_to_rad(_heroAngle * 3.0)
	var base_center_x: float = get_viewport().get_visible_rect().size.x * 0.56
	_hero.position.x = base_center_x - _hero.size.x / 2.0 + _heroAngle * 60.0
	_heroShadow.position.x = _heroAngle * 30.0

	if not _busy:
		return
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(MAIN_SCENE, prog)
	var target: float = prog[0] if prog.size() > 0 else 0.0
	_prog = lerp(_prog, target, min(1.0, delta * 6))
	_bar.size.x = 1040 * _prog
	_pct.text = "%d%%" % int(round(_prog * 100))
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_status.text = "进入战场"
		var ps: PackedScene = ResourceLoader.load_threaded_get(MAIN_SCENE)
		await get_tree().create_timer(0.2).timeout
		get_tree().change_scene_to_packed(ps)
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_status.text = "加载失败，请重启游戏"
		_busy = false


# ══════════════════════════ 工具 ══════════════════════════

func _label(text: String, size: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _icon_button(icon: String, pos: Vector2) -> Button:
	var b := Button.new()
	b.text = icon
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b.offset_left = pos.x
	b.offset_top = pos.y
	b.offset_right = pos.x + 90
	b.offset_bottom = pos.y + 58
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _load_tex(path: String) -> Texture2D:
	# 导出后 PNG 会变成 .ctex，FileAccess.file_exists 对源 png 会返回 false，
	# 因此直接用 ResourceLoader.exists 判断，再 load。
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
