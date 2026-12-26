class_name PlatformAdapter
extends RefCounted
## 平台适配器接口（Steam / 本地回退等）。
##
## 业务代码不直接调用 Steam 等平台 API，而是通过 Platform 服务（Autoload）转发到某个适配器。
## 新平台接入时只需要继承本类、实现下面全部方法，然后在 Platform.set_adapter() 中替换。
## 当前只实现了本地回退 LocalPlatformAdapter；Steam 适配器等接入 GodotSteam 后再补。
##
## 基类方法只给出错误提示与安全返回值，属于接口契约，不是可用的空实现。

## 平台名称，例如 "local" / "steam"。
func get_platform_name() -> String:
	push_error("PlatformAdapter：子类必须实现 get_platform_name()。")
	return "unknown"

## 解锁成就。返回 true 表示这次是“新解锁”，false 表示已经解锁过或失败。
func unlock_achievement(_achievement_id: StringName) -> bool:
	push_error("PlatformAdapter：子类必须实现 unlock_achievement()。")
	return false

## 查询成就是否已解锁。
func is_achievement_unlocked(_achievement_id: StringName) -> bool:
	push_error("PlatformAdapter：子类必须实现 is_achievement_unlocked()。")
	return false

## 返回所有已解锁成就 id。
func get_unlocked_achievements() -> PackedStringArray:
	push_error("PlatformAdapter：子类必须实现 get_unlocked_achievements()。")
	return PackedStringArray()

## 把本地存档文件上传到平台云存档。
## cloud_key 是云端的文件名（例如 slot_0.tres）；local_path 是本地存档路径。
func upload_save(_cloud_key: String, _local_path: String) -> bool:
	push_error("PlatformAdapter：子类必须实现 upload_save()。")
	return false

## 从平台云存档下载到本地路径。
func download_save(_cloud_key: String, _local_path: String) -> bool:
	push_error("PlatformAdapter：子类必须实现 download_save()。")
	return false
