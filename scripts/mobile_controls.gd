extends CanvasLayer
## 触屏控制层：左摇杆移动、右半屏拖拽转视角、动作按钮、键位可拖动自定义。
## 通过 Input.action_press/release 驱动原有玩家逻辑，不改键鼠玩法。

const CFG := "user://touch_layout.cfg"

var player: Node = null

# 可调参数（设置面板修改并持久化）
var look_sens: float = 0.0042
var stick_radius: float = 110.0
var joystick_deadzone: float = 0.12

# 归一化布局（相对视口 0..1）
var layout: Dictionary = {
	"stick": Vector2(0.16, 0.70),
	"fire": Vector2(0.86, 0.66),
	"jump": Vector2(0.63, 0.88),
	"weapon": Vector2(0.44, 0.91),
	"settings": Vector2(0.95, 0.07),
}

var editing: bool = false
var _drag_key: String = ""

var _stick_finger: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_vec: Vector2 = Vector2.ZERO
var _look_finger: int = -1
var _look_prev: Vector2 = Vector2.ZERO
var _action_fingers: Dictionary = {}

var _btn: Dictionary = {}
var _stick_base: Panel
var _stick_knob: Panel
var _settings_panel: Control = null
var _hint: Label


func _ready() -> void:
	layer = 20
	load_cfg()
	var parent := get_parent()
	if parent != null:
		player = parent.get_node_or_null("Player")
	if player != null and player.has_method("set_mobile"):
		player.set_mobile(true, self)
	_build()


func _build() -> void:
	_stick_base = _round(Vector2(stick_radius * 2, stick_radius * 2), Color(1, 1, 1, 0.16))
	add_child(_stick_base)
	_stick_knob = _round(Vector2(stick_radius * 0.85, stick_radius * 0.85), Color(1, 1, 1, 0.45))
	_stick_base.add_child(_stick_knob)
	_stick_knob.position = Vector2(stick_radius * 0.575, stick_radius * 0.575)

	_btn["fire"] = _action_btn("开火", Color(0.86, 0.22, 0.22, 0.62), Vector2(150, 150))
	_btn["jump"] = _action_btn("跳", Color(0.20, 0.55, 0.92, 0.58), Vector2(96, 96))
	_btn["weapon"] = _action_btn("换枪", Color(0.92, 0.72, 0.14, 0.58), Vector2(100, 100))
	_btn["settings"] = _action_btn("≡", Color(0.10, 0.10, 0.10, 0.7), Vector2(72, 72))
	for k in _btn.keys():
		add_child(_btn[k])

	_hint = Label.new()
	_hint.position = Vector2(24, 18)
	_hint.add_theme_font_size_override("font_size", 22)
	add_child(_hint)
	_update_hint()


func _round(size: Vector2, color: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = size
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(min(size.x, size.y) / 2.0))
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _action_btn(text: String, color: Color, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(min(size.x, size.y) / 2.0))
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_font_size_override("font_size", 22)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _place() -> void:
	var vp := get_viewport().get_visible_rect().size
	_stick_base.position = layout["stick"] * vp - _stick_base.size * 0.5
	for k in _btn.keys():
		_btn[k].position = layout[k] * vp - _btn[k].size * 0.5


func get_move_vector() -> Vector2:
	return _stick_vec


func _hit(node: Control, pos: Vector2) -> bool:
	var r := Rect2(node.position, node.size)
	return r.has_point(pos)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_on_down(e.index, e.position)
		else:
			_on_up(e.index, e.position)
	elif e is InputEventScreenDrag:
		_on_drag(e.index, e.position, e.relative)


func _on_down(idx: int, pos: Vector2) -> void:
	if _settings_panel != null and _settings_panel.visible:
		return

	if editing:
		for k in _btn.keys():
			if _hit(_btn[k], pos):
				_drag_key = k
				return
		if _hit(_stick_base, pos):
			_drag_key = "stick"
			return
		return

	var vp := get_viewport().get_visible_rect().size
	if _hit(_btn["fire"], pos):
		Input.action_press("shoot")
		_action_fingers[idx] = "shoot"
		return
	if _hit(_btn["jump"], pos):
		Input.action_press("jump")
		_action_fingers[idx] = "jump"
		return
	if _hit(_btn["weapon"], pos):
		Input.action_press("weapon_toggle")
		_action_fingers[idx] = "weapon_toggle"
		return
	if _hit(_btn["settings"], pos):
		open_settings()
		return

	if pos.x < vp.x * 0.45 and _stick_finger == -1:
		_stick_finger = idx
		_stick_center = pos
		_stick_vec = Vector2.ZERO
		return

	if _look_finger == -1:
		_look_finger = idx
		_look_prev = pos


