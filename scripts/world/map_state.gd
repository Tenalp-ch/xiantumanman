class_name MapState
extends RefCounted
## 房间的运行时地块状态（纯数据，不修改 TileData）。
##
## 用途：记录例如“这块灵田被挖过”“这扇门打开了”“这个机关触发了”等与地图格子相关的
## 运行时变化。数据按“图层 id -> 格子坐标 -> 状态字典”保存；显示层需要时读取这里，
## 再调用 TileMapLayer 的显示更新方法。不要把这些状态写进 TileData / 配置资源。

## 图层 id -> { Vector2i: Dictionary }
var _layers: Dictionary = {}

## 清空所有运行时地块状态。
func reset() -> void:
	_layers.clear()

## 设置某个图层的某个格子状态（会复制传入字典，避免外部继续修改内部数据）。
func set_cell_state(layer_id: StringName, cell: Vector2i, state: Dictionary) -> void:
	if layer_id == &"":
		push_warning("MapState：layer_id 不能为空。")
		return
	if not _layers.has(layer_id):
		_layers[layer_id] = {}
	_layers[layer_id][cell] = state.duplicate(true)

## 读取某个格子的状态副本；没有记录时返回空字典。
func get_cell_state(layer_id: StringName, cell: Vector2i) -> Dictionary:
	if not _layers.has(layer_id):
		return {}
	var layer: Dictionary = _layers[layer_id]
	if not layer.has(cell):
		return {}
	var state: Dictionary = layer[cell]
	return state.duplicate(true)

## 某个格子是否有运行时状态。
func has_cell_state(layer_id: StringName, cell: Vector2i) -> bool:
	return _layers.has(layer_id) and _layers[layer_id].has(cell)

## 删除某个格子的状态（例如机关复位）。
func erase_cell_state(layer_id: StringName, cell: Vector2i) -> void:
	if not _layers.has(layer_id):
		return
	var layer: Dictionary = _layers[layer_id]
	layer.erase(cell)
	if layer.is_empty():
		_layers.erase(layer_id)

## 清空某一层的全部状态。
func clear_layer(layer_id: StringName) -> void:
	_layers.erase(layer_id)

## 某个图层当前有状态的格子数量。
func get_layer_cell_count(layer_id: StringName) -> int:
	if not _layers.has(layer_id):
		return 0
	var layer: Dictionary = _layers[layer_id]
	return layer.size()

## 返回某个图层全部状态的副本。
func get_layer_cells(layer_id: StringName) -> Dictionary:
	if not _layers.has(layer_id):
		return {}
	var layer: Dictionary = _layers[layer_id]
	return layer.duplicate(true)

## 导出给 SaveData 的深拷贝。
func export_state() -> Dictionary:
	return _layers.duplicate(true)

## 从 SaveData 导入状态（会覆盖当前内容）。
func import_state(state: Dictionary) -> void:
	_layers = state.duplicate(true)
