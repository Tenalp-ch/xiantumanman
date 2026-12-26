extends Node
## 平台服务（Autoload：Platform）。
##
## 所有平台能力统一收口在这里，再转发给具体 PlatformAdapter（当前是 LocalPlatformAdapter）。
## 业务代码只通过 SignalBus 发出解锁成就 / 请求平台能力，不直接调用 Steam 等平台 API。
##
## 当前实现：
## - 监听 SignalBus.achievement_unlock_requested，解锁成就并广播 achievement_unlocked；
## - 提供 upload_save / download_save 给存档界面或 GameManager 后续调用；
## - 默认使用 LocalPlatformAdapter（user://platform），测试 / 本地回退可替换存储目录。
## - 如果检测到 GodotSteam 且初始化成功，则自动改用 SteamPlatformAdapter；否则本地回退。

const DEFAULT_STORAGE_ROOT: String = "user://platform"

var _adapter: PlatformAdapter = null

func _ready() -> void:
	SignalBus.achievement_unlock_requested.connect(_on_achievement_unlock_requested)
	_select_default_adapter()

## 启动时选择平台：优先尝试 Steam（需要 GodotSteam 插件并已启动 Steam），失败则使用本地回退。
func _select_default_adapter() -> void:
	var known_ids: Array[StringName] = []
	for achievement in ConfigDB.get_all_achievements():
		if achievement != null and achievement.id != &"":
			known_ids.append(achievement.id)
	var steam_adapter: SteamPlatformAdapter = SteamPlatformAdapter.create_if_available(known_ids)
	if steam_adapter != null:
		_adapter = steam_adapter
	else:
		use_local_storage(DEFAULT_STORAGE_ROOT)

## 切换到本地回退适配器（可以指定独立存储目录）。
func use_local_storage(storage_root: String) -> void:
	_adapter = LocalPlatformAdapter.new(storage_root)

## 替换为其他平台适配器（例如未来的 SteamPlatformAdapter）。
func set_adapter(adapter: PlatformAdapter) -> void:
	if adapter == null:
		push_warning("Platform：不能把适配器设置为 null。")
		return
	_adapter = adapter

func get_adapter() -> PlatformAdapter:
	return _adapter

func get_platform_name() -> String:
	return _adapter.get_platform_name() if _adapter != null else "none"

## 解锁成就并广播新解锁事件（已解锁过不会重复广播）。
func unlock_achievement(achievement_id: StringName) -> bool:
	if _adapter == null:
		push_warning("Platform：适配器尚未初始化。")
		return false
	var newly_unlocked: bool = _adapter.unlock_achievement(achievement_id)
	if newly_unlocked:
		SignalBus.achievement_unlocked.emit(achievement_id)
	return newly_unlocked

func is_achievement_unlocked(achievement_id: StringName) -> bool:
	if _adapter == null:
		return false
	return _adapter.is_achievement_unlocked(achievement_id)

func get_unlocked_achievements() -> PackedStringArray:
	if _adapter == null:
		return PackedStringArray()
	return _adapter.get_unlocked_achievements()

func upload_save(cloud_key: String, local_path: String) -> bool:
	if _adapter == null:
		return false
	return _adapter.upload_save(cloud_key, local_path)

func download_save(cloud_key: String, local_path: String) -> bool:
	if _adapter == null:
		return false
	return _adapter.download_save(cloud_key, local_path)

func _on_achievement_unlock_requested(achievement_id: StringName) -> void:
	unlock_achievement(achievement_id)
