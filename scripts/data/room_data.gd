class_name RoomData
extends Resource
## 房间 / 地图元数据（音乐、场景路径、默认出生点）。
##
## 场景用路径按需加载，避免 ConfigDB 启动时把所有房间场景一次性读进内存。

@export var id: StringName = &""
@export var display_name: String = ""
## 房间场景路径（例如 res://scenes/world/rooms/room_courtyard.tscn）。
@export var scene_path: String = ""
## 背景音乐 id（对应 AudioManager 播放的曲目 id，当前版本可留空）。
@export var bgm_id: StringName = &""
## 默认出生点 id（对应房间内的 Marker2D 名称，后续完善房间出生点时使用）。
@export var default_spawn_id: StringName = &""
