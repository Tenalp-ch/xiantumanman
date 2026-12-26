extends Node
## 世界管理器 / 房间切换集成测试。
## 运行方式：
## godot --headless --path . res://tests/world_manager_test.tscn

var _failed: bool = false
var _room_changed_ids: Array[StringName] = []

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SignalBus.room_changed.connect(_on_room_changed)
	var world_scene := load("res://scenes/world/world.tscn") as PackedScene
	if world_scene == null:
		_fail("无法加载 world.tscn")
		return
	var world: Node = world_scene.instantiate()
	add_child(world)
	await get_tree().process_frame

	var manager := world as WorldManager
	if manager == null:
		_fail("World 根节点没有挂载 WorldManager")
		return
	_assert_eq(manager.get_current_room_id(), &"courtyard", "初始房间为 courtyard")
	_assert_eq(world.get_node_or_null("Room") != null, true, "初始房间节点存在")
	_assert_eq(_room_changed_ids, [&"courtyard"], "初始房间广播一次 room_changed")

	# 通过事件总线请求切换到测试场地。
	SignalBus.room_change_requested.emit(&"test_arena")
	await get_tree().process_frame
	await get_tree().physics_frame
	_assert_eq(manager.get_current_room_id(), &"test_arena", "房间已切换到 test_arena")
	_assert_eq(_room_changed_ids, [&"courtyard", &"test_arena"], "room_changed 信号")
	_assert_eq(world.get_node_or_null("Room/YSortRoot/Player") != null, true, "测试场地里有 Player")
	_assert_eq(manager.switch_room(&"test_arena"), false, "切换到当前房间返回 false")

	# 再切回洞天前庭。
	SignalBus.room_change_requested.emit(&"courtyard")
	await get_tree().process_frame
	await get_tree().physics_frame
	_assert_eq(manager.get_current_room_id(), &"courtyard", "房间已切回 courtyard")
	_assert_eq(_room_changed_ids, [&"courtyard", &"test_arena", &"courtyard"], "room_changed 信号序列")
	_assert_eq(world.get_node_or_null("Room/Camera2D") != null, true, "洞天前庭相机存在")

	SignalBus.room_changed.disconnect(_on_room_changed)
	world.queue_free()
	await get_tree().process_frame
	_finish()

func _on_room_changed(room_id: StringName) -> void:
	_room_changed_ids.append(room_id)

func _finish() -> void:
	if _failed:
		print("WORLD_MANAGER_TEST_FAILED")
		get_tree().quit(1)
		return
	print("WORLD_MANAGER_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("WorldManagerTest：" + message)
