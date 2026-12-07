extends Node
## 全局设置：帧率、视角灵敏度、陀螺仪、阵营、游客名。
## 单例名 GameSettings，所有界面共用一份并持久化到 user://settings.cfg

const PATH := "user://settings.cfg"

const FPS_OPTS := [30, 60, 90, 120]
const LEVELS := ["低", "中", "高"]
const SENS_VALUES := [0.0024, 0.0042, 0.0070]   # 触屏视角灵敏度
const GYRO_VALUES := [0.55, 1.0, 1.7]            # 陀螺仪倍率

signal changed

var fps_index: int = 3
var sens_level: int = 1
var gyro_enabled: bool = false
var gyro_level: int = 1
var side: String = "CT"
var player_name: String = ""


func _ready() -> void:
	if player_name.is_empty():
		player_name = "游客 %04d" % (randi() % 10000)
	load_cfg()
	apply()


func apply() -> void:
	Engine.max_fps = FPS_OPTS[clamp(fps_index, 0, FPS_OPTS.size() - 1)]
	changed.emit()


func fps() -> int:
	return FPS_OPTS[clamp(fps_index, 0, FPS_OPTS.size() - 1)]


func look_sens() -> float:
	return SENS_VALUES[clamp(sens_level, 0, 2)]


func gyro_scale() -> float:
	return GYRO_VALUES[clamp(gyro_level, 0, 2)] if gyro_enabled else 0.0


func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("game", "fps_index", fps_index)
	c.set_value("game", "sens_level", sens_level)
	c.set_value("game", "gyro_enabled", gyro_enabled)
	c.set_value("game", "gyro_level", gyro_level)
	c.set_value("game", "side", side)
	c.set_value("game", "player_name", player_name)
	c.save(PATH)


func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		fps_index = c.get_value("game", "fps_index", fps_index)
		sens_level = c.get_value("game", "sens_level", sens_level)
		gyro_enabled = c.get_value("game", "gyro_enabled", gyro_enabled)
		gyro_level = c.get_value("game", "gyro_level", gyro_level)
		side = c.get_value("game", "side", side)
		player_name = c.get_value("game", "player_name", player_name)
