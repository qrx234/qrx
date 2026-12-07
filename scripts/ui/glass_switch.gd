class_name GlassSwitch
extends Control
## iOS 开关：胶囊轨道 + 白色圆点，点一下白点滑到右边。

signal toggled(on: bool)

var on: bool = false
var accent: Color = Color(0.20, 0.80, 0.36)
var switch_size: Vector2 = Vector2(88, 50)

var _track: Panel
var _knob: Panel
var _tween: Tween


func setup(state: bool) -> void:
	on = state
	custom_minimum_size = switch_size


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = switch_size
	custom_minimum_size = switch_size

	_track = Panel.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.set_anchors_preset(Control.PRESET_FULL_RECT)
	_track.add_theme_stylebox_override("panel", _track_sb())
	add_child(_track)

	_knob = Panel.new()
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kd := switch_size.y - 8.0
	_knob.size = Vector2(kd, kd)
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(1, 1, 1, 1)
	ksb.set_corner_radius_all(int(kd / 2.0))
	ksb.shadow_color = Color(0, 0, 0, 0.26)
	ksb.shadow_size = 6
	ksb.shadow_offset = Vector2(0, 2)
	ksb.anti_aliasing = true
	_knob.add_theme_stylebox_override("panel", ksb)
	add_child(_knob)

	_knob.position = Vector2(_knob_x(), 4)
	resized.connect(func(): _knob.position = Vector2(_knob_x(), 4))


func _track_sb() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent if on else Color(0.42, 0.42, 0.48, 0.55)
	sb.set_corner_radius_all(int(switch_size.y / 2.0))
	sb.anti_aliasing = true
	return sb


func _knob_x() -> float:
	var kd := switch_size.y - 8.0
	return (switch_size.x - kd - 4.0) if on else 4.0


func set_on(value: bool, notify: bool = true) -> void:
	if value == on:
		return
	on = value
	_track.add_theme_stylebox_override("panel", _track_sb())
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_knob, "position", Vector2(_knob_x(), 4), 0.30) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if notify:
		toggled.emit(on)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		set_on(not on)
		accept_event()