func _on_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	if editing:
		if _drag_key != "":
			var vp := get_viewport().get_visible_rect().size
			layout[_drag_key] = (pos / vp).clamp(Vector2.ZERO, Vector2.ONE)
			_place()
		return

	if idx == _stick_finger:
		var d := pos - _stick_center
		if d.length() > stick_radius:
			d = d.normalized() * stick_radius
		_stick_vec = d / stick_radius
		if _stick_vec.length() < joystick_deadzone:
			_stick_vec = Vector2.ZERO
		_stick_knob.position = d + Vector2(stick_radius * 0.575, stick_radius * 0.575)
		return

	if idx == _look_finger:
		if player != null and player.has_method("mobile_look"):
			player.mobile_look(rel.x, rel.y, look_sens)
		_look_prev = pos


func _on_up(idx: int, pos: Vector2) -> void:
	if editing:
		if _drag_key != "":
			_drag_key = ""
			save_cfg()
		return

	if _action_fingers.has(idx):
		Input.action_release(_action_fingers[idx])
		_action_fingers.erase(idx)

	if idx == _stick_finger:
		_stick_finger = -1
		_stick_vec = Vector2.ZERO
		_stick_knob.position = Vector2(stick_radius * 0.575, stick_radius * 0.575)
	if idx == _look_finger:
		_look_finger = -1


func _update_hint() -> void:
	if editing:
		_hint.text = "键位编辑：拖动按钮调整位置，点“保存布局”完成"
	else:
		_hint.text = ""


# ---------- 设置面板 ----------

func open_settings() -> void:
	if _settings_panel != null:
		_settings_panel.show()
		return
	_settings_panel = Control.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_panel.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(560, 480)
	box.position = (get_viewport().get_visible_rect().size - box.custom_minimum_size) * 0.5
	_settings_panel.add_child(box)

	var title := Label.new()
	title.text = "设置"
	title.add_theme_font_size_override("font_size", 36)
	box.add_child(title)

	box.add_child(_slider("视角灵敏度", 0.001, 0.012, look_sens, func(v): look_sens = v; save_cfg()))
	box.add_child(_slider("摇杆半径", 70.0, 170.0, stick_radius, func(v): stick_radius = v; _rebuild_stick(); save_cfg()))

	var edit_btn := Button.new()
	edit_btn.text = "自定义键位（拖动按钮）"
	edit_btn.pressed.connect(_toggle_edit)
	box.add_child(edit_btn)

	var reset_btn := Button.new()
	reset_btn.text = "恢复默认键位"
	reset_btn.pressed.connect(_reset_layout)
	box.add_child(reset_btn)

	var save_btn := Button.new()
	save_btn.text = "保存并返回游戏"
	save_btn.pressed.connect(close_settings)
	box.add_child(save_btn)


func _slider(label_text: String, mn: float, mx: float, val: float, cb: Callable) -> Control:
	var wrap := VBoxContainer.new()
	var lab := Label.new()
	lab.text = label_text
	wrap.add_child(lab)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = (mx - mn) / 100.0
	s.value = val
	s.custom_minimum_size = Vector2(500, 40)
	s.value_changed.connect(cb)
	wrap.add_child(s)
	return wrap


func _toggle_edit() -> void:
	editing = not editing
	_update_hint()
	if not editing:
		save_cfg()
	close_settings()


func _reset_layout() -> void:
	layout = {
		"stick": Vector2(0.16, 0.70),
		"fire": Vector2(0.86, 0.66),
		"jump": Vector2(0.63, 0.88),
		"weapon": Vector2(0.44, 0.91),
		"settings": Vector2(0.95, 0.07),
	}
	look_sens = 0.0042
	stick_radius = 110.0
	_rebuild_stick()
	save_cfg()


func _rebuild_stick() -> void:
	if _stick_base == null:
		return
	_stick_base.queue_free()
	_stick_base = _round(Vector2(stick_radius * 2, stick_radius * 2), Color(1, 1, 1, 0.16))
	add_child(_stick_base)
	_stick_knob = _round(Vector2(stick_radius * 0.85, stick_radius * 0.85), Color(1, 1, 1, 0.45))
	_stick_base.add_child(_stick_knob)
	_stick_knob.position = Vector2(stick_radius * 0.575, stick_radius * 0.575)
	_place()


func close_settings() -> void:
	if _settings_panel != null:
		_settings_panel.hide()
	save_cfg()


func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("layout", "positions", layout)
	c.set_value("params", "look_sens", look_sens)
	c.set_value("params", "stick_radius", stick_radius)
	c.save(CFG)


func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		layout = c.get_value("layout", "positions", layout)
		look_sens = c.get_value("params", "look_sens", look_sens)
		stick_radius = c.get_value("params", "stick_radius", stick_radius)
