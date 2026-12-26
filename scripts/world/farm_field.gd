class_name FarmField
extends Area2D
## 可点击的灵田区域。
##
## 一块灵田用一个 Area2D 覆盖（而不是每个格子一个节点），鼠标左键点击时：
## 1. 把点击位置换算成田块内的“第几列、第几行”；
## 2. 通过 SignalBus.farm_cell_clicked(field_id, cell) 发出请求；
## 3. 是播种、收获还是浇水 / 施肥，由 GameManager 根据当前照料模式和田块状态决定。
##
## 注意：本节点只负责“点了哪一格”，不保存任何作物数据。

## 田块标识（与 GameManager / 作物显示层对应）。
@export var field_id: StringName = &"courtyard_main"
## 这块田有多少列、多少行格子。
@export var grid_size: Vector2i = Vector2i(24, 12)
## 每个格子的边长（像素），需与房间使用的图块尺寸一致。
@export_range(1, 256, 1, "suffix:px") var tile_size: int = 16

func _ready() -> void:
	input_pickable = true
	input_event.connect(_on_input_event)

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return

	# event.position 是视口坐标；用节点自身的画布变换逆矩阵换算成节点局部坐标。
	var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * mouse_event.position
	var cell := Vector2i(
		floori(local_position.x / float(tile_size)),
		floori(local_position.y / float(tile_size))
	)
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_size.x or cell.y >= grid_size.y:
		return

	SignalBus.farm_cell_clicked.emit(field_id, cell)
