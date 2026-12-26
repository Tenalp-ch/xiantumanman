class_name GridUtils
extends RefCounted
## 无状态网格工具：世界坐标与格子坐标互转（全部为 static 函数）。
##
## 约定：世界坐标原点为 (0, 0)；每个格子边长为 tile_size 像素。
## 格子 (0, 0) 的“左上角”在世界坐标 (0, 0)，中心在 (tile_size/2, tile_size/2)。

## 世界坐标 → 格子坐标（向下取整；负坐标也会正确落在左侧/上侧的格子）。
static func world_to_cell(world_position: Vector2, tile_size: int) -> Vector2i:
	if tile_size <= 0:
		return Vector2i.ZERO
	return Vector2i(
		floori(world_position.x / float(tile_size)),
		floori(world_position.y / float(tile_size))
	)

## 格子坐标 → 该格子左上角的世界坐标。
static func cell_to_world_top_left(cell: Vector2i, tile_size: int) -> Vector2:
	return Vector2(float(cell.x * tile_size), float(cell.y * tile_size))

## 格子坐标 → 该格子中心的世界坐标。
static func cell_to_world_center(cell: Vector2i, tile_size: int) -> Vector2:
	return cell_to_world_top_left(cell, tile_size) + Vector2(float(tile_size), float(tile_size)) * 0.5

## 判断格子是否在一个 grid_size（列数, 行数）的网格内。
static func is_cell_inside(cell: Vector2i, grid_size: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size.x and cell.y < grid_size.y

## 把格子限制在网格范围内；网格为空时返回 (0, 0)。
static func clamp_cell(cell: Vector2i, grid_size: Vector2i) -> Vector2i:
	if grid_size.x <= 0 or grid_size.y <= 0:
		return Vector2i.ZERO
	return Vector2i(
		clampi(cell.x, 0, grid_size.x - 1),
		clampi(cell.y, 0, grid_size.y - 1)
	)
