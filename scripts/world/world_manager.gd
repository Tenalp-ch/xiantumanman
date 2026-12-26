class_name WorldManager
extends Node2D
## 世界管理器（挂在 World 根节点上）：负责在当前场景内切换房间。
##
## 房间场景由 ConfigDB.get_room(room_id) 取得 RoomData，再按 scene_path 加载并替换当前房间。
## 场景中的初始房间是静态放置的；之后收到 SignalBus.room_change_requested 时执行切换。
## 玩家、背包、时间等长期数据由 GameManager 保存；Room 场景仅负责当前房间的表现与本地状态。
##
## 注意：当前版本切换房间会重新实例化房间场景（包括其中的 Player），因此玩家会被新房间的默认位置
## 重新放置；后续接入存档 / 出生点系统时，再由 GameManager 决定玩家的恢复位置。

## 当前房间节点；初始房间在 world.tscn 中以 %Room 唯一名提供。
var _current_room: Node = null
## 是否正在切换房间，避免重入。
var _switching: bool = false

func _ready() -> void:
	_current_room = get_node_or_null("%Room")
	if _current_room == null:
		push_warning("WorldManager：World 场景中找不到唯一名为 Room 的初始房间。")
	SignalBus.room_change_requested.connect(_on_room_change_requested)
	var initial_room_id: StringName = get_current_room_id()
	if initial_room_id != &"":
		# 初始房间也要广播一次，GameManager 才能知道当前房间 / 出生点并正确保存。
		SignalBus.room_changed.emit(initial_room_id)

## 当前房间节点。
func get_current_room() -> Node:
	return _current_room

## 当前房间 id（读取房间脚本的 get_room_id；没有房间时返回空字符串）。
func get_current_room_id() -> StringName:
	if _current_room != null and is_instance_valid(_current_room) and _current_room.has_method("get_room_id"):
		return _current_room.call("get_room_id")
	return &""

## 切换到指定房间。成功返回 true；房间不存在、场景加载失败或已是当前房间时返回 false。
func switch_room(room_id: StringName) -> bool:
	if _switching:
		push_warning("WorldManager：上一次房间切换尚未完成，忽略本次请求：%s" % room_id)
		return false
	if _current_room != null and get_current_room_id() == room_id:
		return false

	var room_data: RoomData = ConfigDB.get_room(room_id)
	if room_data == null:
		push_warning("WorldManager：找不到房间配置：%s" % room_id)
		return false
	if room_data.scene_path == "" or not ResourceLoader.exists(room_data.scene_path, "PackedScene"):
		push_warning("WorldManager：房间场景不存在：%s" % room_data.scene_path)
		return false
	var packed_scene: PackedScene = load(room_data.scene_path) as PackedScene
	if packed_scene == null:
		push_warning("WorldManager：房间场景加载失败：%s" % room_data.scene_path)
		return false

	_switching = true
	var new_room: Node = packed_scene.instantiate()
	if new_room == null:
		_switching = false
		push_warning("WorldManager：无法实例化房间场景：%s" % room_data.scene_path)
		return false
	# 固定命名为 Room，使外部以 World/Room 访问当前房间的路径保持不变。
	new_room.name = "Room"

	if _current_room != null and is_instance_valid(_current_room):
		remove_child(_current_room)
		_current_room.queue_free()
	add_child(new_room)
	_current_room = new_room
	_switching = false
	SignalBus.room_changed.emit(room_id)
	return true

func _on_room_change_requested(room_id: StringName) -> void:
	switch_room(room_id)
