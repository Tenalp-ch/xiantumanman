extends TileMapLayer
## 灵田作物显示层（TileMapLayer）。
##
## 数据在 FarmSystem 里，这里只负责把“某格种了什么、长到第几阶段”画成图块。
## 监听 SignalBus.farm_plot_changed，用 CropData.stage_tiles 中的图块坐标更新本层；
## crop_id 为空时擦除该格图块。

## 共享 TileSet 的 source id（与房间里的其他 TileMapLayer 一致，默认 0）。
const SOURCE_ID: int = 0

## 这个显示层对应哪一块田。
@export var field_id: StringName = &"courtyard_main"
## 田块内 (0,0) 在整张地图上的图块坐标（应与土壤区域的左上角一致）。
@export var origin_cell: Vector2i = Vector2i(48, 24)

func _ready() -> void:
	SignalBus.farm_plot_changed.connect(_on_farm_plot_changed)

func _on_farm_plot_changed(
	changed_field_id: StringName,
	cell: Vector2i,
	crop_id: StringName,
	stage: int,
	_mature: bool
) -> void:
	if changed_field_id != field_id:
		return

	var target_cell: Vector2i = origin_cell + cell
	if crop_id == &"":
		erase_cell(target_cell)
		return

	var crop: CropData = ConfigDB.get_crop(crop_id)
	if crop == null or crop.stage_tiles.is_empty():
		erase_cell(target_cell)
		return

	var stage_index: int = clampi(stage, 0, crop.stage_tiles.size() - 1)
	set_cell(target_cell, SOURCE_ID, crop.stage_tiles[stage_index])
