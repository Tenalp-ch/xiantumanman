extends Node
## 平台适配自检：本地回退适配器的成就解锁 / 持久化、请求信号、云存档上传下载。
## 运行方式：
## godot --headless --path . res://tests/platform_test.tscn

const TEST_STORAGE: String = "user://test_platform"
const TEST_SOURCE: String = "user://test_platform_source.tres"
const TEST_TARGET: String = "user://test_platform_target.tres"

var _failed: bool = false
var _unlocked_events: int = 0
var _last_unlocked_id: StringName = &""

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	_remove_directory(TEST_STORAGE)
	_remove_file(TEST_SOURCE)
	_remove_file(TEST_TARGET)
	SignalBus.achievement_unlocked.connect(_on_achievement_unlocked)
	Platform.use_local_storage(TEST_STORAGE)
	_assert_eq(Platform.get_platform_name(), "local", "平台名称为 local")
	_assert_eq(Platform.get_adapter() is LocalPlatformAdapter, true, "默认使用本地回退适配器")
	_assert_eq(Platform.is_achievement_unlocked(&"first_plant"), false, "初始未解锁成就")

	# 通过请求信号解锁：解锁后广播 achievement_unlocked。
	SignalBus.achievement_unlock_requested.emit(&"first_plant")
	_assert_eq(_unlocked_events, 1, "解锁请求广播 achievement_unlocked")
	_assert_eq(_last_unlocked_id, &"first_plant", "解锁事件带成就 id")
	_assert_eq(Platform.is_achievement_unlocked(&"first_plant"), true, "成就已解锁")

	# 重复解锁不再广播。
	SignalBus.achievement_unlock_requested.emit(&"first_plant")
	_assert_eq(_unlocked_events, 1, "重复解锁不重复广播")
	_assert_eq(Platform.unlock_achievement(&"first_plant"), false, "重复解锁返回 false")
	_assert_eq(Platform.unlock_achievement(&"first_harvest"), true, "直接解锁新成就返回 true")
	_assert_eq(_unlocked_events, 2, "直接解锁只广播一次")
	var ids: PackedStringArray = Platform.get_unlocked_achievements()
	_assert_eq(ids.size(), 2, "已解锁成就数量")
	_assert_eq(ids.has("first_plant"), true, "已解锁列表含 first_plant")
	_assert_eq(ids.has("first_harvest"), true, "已解锁列表含 first_harvest")
	_assert_eq(FileAccess.file_exists(TEST_STORAGE.path_join("achievements.json")), true, "成就文件已写入")

	# 重新创建适配器（模拟重启），成就应从文件恢复。
	Platform.use_local_storage(TEST_STORAGE)
	_assert_eq(Platform.is_achievement_unlocked(&"first_plant"), true, "重新加载后成就仍解锁")
	_assert_eq(Platform.is_achievement_unlocked(&"first_harvest"), true, "重新加载后第二个成就仍解锁")

	# 云存档本地回退：上传 / 下载往返。
	_write_text(TEST_SOURCE, "save-payload-123")
	_assert_eq(Platform.upload_save("slot_0.tres", TEST_SOURCE), true, "上传云存档")
	_assert_eq(
		FileAccess.file_exists(TEST_STORAGE.path_join("cloud_saves").path_join("slot_0.tres")),
		true, "云存档文件已写入本地回退目录"
	)
	_remove_file(TEST_SOURCE)
	_assert_eq(Platform.download_save("slot_0.tres", TEST_TARGET), true, "下载云存档")
	_assert_eq(_read_text(TEST_TARGET), "save-payload-123", "云存档往返内容一致")
	_assert_eq(Platform.download_save("missing_slot.tres", TEST_TARGET), false, "不存在的云存档返回 false")

	# SaveManager 的云存档包装：存档 → 上传 → 删除本地 → 从云下载 → 读回。
	const TEST_SAVE_ROOT: String = "user://test_saves_platform"
	SaveManager.save_root = TEST_SAVE_ROOT
	SaveManager.delete_all_slots()
	var save_data := SaveData.new()
	save_data.room_id = &"courtyard"
	save_data.spawn_id = &"default"
	_assert_eq(SaveManager.save_auto(save_data), true, "测试存档写入本地自动槽")
	_assert_eq(SaveManager.upload_slot_to_cloud(SaveManager.AUTO_SLOT_ID), true, "SaveManager 上传到云存档")
	SaveManager.delete_slot(SaveManager.AUTO_SLOT_ID)
	_assert_eq(SaveManager.has_slot(SaveManager.AUTO_SLOT_ID), false, "上传后本地槽位已删除")
	_assert_eq(
		SaveManager.download_slot_from_cloud(SaveManager.AUTO_SLOT_ID), true,
		"SaveManager 从云存档下载"
	)
	var loaded: SaveData = SaveManager.load_slot(SaveManager.AUTO_SLOT_ID)
	_assert_eq(loaded != null, true, "云下载后可以读取存档")
	if loaded != null:
		_assert_eq(loaded.room_id, &"courtyard", "云下载存档内容")
	SaveManager.delete_all_slots()
	SaveManager.save_root = "user://saves"

	SignalBus.achievement_unlocked.disconnect(_on_achievement_unlocked)
	_remove_file(TEST_SOURCE)
	_remove_file(TEST_TARGET)
	_remove_directory(TEST_SAVE_ROOT)
	_remove_directory(TEST_STORAGE)
	# 恢复默认存储，避免本测试之后（如果有）误用测试目录。
	Platform.use_local_storage("user://platform")
	_finish()

func _on_achievement_unlocked(achievement_id: StringName) -> void:
	_unlocked_events += 1
	_last_unlocked_id = achievement_id

func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)

func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()

func _remove_file(path: String) -> void:
	var absolute_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(absolute_path)

## 递归删除测试目录；只用于测试清理。
func _remove_directory(path: String) -> void:
	var absolute_path: String = ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(absolute_path):
		return
	var directory: DirAccess = DirAccess.open(absolute_path)
	if directory == null:
		return
	directory.include_hidden = true
	for file_name in directory.get_files():
		directory.remove(file_name)
	for child_name in directory.get_directories():
		_remove_directory(path.path_join(child_name))
	DirAccess.remove_absolute(absolute_path)

func _finish() -> void:
	if _failed:
		print("PLATFORM_TEST_FAILED")
		get_tree().quit(1)
		return
	print("PLATFORM_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("PlatformTest：" + message)
