extends Node
## 设置与音频自检：SettingsData 持久化、音频总线音量、BGM / SFX 请求、设置界面双向绑定。
## 运行方式：
## godot --headless --path . res://tests/settings_audio_test.tscn

const TEST_SETTINGS_PATH: String = "user://test_settings_audio.tres"

var _failed: bool = false
var _settings_changed_count: int = 0

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	# 使用独立测试设置文件，避免改动真实 user://settings.tres。
	SettingsManager.settings_path = TEST_SETTINGS_PATH
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	SignalBus.settings_changed.connect(_on_settings_changed)
	SettingsManager.load_settings()
	_assert_approx(SettingsManager.get_settings().master_volume, 0.8, "默认总音量")
	_assert_approx(SettingsManager.get_settings().music_volume, 0.7, "默认音乐音量")
	_assert_approx(SettingsManager.get_settings().sfx_volume, 0.8, "默认音效音量")
	_assert_eq(SettingsManager.get_settings().fullscreen, false, "默认窗口模式")

	_settings_changed_count = 0
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_MASTER_VOLUME, 0.5)
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_MUSIC_VOLUME, 0.25)
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_SFX_VOLUME, 0.4)
	SignalBus.setting_change_requested.emit(SettingsManager.KEY_FULLSCREEN, true)
	_assert_approx(SettingsManager.get_settings().master_volume, 0.5, "设置总音量")
	_assert_approx(SettingsManager.get_settings().music_volume, 0.25, "设置音乐音量")
	_assert_approx(SettingsManager.get_settings().sfx_volume, 0.4, "设置音效音量")
	_assert_eq(SettingsManager.get_settings().fullscreen, true, "设置全屏")
	_assert_eq(_settings_changed_count, 4, "每次设置变化都广播 settings_changed")
	_assert_eq(FileAccess.file_exists(TEST_SETTINGS_PATH), true, "设置文件已保存")

	# 重新从文件加载，确认设置持久化。
	SettingsManager.load_settings()
	_assert_approx(SettingsManager.get_settings().master_volume, 0.5, "重载后总音量")
	_assert_approx(SettingsManager.get_settings().music_volume, 0.25, "重载后音乐音量")
	_assert_approx(SettingsManager.get_settings().sfx_volume, 0.4, "重载后音效音量")
	_assert_eq(SettingsManager.get_settings().fullscreen, true, "重载后全屏")

	# AudioManager 应在 settings_changed 后把线性音量应用到对应总线。
	var music_bus: int = AudioServer.get_bus_index("Music")
	var sfx_bus: int = AudioServer.get_bus_index("SFX")
	_assert_eq(music_bus >= 0, true, "Music 音频总线存在")
	_assert_eq(sfx_bus >= 0, true, "SFX 音频总线存在")
	if music_bus >= 0 and sfx_bus >= 0:
		_assert_eq(AudioServer.is_bus_mute(music_bus), false, "Music 总线未静音")
		_assert_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.25), "Music 总线音量")
		_assert_approx(AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(0.4), "SFX 总线音量")
		_assert_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5), "Master 总线音量")

	# 曲目表应包含占位音频，并且能通过事件总线播放 / 停止。
	_assert_eq(AudioManager.has_bgm_track(&"bgm_menu"), true, "BGM 曲目表包含 bgm_menu")
	_assert_eq(AudioManager.has_bgm_track(&"bgm_courtyard"), true, "BGM 曲目表包含 bgm_courtyard")
	_assert_eq(AudioManager.has_sfx_track(&"sfx_ui_click"), true, "音效表包含 sfx_ui_click")
	SignalBus.play_bgm_requested.emit(&"bgm_menu")
	await get_tree().process_frame
	_assert_eq(AudioManager.get_current_bgm_id(), &"bgm_menu", "播放菜单 BGM")
	SignalBus.play_sfx_requested.emit(&"sfx_ui_click")
	await get_tree().process_frame
	_assert_eq(AudioManager.get_last_sfx_id(), &"sfx_ui_click", "播放 UI 音效")
	SignalBus.play_bgm_requested.emit(&"")
	_assert_eq(AudioManager.get_current_bgm_id(), &"", "空曲目 id 停止 BGM")

	# 设置界面：控件应显示当前设置，修改滑条应触发 SettingsManager 并更新保存值。
	var settings_screen: Control = load("res://scenes/menu/settings_screen.tscn").instantiate()
	add_child(settings_screen)
	await get_tree().process_frame
	var master_slider := settings_screen.get_node_or_null("Center/Panel/Box/MasterRow/MasterSlider") as HSlider
	var music_slider := settings_screen.get_node_or_null("Center/Panel/Box/MusicRow/MusicSlider") as HSlider
	var music_value_label := settings_screen.get_node_or_null("Center/Panel/Box/MusicRow/MusicValue") as Label
	_assert_eq(master_slider != null, true, "设置界面含总音量滑条")
	_assert_eq(music_slider != null, true, "设置界面含音乐音量滑条")
	if master_slider != null:
		_assert_approx(master_slider.value, 0.5, "设置界面总音量初始值")
	if music_slider != null:
		_assert_approx(music_slider.value, 0.25, "设置界面音乐音量初始值")
		music_slider.value = 0.33
		await get_tree().process_frame
		_assert_approx(SettingsManager.get_settings().music_volume, 0.33, "滑条修改后设置值")
		if music_value_label != null:
			_assert_eq(music_value_label.text, "33%", "滑条百分比文字")
	settings_screen.queue_free()
	await get_tree().process_frame

	# 清理测试设置文件。
	AudioManager.stop_all()
	# 等待音频服务器释放播放对象，避免测试进程退出时出现音频对象泄漏提示。
	await get_tree().create_timer(0.2).timeout
	SignalBus.settings_changed.disconnect(_on_settings_changed)
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	_finish()

func _on_settings_changed(_settings: SettingsData) -> void:
	_settings_changed_count += 1

func _finish() -> void:
	if _failed:
		print("SETTINGS_AUDIO_TEST_FAILED")
		get_tree().quit(1)
		return
	print("SETTINGS_AUDIO_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx(actual: float, expected: float, label: String, tolerance: float = 0.001) -> void:
	if absf(actual - expected) > tolerance:
		_fail("%s 失败（期望≈%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("SettingsAudioTest：" + message)
