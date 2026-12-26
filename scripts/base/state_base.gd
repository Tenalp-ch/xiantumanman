class_name StateBase
extends Node
## 状态基类（供玩家 / 敌人 / NPC 的状态机使用）。
##
## 生命周期由 StateMachine 驱动：
##   enter(previous_state) → 每帧 update / physics_update / handle_input → exit()
## 子类只需要重写关心的回调，并在需要切换状态时调用 request_transition(下一个状态名)。
## 状态本身不保存“全局数据”；数据放在角色或对应系统里。

## 状态名（在状态机所在场景里必须唯一），例如 &"idle"、&"chase"。
@export var state_name: StringName = &""

## 所属状态机；由 StateMachine 在初始化时绑定，子类不要自行修改。
var state_machine: StateMachine = null

## 由状态机调用：绑定所属状态机。
func bind(machine: StateMachine) -> void:
	state_machine = machine

## 进入本状态时调用；previous_state 为进入前的状态（初始状态时为 null）。
func enter(_previous_state: StateBase) -> void:
	return

## 离开本状态时调用。
func exit() -> void:
	return

## 每帧调用（由 StateMachine 转发）。
func update(_delta: float) -> void:
	return

## 每物理帧调用（由 StateMachine 转发）。
func physics_update(_delta: float) -> void:
	return

## 未处理的输入事件（由 StateMachine 转发）。
func handle_input(_event: InputEvent) -> void:
	return

## 请求状态机切换到另一个状态。
func request_transition(next_state: StringName) -> void:
	if state_machine != null:
		state_machine.change_state(next_state)

## 取状态机所属的角色节点（可能为 null）。
func get_actor() -> Node:
	if state_machine == null:
		return null
	return state_machine.get_owner_actor()
