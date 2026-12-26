extends Node
## Steam 适配器自检：GodotSteam 检测 / 本地回退，以及用假 Steam 后端验证适配器逻辑。
## 说明：本机未安装 GodotSteam 时不会真正初始化 Steam；真实 Steam 联调需要插件、Steam 客户端与 App ID。
## 运行方式：
## godot --headless --path . res://tests/steam_adapter_test.tscn

const TEST_SOURCE: String = "user://test_steam_source.tres"
const TEST_TARGET: String = "user://test_steam_target.tres"

var _failed: bool = false

## 测试用假 Steam 后端：模拟 GodotSteam 的最小接口。
class FakeSteamBackend:
	extends RefCounted

	var init_response: Dictionary = {"status": 0, "verbal": "OK"}
	var achievements: Dictionary = {
		"first_plant": false,
		"first_harvest": false,
		"first_dialogue": false,
	}
	var store_calls: int = 0
	var files: Dictionary = {}

	func steamInitEx() -> Dictionary:
		return init_response

	func setAchievement(achievement_id: String) -> bool:
		if not achievements.has(achievement_id):
			return false
		achievements[achievement_id] = true
		return true

	func getAchievement(achievement_id: String) -> Dictionary:
		if not achievements.has(achievement_id):
			return {"ret": false, "achieved": false}
		return {"ret": true, "achieved": bool(achievements[achievement_id])}

	func storeStats() -> bool:
		store_calls += 1
		return true

	func fileWrite(file: String, data: PackedByteArray, size: int = 0) -> bool:
		var length: int = size if size > 0 else data.size()
		if length <= 0 or length > data.size():
			return false
		files[file] = data.slice(0, length)
		return true

	func getFileSize(file: String) -> int:
		if not files.has(file):
			return 0
		return (files[file] as PackedByteArray).size()

	func fileRead(file: String, data_to_read: int) -> Dictionary:
		if not files.has(file):
			return {"ret": 0, "buf": PackedByteArray()}
		var data: PackedByteArray = files[file]
		var length: int = mini(data_to_read, data.size())
		return {"ret": length, "buf": data.slice(0, length)}

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	# 1) 没有 GodotSteam 时：检测应返回 null，Platform 使用本地回退。
	if not Engine.has_singleton("Steam"):
		_assert_eq(SteamPlatformAdapter.create_if_available([]) == null, true, "无 GodotSteam 时返回 null")
		_assert_eq(Platform.get_platform_name(), "local", "无 Steam 时平台使用本地回退")

	# 2) 注入假 Steam 后端，验证适配器逻辑。
	var fake := FakeSteamBackend.new()
	var adapter := SteamPlatformAdapter.new(
		fake, [&"first_plant", &"first_harvest", &"first_dialogue"]
	)
	_assert_eq(adapter.is_available(), true, "假 Steam 初始化成功")
	_assert_eq(adapter.get_platform_name(), "steam", "平台名称为 steam")
	_assert_eq(adapter.is_achievement_unlocked(&"first_plant"), false, "初始成就未解锁")
	_assert_eq(adapter.unlock_achievement(&"first_plant"), true, "首次解锁返回 true")
	_assert_eq(fake.store_calls, 1, "解锁后调用 storeStats")
	_assert_eq(adapter.is_achievement_unlocked(&"first_plant"), true, "解锁后可查询")
	_assert_eq(adapter.unlock_achievement(&"first_plant"), false, "重复解锁返回 false")
	_assert_eq(fake.store_calls, 1, "重复解锁不再次 storeStats")
	_assert_eq(adapter.unlock_achievement(&"unknown_achievement"), false, "未知成就不解锁")
	var unlocked: PackedStringArray = adapter.get_unlocked_achievements()
	_assert_eq(unlocked.size(), 1, "已解锁成就数量")
	_assert_eq(unlocked.has("first_plant"), true, "已解锁列表包含 first_plant")

	# 3) 云存档：上传 / 下载经由假 Steam Remote Storage 完成。
	_write_text(TEST_SOURCE, "steam-save-payload")
	_assert_eq(adapter.upload_save("slot_1.tres", TEST_SOURCE), true, "上传到假 Steam Cloud")
	_assert_eq(fake.files.has("slot_1.tres"), true, "假 Steam Cloud 收到文件")
	_remove_file(TEST_SOURCE)
	_assert_eq(adapter.download_save("slot_1.tres", TEST_TARGET), true, "从假 Steam Cloud 下载")
	_assert_eq(_read_text(TEST_TARGET), "steam-save-payload", "下载内容一致")
	_assert_eq(adapter.download_save("missing.tres", TEST_TARGET), false, "缺失的云存档返回 false")

	# 4) 初始化失败时适配器不可用，Platform 应继续回退本地。
	var bad_fake := FakeSteamBackend.new()
	bad_fake.init_response = {"status": 2, "verbal": "Steam not running"}
	var unavailable := SteamPlatformAdapter.new(bad_fake, [&"first_plant"])
	_assert_eq(unavailable.is_available(), false, "初始化失败时适配器不可用")
	_assert_eq(unavailable.unlock_achievement(&"first_plant"), false, "不可用时不解锁成就")
	_assert_eq(unavailable.upload_save("slot_1.tres", TEST_TARGET), false, "不可用时不上传云存档")

	_remove_file(TEST_SOURCE)
	_remove_file(TEST_TARGET)
	_finish()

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
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _finish() -> void:
	if _failed:
		print("STEAM_ADAPTER_TEST_FAILED")
		get_tree().quit(1)
		return
	print("STEAM_ADAPTER_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("SteamAdapterTest：" + message)
