class_name SettingsData
extends Resource
## 玩家设置数据（持久化为 user://settings.tres，由 SettingsManager 读写）。
##
## 音量范围都是 0.0 ~ 1.0：
## - master_volume 控制全局（Master 总线）；
## - music_volume 控制背景音乐（Music 总线）；
## - sfx_volume 控制音效（SFX 总线）。
## language 预留为简体中文 / 英文语言代码；当前游戏文本仍是简体中文。

@export_range(0.0, 1.0, 0.01) var master_volume: float = 0.8
@export_range(0.0, 1.0, 0.01) var music_volume: float = 0.7
@export_range(0.0, 1.0, 0.01) var sfx_volume: float = 0.8
@export var fullscreen: bool = false
## 语言代码："zh_CN" 或 "en"；由 Localization 服务加载对应翻译。
@export var language: String = "zh_CN"
## 玩家改过的按键绑定：动作名(StringName) -> 物理键码(int)。
## 没有出现在这里的动作使用 project.godot 中的默认绑定；空字典 = 全部默认。
@export var input_bindings: Dictionary = {}
