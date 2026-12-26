class_name ActorBase
extends CharacterBody2D
## 所有可移动角色（玩家、敌人、NPC）的公共基类。
##
## 它只负责“给定方向就移动”这一件通用的事：
## - 不处理输入（由玩家脚本负责）；
## - 不处理 AI（由敌人 / NPC 脚本负责）；
## - 不处理动画与数据（后续由对应模块负责）。
##
## 遵循 SKILL 规则：CharacterBody2D 的移动统一使用 velocity + move_and_slide()，
## 绝不在代码里直接给 position 赋值。

## 移动速度（像素 / 秒）。可在检查器里直接调整；后续可由数据资源覆盖。
## 世界图块改为 16×16、相机放大 2 倍后，默认速度从 220 调到 110，保持屏幕上的移动手感不变。
@export_range(0.0, 1000.0, 1.0, "suffix:px/s") var move_speed: float = 110.0

## 按给定方向移动一步。
## direction 的长度会被限制在 1 以内，避免斜向移动比直线更快。
## 由子类在自己的 _physics_process 里调用：玩家传入输入方向，敌人 / NPC 传入 AI 方向。
func move_in_direction(direction: Vector2) -> void:
	var limited_direction: Vector2 = direction.limit_length(1.0)
	velocity = limited_direction * move_speed
	move_and_slide()
