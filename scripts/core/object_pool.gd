class_name ObjectPool
extends Node2D
## 对象池：复用特效、投射物、伤害数字等频繁创建 / 销毁的节点。
##
## 使用方式：
## - 在场景里放一个 ObjectPool 节点，由它的父脚本调用 setup(scene, 预热数量)；
## - acquire() 取出一个实例（没有空闲时自动实例化）；
## - release(instance) 归还，归还后实例隐藏并停止处理；
## - 如果实例脚本定义了 on_pool_acquired / on_pool_released，会在取出 / 归还时被调用，
##   用来重置动画、粒子或碰撞状态。
##
## 本类不设置实例的位置 / 尺寸；实例作为池节点的子节点存在，具体放置由使用方决定。
## 使用 Node2D 作为基类，是为了让池中的特效节点在挂在角色预置锚点（Marker2D）下时
## 能正常继承锚点的世界变换；池本身不绘制任何内容。

## 取出一个实例。
signal instance_acquired(instance: Node)
## 归还一个实例。
signal instance_released(instance: Node)

## 要实例化的 PackedScene。
var _scene: PackedScene = null
## 当前空闲（未激活）的实例。
var _available: Array[Node] = []
## 当前正在使用中的实例。
var _active: Array[Node] = []

func _ready() -> void:
	set_process(false)
	set_physics_process(false)

## 初始化对象池。请在第一次 acquire 之前调用；已经初始化过时再次调用会被忽略并给出警告。
func setup(scene: PackedScene, prewarm_count: int = 0) -> void:
	if scene == null:
		push_warning("ObjectPool：要实例化的 PackedScene 为空。")
		return
	if _scene != null:
		push_warning("ObjectPool：已经初始化过，重复的 setup 被忽略。")
		return
	_scene = scene
	for _index in range(maxi(0, prewarm_count)):
		_available.append(_create_instance())

## 取出一个实例。池未初始化时返回 null。
func acquire() -> Node:
	if _scene == null:
		push_warning("ObjectPool：尚未 setup，无法 acquire。")
		return null
	var instance: Node
	if _available.is_empty():
		instance = _create_instance()
	else:
		instance = _available.pop_back()
	_active.append(instance)
	_set_instance_active(instance, true)
	instance_acquired.emit(instance)
	return instance

## 归还一个实例。不是本池当前激活的实例时会被忽略并给出警告。
func release(instance: Node) -> void:
	if instance == null or not _active.has(instance):
		push_warning("ObjectPool：尝试归还不属于本池或未激活的实例。")
		return
	_active.erase(instance)
	_available.append(instance)
	_set_instance_active(instance, false)
	instance_released.emit(instance)

## 归还所有激活中的实例（例如进入新场景 / 新游戏时调用）。
func release_all() -> void:
	for instance in _active.duplicate():
		release(instance)

func get_active_count() -> int:
	return _active.size()

func get_available_count() -> int:
	return _available.size()

func get_total_count() -> int:
	return _active.size() + _available.size()

## 创建一个新的实例并作为池的子节点；初始为未激活状态。
func _create_instance() -> Node:
	var instance: Node = _scene.instantiate()
	add_child(instance)
	_set_instance_active(instance, false)
	return instance

## 切换实例的激活状态：显示 / 隐藏、启用 / 禁用处理，并调用可选的生命周期钩子。
func _set_instance_active(instance: Node, active: bool) -> void:
	if active:
		if instance is CanvasItem:
			instance.visible = true
		instance.process_mode = Node.PROCESS_MODE_INHERIT
		if instance.has_method("on_pool_acquired"):
			instance.call("on_pool_acquired")
	else:
		if instance.has_method("on_pool_released"):
			instance.call("on_pool_released")
		if instance is CanvasItem:
			instance.visible = false
		instance.process_mode = Node.PROCESS_MODE_DISABLED
