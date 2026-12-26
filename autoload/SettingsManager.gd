extends Node
## 设置管理（Autoload：SettingsManager）。
##
## 读写的 SettingsData 保存在 user://settings.tres。
## 界面只需要发出 SignalBus.setting_change_requested(key, value)，
## 真正的字段校验、保存、应用由这里完成；
## 修改后通过 SignalBus.settings_changed(settings) 广播，音频等系统据此刷新。
##
## 这里直接负责“全屏 / 窗口模式”的窗口设置；音量由 AudioManager 监听广播后应用到音频总线。

const DEFAULT_SETTINGS_PATH: String = "user://settings.tres"

## 设置键名（界面和 SettingsManager 共用，避免手写字符串出错）。
const KEY_MASTER_VOLUME: StringName = &"master_volume"
const KEY_MUSIC_VOLUME: StringName = &"music_volume"
const KEY_SFX_VOLUME: StringName = &"sfx_volume"
const KEY_FULLSCREEN: StringName = &"fullscreen"
const KEY_LANGUAGE: StringName = &"language"
const KEY_INPUT_BINDINGS: StringName = &"input_bindings"

## 设置文件路径；自动化测试可以通过修改它指向独立测试文件。
var settings_path: String = DEFAULT_SETTINGS_PATH

var _settings: SettingsData = SettingsData.new()

func _ready() -> void:
	SignalBus.setting_change_requested.connect(_on_setting_change_requested)
	load_settings()

## 当前设置（只读使用；修改请通过 setting_change_requested 信号）。
func get_settings() -> SettingsData:
	return _settings

## 从 settings_path 读取设置。
## 文件不存在或损坏时回退到默认设置；读取后立即应用到窗口 / 广播给其他系统。
func load_settings() -> void:
	if FileAccess.file_exists(settings_path):
		var loaded: SettingsData = ResourceLoader.load(
			settings_path, "", ResourceLoader.CACHE_MODE_IGNORE
		) as SettingsData
		if loaded == null:
			push_warning("SettingsManager：设置文件格式不正确，使用默认设置：%s" % settings_path)
			_settings = SettingsData.new()
		else:
			_settings = loaded
	else:
		_settings = SettingsData.new()
	_sanitize_settings()
	_apply_runtime_settings()
	SignalBus.settings_changed.emit(_settings)

## 把当前设置保存到 settings_path。
func save_settings() -> bool:
	var base_dir: String = settings_path.get_base_dir()
	if base_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))
	var err: Error = ResourceSaver.save(_settings, settings_path)
	if err != OK:
		push_error("SettingsManager：保存设置失败：%s（错误码 %d）" % [settings_path, err])
		return false
	return true

func _on_setting_change_requested(key: StringName, value: Variant) -> void:
	if key == KEY_MASTER_VOLUME:
		_settings.master_volume = clampf(float(value), 0.0, 1.0)
	elif key == KEY_MUSIC_VOLUME:
		_settings.music_volume = clampf(float(value), 0.0, 1.0)
	elif key == KEY_SFX_VOLUME:
		_settings.sfx_volume = clampf(float(value), 0.0, 1.0)
	elif key == KEY_FULLSCREEN:
		_settings.fullscreen = bool(value)
	elif key == KEY_LANGUAGE:
		_settings.language = str(value)
	elif key == KEY_INPUT_BINDINGS:
		if typeof(value) != TYPE_DICTIONARY:
			push_warning("SettingsManager：input_bindings 必须是字典。")
			return
		_settings.input_bindings = (value as Dictionary).duplicate(true)
	else:
		push_warning("SettingsManager：未知的设置项：%s" % key)
		return
	_sanitize_settings()
	_apply_runtime_settings()
	save_settings()
	SignalBus.settings_changed.emit(_settings)

## 把数值限制到合理范围，避免损坏的配置文件把窗口 / 音量设置弄乱。
func _sanitize_settings() -> void:
	_settings.master_volume = clampf(_settings.master_volume, 0.0, 1.0)
	_settings.music_volume = clampf(_settings.music_volume, 0.0, 1.0)
	_settings.sfx_volume = clampf(_settings.sfx_volume, 0.0, 1.0)
	if _settings.language != "zh_CN" and _settings.language != "en":
		_settings.language = "zh_CN"
	# 只保留已知动作、正整数键码；同时兼容字符串形式的历史键名。
	var source_bindings: Dictionary = {}
	if typeof(_settings.input_bindings) == TYPE_DICTIONARY:
		source_bindings = _settings.input_bindings
	var sanitized_bindings: Dictionary = {}
	for action in GameConstants.REBINDABLE_INPUT_ACTIONS:
		var value: Variant = source_bindings.get(action, null)
		if value == null:
			value = source_bindings.get(String(action), null)
		if value == null:
			continue
		var key_code: int = int(value)
		if key_code > 0:
			sanitized_bindings[action] = key_code
	_settings.input_bindings = sanitized_bindings

## 立即应用窗口相关设置；音量由 AudioManager 监听 settings_changed 后应用。
func _apply_runtime_settings() -> void:
	# 键位映射在无头环境下也要应用（自动化测试会检查 InputMap）。
	_apply_input_bindings()
	# 无头模式（自动化测试 / 资源导入）没有真实窗口，跳过窗口模式设置。
	if DisplayServer.get_name() == "headless":
		return
	var window: Window = get_window()
	if window == null:
		return
	window.mode = Window.MODE_FULLSCREEN if _settings.fullscreen else Window.MODE_WINDOWED

## 把设置里的改键重新套到 InputMap。
## 每次都以 project.godot 的默认事件为基准：只替换第一个键盘按键，保留其余默认按键
## （例如移动动作默认同时支持 WASD 和方向键，改键后会保留方向键作为备用）。
func _apply_input_bindings() -> void:
	for action in GameConstants.REBINDABLE_INPUT_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var project_setting: Variant = ProjectSettings.get_setting("input/%s" % action, {})
		if typeof(project_setting) != TYPE_DICTIONARY:
			continue
		var default_events: Variant = (project_setting as Dictionary).get("events", [])
		if typeof(default_events) != TYPE_ARRAY:
			continue
		var override_value: Variant = _settings.input_bindings.get(action, null)
		var override_code: int = int(override_value) if override_value != null else 0
		var rebound_events: Array[InputEvent] = []
		var replaced_primary: bool = false
		for event in default_events:
			if not (event is InputEvent):
				continue
			if not replaced_primary and event is InputEventKey:
				if override_code > 0:
					var custom_event := InputEventKey.new()
					custom_event.physical_keycode = override_code
					rebound_events.append(custom_event)
				else:
					rebound_events.append(event as InputEvent)
				replaced_primary = true
				continue
			# 若改绑后的键已经在默认副按键里，跳过重复项。
			if override_code > 0 and event is InputEventKey:
				var key_event := event as InputEventKey
				if key_event.physical_keycode == override_code or key_event.keycode == override_code:
					continue
			rebound_events.append(event as InputEvent)
		InputMap.action_erase_events(action)
		for event in rebound_events:
			InputMap.action_add_event(action, event)
