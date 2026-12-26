extends Node
## 场景路由（Autoload：SceneRouter）。
##
## 负责：
## 1. 接收 SignalBus.scene_change_requested 请求；
## 2. 用后台线程加载目标 PackedScene；
## 3. 加载期间显示加载页（loading_screen.tscn），并广播进度；
## 4. 加载完成后切换当前场景、销毁加载页、广播 scene_changed。
##
## 性能说明：只有加载期间才打开 _process 检查后台加载状态，加载完成立即关闭。
## 这里检查的是资源加载器状态，不是 UI 或玩家状态，符合 SKILL 规则。

## 加载页场景。作为 SceneRouter 的子节点显示，因此不会随当前场景切换被销毁。
const LOADING_SCREEN_SCENE: PackedScene = preload("res://scenes/boot/loading_screen.tscn")

## 是否正在处理一次场景切换（从收到请求开始，到新场景加载完成并广播 scene_changed 为止）。
var _busy: bool = false
## 当前要加载的目标场景路径。
var _target_path: String = ""
## 当前显示的加载页节点；没有加载时为 null。
var _loading_overlay: Node = null
## 上一次广播过的进度，用来避免进度几乎不变时反复发信号。
var _last_progress: float = -1.0

func _ready() -> void:
	set_process(false)
	SignalBus.scene_change_requested.connect(_on_scene_change_requested)

## 收到场景切换请求。若已有加载任务，忽略新请求并给出警告，避免同时加载两个场景。
func _on_scene_change_requested(scene_path: String) -> void:
	if _busy:
		push_warning("SceneRouter：已有场景正在加载，忽略本次切换请求：%s" % scene_path)
		return

	# 先确认目标存在且确实是一个场景，避免把错误路径交给加载器。
	if not ResourceLoader.exists(scene_path, "PackedScene"):
		_fail(scene_path)
		return

	_busy = true
	_target_path = scene_path
	_last_progress = -1.0

	# 先创建并挂上加载页，再广播“开始加载”，这样加载页不会漏掉进度信号。
	_show_loading_overlay()
	SignalBus.scene_load_started.emit(scene_path)

	# 请求后台线程加载；加载状态会在 _process 中检查。
	var err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	if err != OK:
		_fail(scene_path)
		return
	set_process(true)

## 只在加载期间被调用：检查后台加载状态并广播进度。
func _process(_delta: float) -> void:
	if not _busy:
		set_process(false)
		return

	var progress: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, progress)

	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			var value: float = clampf(float(progress[0]), 0.0, 1.0)
			if not is_equal_approx(value, _last_progress):
				_last_progress = value
				SignalBus.scene_load_progress_changed.emit(value)
	elif status == ResourceLoader.THREAD_LOAD_LOADED:
		# 加载完成：先停止轮询，再执行真正的场景切换。
		set_process(false)
		_finish_loading()
	else:
		# THREAD_LOAD_FAILED 或 THREAD_LOAD_INVALID_RESOURCE
		set_process(false)
		_fail(_target_path)

## 后台加载完成后：取出 PackedScene、切换当前场景、清理加载页并广播完成信号。
func _finish_loading() -> void:
	var path: String = _target_path
	var resource: Resource = ResourceLoader.load_threaded_get(path)
	var packed_scene: PackedScene = resource as PackedScene
	if packed_scene == null:
		_fail(path)
		return

	# 广播 100%，让进度条走满。
	SignalBus.scene_load_progress_changed.emit(1.0)

	var err: Error = get_tree().change_scene_to_packed(packed_scene)
	if err != OK:
		_fail(path)
		return

	# change_scene_to_packed 会在本帧末尾才真正把新场景加入场景树。
	# 这里等一帧再广播“切换完成”，保证监听者看到的是新场景。
	await get_tree().process_frame

	_busy = false
	_target_path = ""
	_last_progress = -1.0
	_free_loading_overlay()
	SignalBus.scene_changed.emit(path)

## 创建加载页并挂到 SceneRouter 下（临时子节点，切换完成后销毁）。
func _show_loading_overlay() -> void:
	_free_loading_overlay()
	_loading_overlay = LOADING_SCREEN_SCENE.instantiate()
	add_child(_loading_overlay)

## 销毁当前加载页。
func _free_loading_overlay() -> void:
	if is_instance_valid(_loading_overlay):
		_loading_overlay.queue_free()
	_loading_overlay = null

## 统一的失败处理：复位状态、关闭加载页、打印错误并广播失败信号。
func _fail(scene_path: String) -> void:
	_busy = false
	_target_path = ""
	_last_progress = -1.0
	set_process(false)
	_free_loading_overlay()
	push_error("SceneRouter：场景加载失败：%s" % scene_path)
	SignalBus.scene_load_failed.emit(scene_path)
