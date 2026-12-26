extends Node
## 音频管理（Autoload：AudioManager）。
##
## 统一播放入口：
## - 接收 SignalBus.play_bgm_requested(track_id) 并播放背景音乐（空 id 表示停止）；
## - 接收 SignalBus.play_sfx_requested(sfx_id) 并播放音效（使用多个播放器轮换，允许重叠）；
## - 接收 SignalBus.settings_changed 并应用 Music / SFX / Master 总线音量。
##
## 不决定“什么时候播放”；播放时机由 GameManager / 界面 / 系统发出的请求信号决定。
## 曲目映射来自 data/config/audio/audio_library.tres；找不到曲目时给出警告，不会崩溃。

const AUDIO_LIBRARY_PATH: String = "res://data/config/audio/audio_library.tres"
const MUSIC_BUS: String = "Music"
const SFX_BUS: String = "SFX"
## 同时可播放的音效数量（防止同一帧多次音效互相打断）。
const SFX_PLAYER_COUNT: int = 4

var _library: AudioLibrary = null
var _bgm_player: AudioStreamPlayer = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx_index: int = 0
var _current_bgm_id: StringName = &""
var _last_sfx_id: StringName = &""

func _ready() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_create_players()
	_load_library()
	SignalBus.settings_changed.connect(_on_settings_changed)
	SignalBus.play_bgm_requested.connect(_on_play_bgm_requested)
	SignalBus.play_sfx_requested.connect(_on_play_sfx_requested)
	# SettingsManager 在 AudioManager 之前初始化；直接读取当前设置作为初始音量。
	_apply_settings(SettingsManager.get_settings())

## 确保存在指定名称的音频总线（没有就创建并接到 Master）。
func _ensure_bus(bus_name: String) -> int:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index != -1:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index

func _create_players() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	_bgm_player.bus = MUSIC_BUS
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)

	for index in range(SFX_PLAYER_COUNT):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % index
		player.bus = SFX_BUS
		add_child(player)
		_sfx_players.append(player)

func _load_library() -> void:
	if not FileAccess.file_exists(AUDIO_LIBRARY_PATH):
		push_warning("AudioManager：找不到音频曲目表：%s" % AUDIO_LIBRARY_PATH)
		return
	_library = ResourceLoader.load(AUDIO_LIBRARY_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as AudioLibrary
	if _library == null:
		push_warning("AudioManager：音频曲目表格式不正确：%s" % AUDIO_LIBRARY_PATH)

func _on_settings_changed(settings: SettingsData) -> void:
	_apply_settings(settings)

func _apply_settings(settings: SettingsData) -> void:
	if settings == null:
		return
	_set_bus_volume_linear("Master", settings.master_volume)
	_set_bus_volume_linear(MUSIC_BUS, settings.music_volume)
	_set_bus_volume_linear(SFX_BUS, settings.sfx_volume)

## 把 0.0~1.0 的线性音量应用到指定音频总线。
func _set_bus_volume_linear(bus_name: String, linear_volume: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	var volume: float = clampf(linear_volume, 0.0, 1.0)
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))

func _on_play_bgm_requested(track_id: StringName) -> void:
	play_bgm(track_id)

func _on_play_sfx_requested(sfx_id: StringName) -> void:
	play_sfx(sfx_id)

## 播放背景音乐；track_id 为空表示停止当前音乐。
func play_bgm(track_id: StringName) -> void:
	if track_id == &"":
		stop_bgm()
		return
	if _bgm_player == null:
		return
	if _library == null:
		push_warning("AudioManager：音频曲目表尚未加载，无法播放 BGM：%s" % track_id)
		return
	if _current_bgm_id == track_id and _bgm_player.playing:
		return
	var stream: AudioStream = _library.bgm.get(track_id) as AudioStream
	if stream == null:
		push_warning("AudioManager：找不到背景音乐：%s" % track_id)
		stop_bgm()
		return
	_bgm_player.stop()
	_bgm_player.stream = stream
	_bgm_player.play()
	_current_bgm_id = track_id

## 停止背景音乐。
func stop_bgm() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	_current_bgm_id = &""

## 停止背景音乐与所有音效（切换到静音 / 退出前的清理会用）。
func stop_all() -> void:
	stop_bgm()
	for player in _sfx_players:
		if player != null:
			player.stop()
			player.stream = null
	_last_sfx_id = &""

## 占位 BGM 没有在导入时配置循环播放；播放结束后重新开始，形成循环。
func _on_bgm_finished() -> void:
	if _current_bgm_id != &"" and _bgm_player != null and _bgm_player.stream != null:
		_bgm_player.play()

## 播放一次音效。多个音效可重叠，播放器数量不够时轮换最旧的一个。
func play_sfx(sfx_id: StringName) -> void:
	if sfx_id == &"" or _sfx_players.is_empty():
		return
	if _library == null:
		push_warning("AudioManager：音频曲目表尚未加载，无法播放音效：%s" % sfx_id)
		return
	var stream: AudioStream = _library.sfx.get(sfx_id) as AudioStream
	if stream == null:
		push_warning("AudioManager：找不到音效：%s" % sfx_id)
		return
	var player: AudioStreamPlayer = null
	for candidate in _sfx_players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = _sfx_players[_next_sfx_index]
		_next_sfx_index = (_next_sfx_index + 1) % _sfx_players.size()
	player.stream = stream
	player.play()
	_last_sfx_id = sfx_id

func get_current_bgm_id() -> StringName:
	return _current_bgm_id

func is_bgm_playing() -> bool:
	return _bgm_player != null and _bgm_player.playing

func get_last_sfx_id() -> StringName:
	return _last_sfx_id

## 退出场景树时停止所有播放并释放流引用，避免退出时留下音频播放对象。
func _exit_tree() -> void:
	stop_all()

func has_bgm_track(track_id: StringName) -> bool:
	return _library != null and _library.bgm.has(track_id)

func has_sfx_track(sfx_id: StringName) -> bool:
	return _library != null and _library.sfx.has(sfx_id)
