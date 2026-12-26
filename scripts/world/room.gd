class_name Room
extends Node2D
## 房间根脚本：保存房间 id、默认出生点 id 与房间自己的运行时地图状态。
##
## 具体地形、碰撞、相机、玩家等仍由房间场景（.tscn）组成；
## 这个脚本不写任何节点路径，也不直接控制关卡切换。

## 房间 id（对应 RoomData.id，例如 courtyard / test_arena）。
@export var room_id: StringName = &""
## 默认出生点 id（供后续存档 / 房间切换时决定玩家出生位置）。
@export var default_spawn_id: StringName = &"default"

## 房间自己的运行时地块状态；节点只负责表现，不把状态写进 TileData。
var map_state: MapState = MapState.new()

func _ready() -> void:
	if room_id == &"":
		push_warning("Room：%s 没有填写 room_id。" % name)

func get_room_id() -> StringName:
	return room_id

func get_default_spawn_id() -> StringName:
	return default_spawn_id

func get_map_state() -> MapState:
	return map_state
