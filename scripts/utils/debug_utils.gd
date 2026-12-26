class_name DebugUtils
extends RefCounted
## 无状态调试输出工具（全部为 static 函数）。
##
## 统一给日志加上系统名，便于在控制台里筛选。info 只在调试构建中输出；
## warning / error 通过引擎自带的 push_warning / push_error 输出，便于编辑器定位。

## 普通调试信息（仅在调试构建中打印，正式导出版本不输出）。
static func info(system_name: String, message: String) -> void:
	if OS.is_debug_build():
		print("[%s] %s" % [system_name, message])

## 警告信息。
static func warning(system_name: String, message: String) -> void:
	push_warning("[%s] %s" % [system_name, message])

## 错误信息。
static func error(system_name: String, message: String) -> void:
	push_error("[%s] %s" % [system_name, message])
