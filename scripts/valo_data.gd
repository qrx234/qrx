extends Node
## 瓦洛兰特重制版 · 全局数据（地图 / 皮肤 / 装备状态持久化）
## 单例名 ValoData。所有资源从 res://valo_assets 动态扫描，避免硬编码。

const MAP_DIR := "res://valo_assets/maps"
const SKIN_DIR := "res://valo_assets/skins"
const AGENT_DIR := "res://valo_assets/agents"
const CFG_PATH := "user://valo_save.cfg"

var maps: Array[Dictionary] = []          # [{name, icon, splash}]
var skins: Dictionary = {}                # {武器名: [皮肤名, ...]}（值为文件名，含 .png）
var equipped: Dictionary = {}             # {武器名: 皮肤文件名 或 ""(原皮)}
var selected_map: int = 0

signal data_ready


func _ready() -> void:
	_scan_maps()
	_scan_skins()
	_load_save()


func _scan_maps() -> void:
	maps.clear()
	# 用编译进来的清单（导出后 DirAccess 无法枚举打包目录）
	for n in ValoManifest.MAP_NAMES:
		var splash := "%s/%s_splash.png" % [MAP_DIR, n]
		if not ResourceLoader.exists(splash):
			continue
		var icon := "%s/%s_icon.png" % [MAP_DIR, n]
		if not ResourceLoader.exists(icon):
			icon = splash
		maps.append({"name": n, "splash": splash, "icon": icon})


func _scan_skins() -> void:
	skins.clear()
	# 用编译进来的清单（导出后 DirAccess 无法枚举打包目录）
	for fname in ValoManifest.SKIN_FILES:
		var f: String = String(fname)
		if not f.ends_with(".png"):
			continue
		if not ResourceLoader.exists("%s/%s" % [SKIN_DIR, f]):
			continue
		# 文件名格式： 武器名__皮肤名.png
		var parts: PackedStringArray = f.split("__", true, 1)
		if parts.size() < 2:
			continue
		var weapon: String = parts[0]
		if not skins.has(weapon):
			skins[weapon] = []
		(skins[weapon] as Array).append(f)
	for k in skins.keys():
		(skins[k] as Array).sort()


func map_count() -> int:
	return maps.size()


func map_at(i: int) -> Dictionary:
	if maps.is_empty():
		return {"name": "亚海悬城", "splash": "", "icon": ""}
	return maps[clampi(i, 0, maps.size() - 1)]


func current_map() -> Dictionary:
	return map_at(selected_map)


func weapons() -> Array:
	var keys := skins.keys()
	keys.sort()
	return keys


func skins_for(weapon: String) -> Array:
	return skins.get(weapon, [])


func skin_path(weapon: String, skin_file: String) -> String:
	if skin_file.is_empty():
		return ""
	return "%s/%s" % [SKIN_DIR, skin_file]


func equipped_skin(weapon: String) -> String:
	return equipped.get(weapon, "")


func equip(weapon: String, skin_file: String) -> void:
	equipped[weapon] = skin_file
	_save()


func select_map(i: int) -> void:
	selected_map = clampi(i, 0, maxi(0, maps.size() - 1))
	_save()


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("valo", "selected_map", selected_map)
	c.set_value("valo", "equipped", equipped)
	c.save(CFG_PATH)


func _load_save() -> void:
	var c := ConfigFile.new()
	if c.load(CFG_PATH) == OK:
		selected_map = c.get_value("valo", "selected_map", 0)
		var e = c.get_value("valo", "equipped", {})
		if e is Dictionary:
			equipped = e
	data_ready.emit()
