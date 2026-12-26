extends Node
## 特效生成器：监听 SignalBus.damage_number_requested，在角色预设的锚点上生成伤害数字。
##
## 本脚本不决定什么时候造成伤害，也不设置任何节点的 position：
## 每个 anchor（通常是角色场景里的 DamageAnchor）第一次被请求时，会在它下面创建一个
## ObjectPool；伤害数字作为池的子节点存在并随之继承锚点位置，由 ObjectPool 复用。
## 同一个锚点同时出现多个数字时会自动向池多取几个实例叠加显示。

## 伤害数字场景。
@export var damage_number_scene: PackedScene
## 每个角色锚点第一次生成时预热几个伤害数字（减少战斗中的临时实例化）。
@export var prewarm_per_anchor: int = 1

## anchor 实例 id -> ObjectPool。锚点被销毁后池也随之销毁，下次请求时清理无效记录。
var _anchor_pools: Dictionary = {}

func _ready() -> void:
	SignalBus.damage_number_requested.connect(_on_damage_number_requested)

func _on_damage_number_requested(anchor: Node2D, amount: float) -> void:
	if amount <= 0.0:
		return
	if anchor == null or not is_instance_valid(anchor):
		return
	if damage_number_scene == null:
		push_warning("VfxSpawner：没有配置 damage_number_scene。")
		return
	var pool: ObjectPool = _get_or_create_pool(anchor)
	if pool == null:
		return
	var instance: Node = pool.acquire()
	var number: DamageNumber = instance as DamageNumber
	if number == null:
		if instance != null:
			pool.release(instance)
		push_warning("VfxSpawner：damage_number_scene 的根节点不是 DamageNumber，或池未初始化。")
		return
	if not number.animation_finished.is_connected(_on_damage_number_finished):
		number.animation_finished.connect(_on_damage_number_finished)
	number.show_damage(amount)

## 取得某个锚点的伤害数字池；第一次使用时创建并预热。
func _get_or_create_pool(anchor: Node2D) -> ObjectPool:
	_prune_invalid_pools()
	var anchor_id: int = anchor.get_instance_id()
	var existing: ObjectPool = _anchor_pools.get(anchor_id) as ObjectPool
	if existing != null and is_instance_valid(existing) and existing.get_parent() == anchor:
		return existing
	var pool := ObjectPool.new()
	pool.name = "DamageNumberPool"
	anchor.add_child(pool)
	pool.setup(damage_number_scene, maxi(0, prewarm_per_anchor))
	_anchor_pools[anchor_id] = pool
	return pool

## 归还伤害数字：仅当父节点是对象池时才归还；池随锚点销毁时信号不会触发，无需额外清理。
func _on_damage_number_finished(number: Node2D) -> void:
	if not is_instance_valid(number):
		return
	var parent: Node = number.get_parent()
	if parent is ObjectPool:
		(parent as ObjectPool).release(number)

## 清理锚点已销毁的池记录，避免字典长期保留失效引用。
func _prune_invalid_pools() -> void:
	for anchor_id in _anchor_pools.keys():
		var pool: Variant = _anchor_pools[anchor_id]
		if not is_instance_valid(pool):
			_anchor_pools.erase(anchor_id)
