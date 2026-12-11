extends CanvasLayer
## 触屏控制层：左摇杆移动、右半屏拖拽转视角、动作按钮、陀螺仪、键位可拖动自定义。
## 通过 Input.action_press/release 驱动原有玩家逻辑，不改键鼠玩法。

const CFG := "user://touch_layout.cfg"

var player: Node = null

# 可调参数（设置面板修改并持久化）
var stick_radius: float = 110.0
var joystick_deadzone: float = 0.12

# 归一化布局（相对视口 0..1）
const DEFAULT_LAYOUT := {
	"stick": Vector2(0.16, 0.72),
	"fire": Vector2(0.86, 0.62),
	"jump": Vector2(0.68, 0.88),
	"weapon": Vector2(0.47, 0.90),
	"inspect": Vector2(0.86, 0.89),
	"plant": Vector2(0.60, 0.72),
	"settings": Vector2(0.95, 0.07),
}

var layout: Dictionary = DEFAULT_LAYOUT.duplicate()
var editing: bool = false
var _drag_key: String = ""

var _stick_finger: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_vec: Vector2 = Vector2.ZERO
var _look_finger: int = -1

var _action_fingers: Dictionary = {}

var _btn: Dictionary = {}
var _stick_base: Panel
var _stick_knob: Panel
var _hint: Label
var _gyro_smooth := Vector2.ZERO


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

	_stick_base = _circle(Vector2(stick_radius * 2, stick_radius * 2), Color(0.05, 0.06, 0.09, 0.22))
	add_child(_stick_base)
	_stick_knob = _circle(Vector2(stick_radius * 0.82, stick_radius * 0.82), Color(1, 1, 1, 0.50))
	_stick_base.add_child(_stick_knob)

	_btn["fire"] = _action_btn("开火", Color(0.06, 0.07, 0.10, 0.34), Vector2(158, 158), 24)
	_btn["jump"] = _action_btn("跳", Color(0.06, 0.07, 0.10, 0.30), Vector2(100, 100), 22)
	_btn["weapon"] = _action_btn("换枪", Color(0.06, 0.07, 0.10, 0.30), Vector2(104, 104), 20)
	_btn["inspect"] = _action_btn("检视", Color(0.06, 0.07, 0.10, 0.30), Vector2(96, 96), 20)
	_btn["plant"] = _action_btn("下包", Color(0.45, 0.10, 0.14, 0.55), Vector2(100, 100), 20)
	_btn["settings"] = _action_btn("⚙", Color(0.06, 0.07, 0.1, 0.55), Vector2(74, 74), 26)
	for k in _btn.keys():
		add_child(_btn[k])

	_hint = UIKit.label("", 20, Color(1, 1, 1, 0.9))
	_hint.theme = UIKit.theme()
	_hint.position = Vector2(26, 22)
	add_child(_hint)
	_update_hint()
	_place()


func _circle(size: Vector2, color: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = size
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(min(size.x, size.y) / 2.0))
	sb.border_color = Color(1, 1, 1, 0.34)
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _action_btn(text: String, color: Color, size: Vector2, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.size = size
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(min(size.x, size.y) / 2.0))
	sb.border_color = Color(1, 1, 1, 0.46)
	sb.set_border_width_all(2)
	sb.anti_aliasing = true
	b.add_theme_stylebox_override("normal", sb)
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(color.r, color.g, color.b, min(1.0, color.a + 0.18))
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover", sb)
	b.theme = UIKit.theme()
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_font_override("font", UIKit.bold())
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _place() -> void:
	var vp := get_viewport().get_visible_rect().size
	_stick_base.position = layout["stick"] * vp - _stick_base.size * 0.5
	_stick_knob.position = Vector2(stick_radius * 0.59, stick_radius * 0.59)
	for k in _btn.keys():
		_btn[k].position = layout[k] * vp - _btn[k].size * 0.5


func get_move_vector() -> Vector2:
	return _stick_vec


func _hit(node: Control, pos: Vector2) -> bool:
	return Rect2(node.position, node.size).has_point(pos)


func _process(delta: float) -> void:
	# 陀螺仪：只有开启时生效，低通滤波 + 死区，避免手抖漂移
	if player == null or not GameSettings.gyro_enabled:
		return
	if not player.has_method("mobile_gyro"):
		return
	var g: Vector3 = Input.get_gyroscope()
	_gyro_smooth = _gyro_smooth.lerp(Vector2(g.y, g.x), min(1.0, delta * 14.0))
	if abs(_gyro_smooth.x) < 0.035:
		_gyro_smooth.x = 0.0
	if abs(_gyro_smooth.y) < 0.035:
		_gyro_smooth.y = 0.0
	if _gyro_smooth == Vector2.ZERO:
		return
	var k: float = GameSettings.gyro_scale() * delta
	player.mobile_gyro(_gyro_smooth.x * k, _gyro_smooth.y * k)


func _input(e: InputEvent) -> void:
	if SettingsPanel.any_open():
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_on_down(e.index, e.position)
		else:
			_on_up(e.index, e.position)
	elif e is InputEventScreenDrag:
		_on_drag(e.index, e.position, e.relative)


func _on_down(idx: int, pos: Vector2) -> void:
	if editing:
		for k in _btn.keys():
			if _hit(_btn[k], pos):
				_drag_key = k
				return
		if _hit(_stick_base, pos):
			_drag_key = "stick"
			return
		return

	if _hit(_btn["fire"], pos):
		Input.action_press("shoot")
		_action_fingers[idx] = "shoot"
		return
	if _hit(_btn["jump"], pos):
		Input.action_press("jump")
		_action_fingers[idx] = "jump"
		return
	if _hit(_btn["weapon"], pos):
		if player != null and player.has_method("action_weapon_toggle"):
			player.next_weapon()
		return
	if _hit(_btn["inspect"], pos):
		if player != null and player.has_method("inspect_weapon"):
			player.inspect_weapon()
		return
	if _hit(_btn["plant"], pos):
		Input.action_press("plant")
		_action_fingers[idx] = "plant"
		return
	if _hit(_btn["settings"], pos):
		_open_settings()
		return

	if pos.x < get_viewport().get_visible_rect().size.x * 0.45 and _stick_finger == -1:
		_stick_finger = idx
		_stick_center = pos
		_stick_vec = Vector2.ZERO
		return

	if _look_finger == -1:
		_look_finger = idx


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
		_stick_knob.position = d + Vector2(stick_radius * 0.59, stick_radius * 0.59)
		return

	if idx == _look_finger:
		if player != null and player.has_method("mobile_look"):
			player.mobile_look(rel.x, rel.y, GameSettings.look_sens())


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
		_stick_knob.position = Vector2(stick_radius * 0.59, stick_radius * 0.59)
	if idx == _look_finger:
		_look_finger = -1


func _update_hint() -> void:
	_hint.text = "拖动按钮调整位置，完成后点“返回游戏”" if editing else ""


func _open_settings() -> void:
	var p := SettingsPanel.open(get_parent())
	p.request_layout_edit.connect(func():
		editing = true
		_update_hint())


func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("layout", "positions", layout)
	c.set_value("params", "stick_radius", stick_radius)
	c.save(CFG)


func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		var saved: Dictionary = c.get_value("layout", "positions", {})
		for k in DEFAULT_LAYOUT.keys():
			if saved.has(k):
				layout[k] = saved[k]
		stick_radius = c.get_value("params", "stick_radius", stick_radius)
