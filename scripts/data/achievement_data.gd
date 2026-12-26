class_name AchievementData
extends Resource
## 成就配置（只保存展示用的静态数据）。
##
## 是否已解锁由平台适配器（Platform）负责；本资源不保存解锁状态。
## 当前标题 / 描述使用中文源文本，后续中英文切换时会按源文本提供英文翻译。

## 成就 id；与 Steamworks 后台的成就 API 名称保持一致。
@export var id: StringName = &""
## 成就标题。
@export var title: String = ""
## 成就说明。
@export var description: String = ""
