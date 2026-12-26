extends Node
## 存档管理（Autoload：SaveManager）。
##
## 负责：
## - 存档槽位（自动存档 + 3 个手动存档槽）的文件读写；
## - 存档版本检查与迁移入口；
## - “最近一次存档”的查找（供主菜单「继续游戏」使用）。
##
## 不负责：决定存档内容。SaveData 由 GameManager 根据当前时间、背包、灵田等运行数据组装；
## 读取成功后也由 GameManager 把数据分发给各个系统。
##
## 文件位置：默认 user://saves/slot_<id>.tres（自动槽为 0，手动槽为 1~3）。
## 自动化测试可以通过修改 save_root 指向独立测试目录，避免污染真实存档。

## 当前存档格式版本。
const CURRENT_SAVE_VERSION: int = 1
## 自动存档槽位编号。
const AUTO_SLOT_ID: int = 0
## 手动存档槽数量（槽位编号 1 ~ MANUAL_SLOT_COUNT）。
const MANUAL_SLOT_COUNT: int = 3

## 存档根目录（可在测试或调试时修改）。
var save_root: String = "user://saves"

func _ready() -> void:
	_ensure_save_dir()

## 确保存档目录存在。
func _ensure_save_dir() -> bool:
	var absolute_dir: String = ProjectSettings.globalize_path(save_root)
	if DirAccess.dir_exists_absolute(absolute_dir):
		return true
	var err: Error = DirAccess.make_dir_recursive_absolute(absolute_dir)
	if err != OK:
		push_error("SaveManager：无法创建存档目录：%s（错误码 %d）" % [save_root, err])
		return false
	return true

## 槽位编号是否合法：0 为自动存档，1~3 为手动存档。
func is_valid_slot_id(slot_id: int) -> bool:
	return slot_id == AUTO_SLOT_ID or (slot_id >= 1 and slot_id <= MANUAL_SLOT_COUNT)

## 槽位对应的存档文件路径。
func get_slot_path(slot_id: int) -> String:
	return "%s/slot_%d.tres" % [save_root, slot_id]

## 某个槽位是否有存档文件。
func has_slot(slot_id: int) -> bool:
	if not is_valid_slot_id(slot_id):
		return false
	return FileAccess.file_exists(get_slot_path(slot_id))

## 是否存在任意存档（自动或手动）。
func has_any_save() -> bool:
	for slot_id in _all_slot_ids():
		if has_slot(slot_id):
			return true
	return false

## 保存到自动存档槽位。
func save_auto(data: SaveData) -> bool:
	return save_slot(AUTO_SLOT_ID, data)

## 保存到手动槽位（slot_number 为 1 ~ MANUAL_SLOT_COUNT）。
func save_manual(slot_number: int, data: SaveData) -> bool:
	if slot_number < 1 or slot_number > MANUAL_SLOT_COUNT:
		push_warning("SaveManager：手动存档槽编号越界：%d（应为 1~%d）" % [slot_number, MANUAL_SLOT_COUNT])
		return false
	return save_slot(slot_number, data)

## 保存到指定槽位。会写入版本号与保存时间。
func save_slot(slot_id: int, data: SaveData) -> bool:
	if not is_valid_slot_id(slot_id):
		push_warning("SaveManager：无效的存档槽位：%d" % slot_id)
		return false
	if data == null:
		push_warning("SaveManager：SaveData 为空，无法保存。")
		return false
	if not _ensure_save_dir():
		return false
	data.version = CURRENT_SAVE_VERSION
	# 用毫秒时间戳，避免 1 秒内连续保存时“最近存档”无法区分先后。
	data.saved_at_unix_ms = int(Time.get_unix_time_from_system() * 1000.0)
	var path: String = get_slot_path(slot_id)
	var err: Error = ResourceSaver.save(data, path)
	if err != OK:
		push_error("SaveManager：保存存档失败：%s（错误码 %d）" % [path, err])
		return false
	SignalBus.save_slots_changed.emit()
	return true

