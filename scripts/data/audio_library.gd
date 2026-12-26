class_name AudioLibrary
extends Resource
## 音频曲目表：把曲目 id 映射到 AudioStream。
##
## bgm 键为背景音乐 id，例如 &"bgm_menu"；sfx 键为音效 id，例如 &"sfx_ui_click"。
## AudioManager 启动时加载 data/config/audio/audio_library.tres，其他系统只发送 id 请求播放。

@export var bgm: Dictionary = {}
@export var sfx: Dictionary = {}
