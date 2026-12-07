class_name SettingsPanel
extends CanvasLayer
## 游戏内设置：帧率 / 视角灵敏度 / 陀螺仪 / 陀螺仪灵敏度
## 全部用 iOS 风格胶囊控件（分段滑块 + 白点开关），面板本身是液态玻璃。

signal closed
signal request_layout_edit

var _root: Control
var _dim: ColorRect
var _card: GlassPanel
var _gyro_seg_wrap: Control
var _gyro_switch: GlassSwitch

static var _opened: SettingsPanel = null


static func any_open() -> bool:
	return _opened != null and is_instance_valid(_opened)


static func open(parent: Node) -> SettingsPanel:
	if any_open():
		return _opened
	var p := SettingsPanel.new()
	p.layer = 40
	parent.add_child(p)
	_opened = p
	return p


func _ready() -> void:
	_build()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UIKit.theme()
	add_child(_root)

	var bb := BackBufferCopy.new()
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(bb)
	move_child(bb, 0)

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.05, 0.46)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close())
	_root.add_child(_dim)

	_card = GlassPanel.new()
	_card.corner_radius = 44.0
	_card.blur_lod = 3.2
	_card.tint_strength = 0.12
	_card.rim_strength = 0.7
	_card.custom_minimum_size = Vector2(664, 620)
	_card.size = Vector2(664, 620)
	_root.add_child(_card)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 28)
	_card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	margin.add_child(vb)

	# ── 标题栏 ──
	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 56)
	var t := UIKit.title("设置", 32)
	head.add_child(t)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := UIKit.round_button("✕", 46)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)
	vb.add_child(head)
	vb.add_child(_gap(6))

	# ── 帧率 ──
	var seg_fps := GlassSegmented.new()
	seg_fps.setup(["30", "60", "90", "120"], GameSettings.fps_index)
	seg_fps.changed.connect(func(i):
		GameSettings.fps_index = i
		GameSettings.apply()
		GameSettings.save_cfg())
	vb.add_child(_row("帧率", "锁定渲染上限，越高越流畅也越耗电", seg_fps, 300))

	# ── 视角灵敏度 ──
	var seg_sens := GlassSegmented.new()
	seg_sens.setup(GameSettings.LEVELS, GameSettings.sens_level)
	seg_sens.changed.connect(func(i):
		GameSettings.sens_level = i
		GameSettings.apply()
		GameSettings.save_cfg())
	vb.add_child(_row("灵敏度", "滑动屏幕转视角的速度", seg_sens, 300))

	# ── 陀螺仪开关 ──
	_gyro_switch = GlassSwitch.new()
	_gyro_switch.setup(GameSettings.gyro_enabled)
	_gyro_switch.toggled.connect(func(on):
		GameSettings.gyro_enabled = on
		GameSettings.save_cfg()
		_apply_gyro_dim())
	vb.add_child(_row("陀螺仪", "倾斜手机微调准心", _gyro_switch, 88, 50))

	# ── 陀螺仪灵敏度 ──
	var seg_gyro := GlassSegmented.new()
	seg_gyro.setup(GameSettings.LEVELS, GameSettings.gyro_level)
	seg_gyro.changed.connect(func(i):
		GameSettings.gyro_level = i
		GameSettings.save_cfg())
	var gyro_row := _row("陀螺仪灵敏度", "", seg_gyro, 300)
	_gyro_seg_wrap = gyro_row
	vb.add_child(gyro_row)
	_apply_gyro_dim()

	vb.add_child(_gap(14))

	# ── 底部操作 ──
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	var edit_btn := UIKit.pill_button("自定义键位", false, 54)
	edit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_btn.pressed.connect(func():
		request_layout_edit.emit()
		close())
	btns.add_child(edit_btn)
	var reset_btn := UIKit.pill_button("恢复默认", false, 54)
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.pressed.connect(func():
		GameSettings.fps_index = 3
		GameSettings.sens_level = 1
		GameSettings.gyro_enabled = false
		GameSettings.gyro_level = 1
		GameSettings.apply()
		GameSettings.save_cfg()
		close()
		open(get_parent()))
	btns.add_child(reset_btn)
	vb.add_child(btns)

	vb.add_child(_gap(12))

	var done := UIKit.pill_button("完成", true, 58)
	done.pressed.connect(close)
	vb.add_child(done)

	# 进入动画
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.94, 0.94)
	_card.pivot_offset = _card.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.18)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _apply_gyro_dim() -> void:
	if _gyro_seg_wrap == null:
		return
	_gyro_seg_wrap.modulate = Color(1, 1, 1, 1) if GameSettings.gyro_enabled else Color(1, 1, 1, 0.38)


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _row(label_text: String, caption_text: String, control: Control, cw: float, ch: float = 52) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 96)
	row.add_theme_constant_override("separation", 18)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UIKit.label(label_text, 23, UIKit.TEXT)
	left.add_child(l)
	if caption_text != "":
		var c := UIKit.caption(caption_text)
		left.add_child(c)
	row.add_child(left)

	control.custom_minimum_size = Vector2(cw, ch)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(cw, 56)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_END
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(holder)
	control.size = Vector2(cw, ch)
	holder.add_child(control)
	control.position = Vector2(0, max(0.0, (56.0 - ch) * 0.5))

	return row


func _recenter() -> void:
	if _card == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_card.size = Vector2(664, 620)
	_card.position = (vp - _card.size) * 0.5


func _process(_d: float) -> void:
	_recenter()


func close() -> void:
	_opened = null
	closed.emit()
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_opened = null
