class_name SteamPlatformAdapter
extends PlatformAdapter
## Steam 平台适配器（GodotSteam）。
##
## 仅在检测到 GodotSteam 单例并初始化成功时启用；否则由 Platform 服务回退到 LocalPlatformAdapter。
## 所有对 Steam 的调用都通过 `Object.call()` 动态完成：没有安装 GodotSteam 时本项目仍能正常解析与运行。
##
## 使用的 GodotSteam API（4.x）：
## - `steamInitEx()`：返回 {status, verbal}，status == 0 表示成功；
## - `setAchievement(id)` / `storeStats()` / `getAchievement(id)`；
## - `fileWrite(file, data, size)` / `getFileSize(file)` / `fileRead(file, size)`。
##
## 当前 Steam 适配器只覆盖首版需求中的成就与 Steam Cloud 文件读写；
## Steam Overlay、云冲突策略、成就 UI 的 Steam 元数据等仍由后续 P4 工作补齐。

## 已知成就 id，用于把 Steam 的“单个查询”汇总成已解锁列表。
var _known_achievement_ids: Array[StringName] = []
var _steam: Object = null
var _initialized: bool = false
var _init_result: Dictionary = {}

## 构造函数：可以注入 Steam 单例或测试用假后端；known_achievement_ids 会被 get_unlocked_achievements 遍历。
func _init(
	steam_backend: Object = null,
	known_achievement_ids: Array = [],
	initialize: bool = true
) -> void:
	_steam = steam_backend
	for id in known_achievement_ids:
		_known_achievement_ids.append(StringName(id))
	if initialize and _steam != null:
		_initialized = _initialize_steam()

## 尝试创建并初始化 Steam 适配器；没有 GodotSteam 或初始化失败时返回 null，调用方应回退本地。
static func create_if_available(known_achievement_ids: Array = []) -> SteamPlatformAdapter:
	if not Engine.has_singleton("Steam"):
		return null
	var steam_singleton: Object = Engine.get_singleton("Steam")
	if steam_singleton == null:
		return null
	var adapter := SteamPlatformAdapter.new(steam_singleton, known_achievement_ids)
	if not adapter.is_available():
		push_warning("SteamPlatformAdapter：检测到 Steam 插件但初始化失败，将回退到本地平台。")
		return null
	return adapter

## 是否已经成功初始化 Steam。
func is_available() -> bool:
	return _initialized

func get_platform_name() -> String:
	return "steam"

func _initialize_steam() -> bool:
	if _steam == null or not _steam.has_method("steamInitEx"):
		return false
	var response: Variant = _steam.call("steamInitEx")
	if typeof(response) != TYPE_DICTIONARY:
		push_warning("SteamPlatformAdapter：steamInitEx 返回值不是字典。")
		return false
	_init_result = response
	# 0 = STEAM_API_INIT_RESULT_OK；其他值（未能连接 Steam / 其他失败）都走本地回退。
	return int(_init_result.get("status", 1)) == 0

func unlock_achievement(achievement_id: StringName) -> bool:
	if not _initialized or achievement_id == &"" or _steam == null:
		return false
	if not _steam.has_method("setAchievement"):
		return false
	# Steam 的 setAchievement 即使成就已经解锁也会返回 true，因此先查询当前状态。
	if is_achievement_unlocked(achievement_id):
		return false
	var set_ok: bool = bool(_steam.call("setAchievement", String(achievement_id)))
	if not set_ok:
		return false
	if _steam.has_method("storeStats"):
		var stored: bool = bool(_steam.call("storeStats"))
		if not stored:
			push_warning("SteamPlatformAdapter：成就 %s 已设置，但 storeStats 失败。" % achievement_id)
	return true

func is_achievement_unlocked(achievement_id: StringName) -> bool:
	if not _initialized or achievement_id == &"" or _steam == null:
		return false
	if not _steam.has_method("getAchievement"):
		return false
	var response: Variant = _steam.call("getAchievement", String(achievement_id))
	if typeof(response) != TYPE_DICTIONARY:
		return false
	var achievement: Dictionary = response
	if not bool(achievement.get("ret", false)):
		return false
	return bool(achievement.get("achieved", false))

func get_unlocked_achievements() -> PackedStringArray:
	var result: Array[String] = []
	for achievement_id in _known_achievement_ids:
		if is_achievement_unlocked(achievement_id):
			result.append(String(achievement_id))
	return PackedStringArray(result)

func upload_save(cloud_key: String, local_path: String) -> bool:
	if not _initialized or _steam == null or not _is_valid_cloud_key(cloud_key):
		return false
	if not _steam.has_method("fileWrite"):
		return false
	if not FileAccess.file_exists(local_path):
		push_warning("SteamPlatformAdapter：要上传的本地存档不存在：%s" % local_path)
		return false
	var file: FileAccess = FileAccess.open(local_path, FileAccess.READ)
	if file == null:
		return false
	var data: PackedByteArray = file.get_buffer(file.get_length())
	if data.is_empty():
		return false
	return bool(_steam.call("fileWrite", cloud_key, data, data.size()))

func download_save(cloud_key: String, local_path: String) -> bool:
	if not _initialized or _steam == null or not _is_valid_cloud_key(cloud_key):
		return false
	if not _steam.has_method("getFileSize") or not _steam.has_method("fileRead"):
		return false
	var size: int = int(_steam.call("getFileSize", cloud_key))
	if size <= 0:
		return false
	var response: Variant = _steam.call("fileRead", cloud_key, size)
	if typeof(response) != TYPE_DICTIONARY:
		return false
	var read_result: Dictionary = response
	var bytes_read: int = int(read_result.get("ret", 0))
	var buffer: Variant = read_result.get("buf", PackedByteArray())
	if bytes_read <= 0 or typeof(buffer) != TYPE_PACKED_BYTE_ARRAY:
		return false
	var data: PackedByteArray = buffer
	if data.is_empty():
		return false
	var base_dir: String = local_path.get_base_dir()
	if base_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))
	var target: FileAccess = FileAccess.open(local_path, FileAccess.WRITE)
	if target == null:
		return false
	target.store_buffer(data)
	return true

## 与本地回退适配器保持相同的云存档文件名约束（不接受空名或带目录的 key）。
func _is_valid_cloud_key(cloud_key: String) -> bool:
	if cloud_key == "" or cloud_key.contains("/") or cloud_key.contains("\\") \
			or cloud_key == "." or cloud_key == "..":
		push_warning("SteamPlatformAdapter：无效的云存档文件名：%s" % cloud_key)
		return false
	return true
