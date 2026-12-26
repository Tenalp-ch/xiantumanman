class_name StateMachine
extends Node
## 通用有限状态机组件（放到角色场景里，作为角色的子节点）。
##
## 使用方式：
## 1. 在角色场景里放一个 StateMachine 节点，下面放若干个继承 StateBase 的状态子节点，
##    并在每个状态节点上填写唯一的 state_name；
## 2. 角色脚本在 _ready 中调用 state_machine.initialize(self)；
## 3. 状态切换：调用 state_machine.change_state(&"目标状态名")，
##    或在状态内调用 request_transition(&"目标状态名")。
##
## 说明：这里用 get_children() 扫描“同一组件下”的状态节点，属于同一场景内部的组织方式；
## 不会跨系统找其他场景的节点，也不修改任何节点的位置 / 尺寸。

## 状态切换时发出（第一个参数是切换前的状态名，初始进入时为空字符串）。
signal state_changed(from_state: StringName, to_state: StringName)

## 初始化时如果 initialize 没传初始状态，则使用这里配置的状态名。
@export var initial_state: StringName = &""

## 状态机所属的角色节点（由 initialize 传入，不通过 get_parent 查找）。
var _owner_actor: Node = null
## 状态名 -> StateBase。
var _states: Dictionary = {}
## 当前状态与当前状态名（没有激活状态时为 null / 空）。
var _current_state: StateBase = null
var _current_name: StringName = &""
var _initialized: bool = false

func _ready() -> void:
	# 初始化完成前不处理每帧 / 输入回调，避免空状态机浪费性能。
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)

## 初始化状态机：绑定角色、收集子状态、进入初始状态。
## start_state 为空时使用 initial_state；如果还为空，则使用第一个注册的状态。
func initialize(owner_actor: Node, start_state: StringName = &"") -> void:
	_owner_actor = owner_actor
	_states.clear()
	_current_state = null
	_current_name = &""

	for child in get_children():
		if not (child is StateBase):
			continue
		var state: StateBase = child as StateBase
		if state.state_name == &"":
			push_warning("StateMachine：状态节点 %s 没有填写 state_name，已跳过。" % state.name)
			continue
		if _states.has(state.state_name):
			push_warning("StateMachine：状态名重复：%s，已跳过后一个状态。" % state.state_name)
			continue
		state.bind(self)
		_states[state.state_name] = state

	if _states.is_empty():
		push_warning("StateMachine：没有可用的子状态，状态机保持未激活。")
		return

	var target: StringName = start_state
	if target == &"":
		target = initial_state
	if target == &"":
		target = _states.keys()[0]
	if not _states.has(target):
		push_warning("StateMachine：初始状态不存在：%s，使用第一个状态。" % target)
		target = _states.keys()[0]

	_initialized = true
	set_process(true)
	set_physics_process(true)
	set_process_unhandled_input(true)
	change_state(target)

## 动态添加一个状态（用于在角色脚本里用代码创建的状态）。
func add_state(state: StateBase) -> bool:
	if state == null or state.state_name == &"" or _states.has(state.state_name):
		return false
	state.bind(self)
	_states[state.state_name] = state
	return true

## 切换状态；状态不存在或与当前状态相同时返回 false，不做任何切换。
func change_state(next_state: StringName) -> bool:
	if not _states.has(next_state):
		push_warning("StateMachine：尝试切换到不存在的状态：%s" % next_state)
		return false
	var next: StateBase = _states[next_state]
	if next == _current_state:
		return false
	var previous: StateBase = _current_state
	var previous_name: StringName = _current_name
	if previous != null:
		previous.exit()
	_current_state = next
	_current_name = next_state
	next.enter(previous)
	state_changed.emit(previous_name, next_state)
	return true

## 当前状态名；没有激活状态时返回空字符串。
func get_current_state_name() -> StringName:
	return _current_name

## 当前状态对象；没有激活状态时返回 null。
func get_current_state() -> StateBase:
	return _current_state

## 取所属角色节点。
func get_owner_actor() -> Node:
	return _owner_actor

## 是否已经初始化并有激活状态。
func is_active() -> bool:
	return _initialized and _current_state != null

func _process(delta: float) -> void:
	if _current_state != null:
		_current_state.update(delta)

func _physics_process(delta: float) -> void:
	if _current_state != null:
		_current_state.physics_update(delta)

func _unhandled_input(event: InputEvent) -> void:
	if _current_state != null:
		_current_state.handle_input(event)
