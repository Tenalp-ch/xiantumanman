class_name LocalPlatformAdapter
extends PlatformAdapter
## 本地回退平台适配器：不依赖 Steam 或任何第三方插件。
##
## 用途：
## - 开发期 / 未接入平台 SDK 时提供真实可用的成就与云存档接口；
## - 成就保存在 <storage_root>/achievements.json；
## - 云存档保存在 <storage_root>/cloud_saves/，上传下载就是文件复制。
##
## 接入 Steam 后可以新增 SteamPlatformAdapter 并替换 Platform 的适配器，
## 业务代码仍然只发送 SignalBus 请求，不需要修改。

## 本地平台数据根目录；自动化测试可以传入独立目录，避免污染真实数据。
var storage_root: String = "user://platform"

var _unlocked: Dictionary = {}
var _loaded: bool = false

func _init(new_storage_root: String = "user://platform") -> void:
	storage_root = new_storage_root

func get_platform_name() -> String:
	return "local"

func unlock_achievement(achievement_id: StringName) -> bool:
	if achievement_id == &"":
		push_warning("LocalPlatformAdapter：成就 id 为空。")
		return false
	_ensure_loaded()
	if _unlocked.has(achievement_id):
		return false
	_unlocked[achievement_id] = true
	_save_achievements()
	return true

func is_achievement_unlocked(achievement_id: StringName) -> bool:
	_ensure_loaded()
	return _unlocked.has(achievement_id)

func get_unlocked_achievements() -> PackedStringArray:
	_ensure_loaded()
	var result: Array[String] = []
	for achievement_id in _unlocked.keys():
		result.append(String(achievement_id))
	result.sort()
	return PackedStringArray(result)

func upload_save(cloud_key: String, local_path: String) -> bool:
	var cloud_path: String = _cloud_path(cloud_key)
	if cloud_path == "":
		return false
	if not FileAccess.file_exists(local_path):
		push_warning("LocalPlatformAdapter：要上传的本地存档不存在：%s" % local_path)
		return false
	_ensure_directory(_cloud_dir())
	return _copy_file(local_path, cloud_path)

func download_save(cloud_key: String, local_path: String) -> bool:
	var cloud_path: String = _cloud_path(cloud_key)
	if cloud_path == "":
		return false
	if not FileAccess.file_exists(cloud_path):
		return false
	var base_dir: String = local_path.get_base_dir()
	if base_dir != "":
		_ensure_directory(base_dir)
	return _copy_file(cloud_path, local_path)

## 首次访问时加载成就；文件不存在就视为尚未解锁任何成就。
func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_unlocked.clear()
	var path: String = _achievements_path()
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("LocalPlatformAdapter：无法读取成就文件：%s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		push_warning("LocalPlatformAdapter：成就文件格式不正确：%s" % path)
		return
	for value in parsed:
		if typeof(value) == TYPE_STRING and value != "":
			_unlocked[StringName(value)] = true

func _save_achievements() -> bool:
	_ensure_directory(storage_root)
	var ids: Array[String] = []
	for achievement_id in _unlocked.keys():
		ids.append(String(achievement_id))
	ids.sort()
	var file: FileAccess = FileAccess.open(_achievements_path(), FileAccess.WRITE)
	if file == null:
		push_error("LocalPlatformAdapter：无法写入成就文件：%s" % _achievements_path())
		return false
	file.store_string(JSON.stringify(ids, "\t"))
	return true

func _achievements_path() -> String:
	return storage_root.path_join("achievements.json")

func _cloud_dir() -> String:
	return storage_root.path_join("cloud_saves")

## 把云端 key 映射为本地回退目录下的文件路径；拒绝带目录的 key，避免路径穿越。
func _cloud_path(cloud_key: String) -> String:
	if cloud_key == "" or cloud_key.contains("/") or cloud_key.contains("\\") \
			or cloud_key == "." or cloud_key == "..":
		push_warning("LocalPlatformAdapter：无效的云存档文件名：%s" % cloud_key)
		return ""
	return _cloud_dir().path_join(cloud_key)

func _ensure_directory(path: String) -> void:
	if path == "":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))

## 用字节复制文件；不依赖 DirAccess.copy_absolute，避免版本差异。
func _copy_file(source_path: String, target_path: String) -> bool:
	var source: FileAccess = FileAccess.open(source_path, FileAccess.READ)
	if source == null:
		push_warning("LocalPlatformAdapter：无法读取源文件：%s" % source_path)
		return false
	var data: PackedByteArray = source.get_buffer(source.get_length())
	var target: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if target == null:
		push_error("LocalPlatformAdapter：无法写入目标文件：%s" % target_path)
		return false
	target.store_buffer(data)
	return true
