class_name GlassSegmented
extends Control
## iOS 分段控件：胶囊轨道 + 白色滑块，点哪一段滑到哪一段。

signal changed(index: int)

var options: Array = []
var index: int = 0
var height: int = 52

var _track: Panel
var _pill: Panel
var _labels: Array[Label] = []
var _tween: Tween


func setup(items: Array, default_index: int = 0) -> void:
	options = items
	index = clamp(default_index, 0, max(0, items.size() - 1))
	custom_minimum_size = Vector2(0, height)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_track = Panel.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.02, 0.03, 0.05, 0.22)
	tsb.set_corner_radius_all(int(height / 2.0))
	tsb.border_color = Color(1, 1, 1, 0.10)
	tsb.set_border_width_all(1)
	_track.add_theme_stylebox_override("panel", tsb)
	add_child(_track)

	_pill = Panel.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(1, 1, 1, 0.92)
	psb.set_corner_radius_all(int((height - 8) / 2.0))
	psb.shadow_color = Color(0, 0, 0, 0.22)
	psb.shadow_size = 6
	psb.shadow_offset = Vector2(0, 2)
	psb.anti_aliasing = true
	_pill.add_theme_stylebox_override("panel", psb)
	_pill.position = Vector2(4, 4)
	_pill.size = Vector2(10, height - 8)
	add_child(_pill)

	for i in options.size():
		var l := UIKit.label(str(options[i]), 20, UIKit.TEXT)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
		l.add_theme_constant_override("outline_size", 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_labels.append(l)

	resized.connect(_layout)
	_layout()
	await get_tree().process_frame
	_layout()


func _layout() -> void:
	if _track == null or options.is_empty():
		return
	var n := options.size()
	var w := size.x / float(n)
	var h := size.y
	if h < 1.0:
		h = height
	for i in _labels.size():
		_labels[i].position = Vector2(w * i, 0)
		_labels[i].size = Vector2(w, h)
	_pill.size = Vector2(w - 8, h - 8)
	var target := Vector2(w * index + 4, 4)
	if not is_inside_tree():
		_pill.position = target
	else:
		_tween_pill(target)
	_refresh_colors()


func _tween_pill(target: Vector2) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_pill, "position", target, 0.26)


func _refresh_colors() -> void:
	for i in _labels.size():
		_labels[i].add_theme_color_override("font_color",
			Color(0.06, 0.06, 0.08) if i == index else Color(0.78, 0.79, 0.84))


func select(i: int, notify: bool = true) -> void:
	if options.is_empty():
		return
	i = clamp(i, 0, options.size() - 1)
	if i == index and notify == false:
		_layout()
		return
	index = i
	_layout()
	if notify:
		changed.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if options.is_empty():
			return
		var w := size.x / float(options.size())
		var i := int(clamp(event.position.x / max(w, 1.0), 0, options.size() - 1))
		select(i)
		accept_event()
