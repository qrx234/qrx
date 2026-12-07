class_name GlassPanel
extends Control
## 液态玻璃面板：真实读取背后画面，做模糊 + 边缘折射 + 高光。
## 用 BackBufferCopy 先抓一帧背景，尺寸变化时更新 shader 的 panel_size。

@export var corner_radius: float = 34.0
@export var blur_lod: float = 3.0
@export var tint_strength: float = 0.10
@export var rim_strength: float = 0.62
@export var opacity: float = 1.0
@export var bezel: float = 26.0

const GLASS_SHADER := preload("res://shaders/liquid_glass.gdshader")

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if get_child_count() > 0 and get_child(0) is ColorRect and get_child(0).name == "__glass":
		return
	_rect = ColorRect.new()
	_rect.name = "__glass"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = GLASS_SHADER
	_rect.material = _mat
	add_child(_rect)
	move_child(_rect, 0)
	resized.connect(_sync)
	_sync()


func _sync() -> void:
	if _mat == null:
		return
	var s := size
	if s.x < 1.0 or s.y < 1.0:
		s = custom_minimum_size
	_mat.set_shader_parameter("panel_size", s)
	_mat.set_shader_parameter("corner_radius", corner_radius)
	_mat.set_shader_parameter("blur_lod", blur_lod)
	_mat.set_shader_parameter("tint_strength", tint_strength)
	_mat.set_shader_parameter("rim_strength", rim_strength)
	_mat.set_shader_parameter("opacity", opacity)
	_mat.set_shader_parameter("bezel", bezel)