## 读取指定槽位；没有存档 / 读取失败 / 版本过新时返回 null。
func load_slot(slot_id: int) -> SaveData:
	if not is_valid_slot_id(slot_id):
		push_warning("SaveManager：无效的存档槽位：%d" % slot_id)
		return null
	var path: String = get_slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var data: SaveData = loaded as SaveData
	if data == null:
		push_warning("SaveManager：存档文件格式不正确：%s" % path)
		return null
	if data.version > CURRENT_SAVE_VERSION:
		push_warning("SaveManager：存档版本过新（%d > %d），无法读取：%s" % [
			data.version, CURRENT_SAVE_VERSION, path,
		])
		return null
	if data.version < CURRENT_SAVE_VERSION:
		data = _migrate(data)
		if data == null:
			return null
	return data

## 找到最近保存的槽位（按 saved_at_unix_ms）；没有存档时返回 -1。
func get_latest_slot_id() -> int:
	var latest_slot: int = -1
	var latest_time_ms: int = -1
	for slot_id in _all_slot_ids():
		if not has_slot(slot_id):
			continue
		var data: SaveData = load_slot(slot_id)
		if data == null:
			continue
		if data.saved_at_unix_ms > latest_time_ms:
			latest_time_ms = data.saved_at_unix_ms
			latest_slot = slot_id
	return latest_slot

## 读取最近保存的存档（供主菜单「继续游戏」使用）；没有可用存档时返回 null。
func load_latest() -> SaveData:
	var latest_slot: int = get_latest_slot_id()
	if latest_slot < 0:
		return null
	return load_slot(latest_slot)

## 把某个本地存档槽上传到平台云存档（由存档界面 / 后续自动同步调用）。
## 云存档 key 直接使用槽位文件名（例如 slot_0.tres）；实际平台适配由 Platform 服务完成。
func upload_slot_to_cloud(slot_id: int) -> bool:
	if not is_valid_slot_id(slot_id):
		push_warning("SaveManager：无效的存档槽位：%d" % slot_id)
		return false
	if not has_slot(slot_id):
		push_warning("SaveManager：要上传的存档槽位没有本地存档：%d" % slot_id)
		return false
	var local_path: String = get_slot_path(slot_id)
	return Platform.upload_save(local_path.get_file(), local_path)

## 从平台云存档下载到某个本地存档槽（会覆盖该槽位已有文件）。
func download_slot_from_cloud(slot_id: int) -> bool:
	if not is_valid_slot_id(slot_id):
		push_warning("SaveManager：无效的存档槽位：%d" % slot_id)
		return false
	var local_path: String = get_slot_path(slot_id)
	return Platform.download_save(local_path.get_file(), local_path)

## 删除指定槽位，成功或本来就不存在时返回 true。
func delete_slot(slot_id: int) -> bool:
	if not is_valid_slot_id(slot_id):
		return false
	if not has_slot(slot_id):
		return true
	var absolute_path: String = ProjectSettings.globalize_path(get_slot_path(slot_id))
	var err: Error = DirAccess.remove_absolute(absolute_path)
	if err != OK:
		push_error("SaveManager：删除存档失败：%s（错误码 %d）" % [absolute_path, err])
		return false
	SignalBus.save_slots_changed.emit()
	return true

## 删除所有槽位的存档（可用于重新开始 / 清理测试目录）。
func delete_all_slots() -> void:
	for slot_id in _all_slot_ids():
		delete_slot(slot_id)

## 版本迁移入口。
## 当前最新版本为 1；如果以后增加字段导致版本提升，就在这里按 version 逐级补齐旧数据。
func _migrate(data: SaveData) -> SaveData:
	if data == null:
		return null
	if data.version < 1:
		# 早期原型存档（版本 0）没有统一格式，仅做最低限度的版本标记。
		data.version = 1
	if data.version < CURRENT_SAVE_VERSION:
		push_warning("SaveManager：没有从版本 %d 升级到 %d 的迁移步骤，将按当前结构读取。" % [
			data.version, CURRENT_SAVE_VERSION,
		])
		data.version = CURRENT_SAVE_VERSION
	return data

func _all_slot_ids() -> Array[int]:
	var slot_ids: Array[int] = [AUTO_SLOT_ID]
	for slot_number in range(1, MANUAL_SLOT_COUNT + 1):
		slot_ids.append(slot_number)
	return slot_ids
