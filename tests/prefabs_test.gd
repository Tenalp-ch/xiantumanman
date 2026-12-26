extends Node
## 预制体与道具场景自检：Actor 模板、VisualEntity、Interactable 模板、ItemPickup。
## 运行方式：
## godot --headless --path . res://tests/prefabs_test.tscn

var _failed: bool = false
var _pickup_events: int = 0
var _pickup_item_id: StringName = &""
var _pickup_amount: int = 0

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	_test_actor_prefab()
	await _test_visual_entity()
	await _test_interactable_prefab()
	await _test_item_pickup()
	_finish()

func _test_actor_prefab() -> void:
	var actor: Node = load("res://scenes/prefabs/actor.tscn").instantiate()
	add_child(actor)
	_assert_eq(actor is ActorBase, true, "Actor 模板根节点继承 ActorBase")
	_assert_eq(actor.get_node_or_null("HealthComponent") is HealthComponent, true, "Actor 模板含生命组件")
	_assert_eq(actor.get_node_or_null("Hurtbox") is HurtboxComponent, true, "Actor 模板含受击框")
	_assert_eq(actor.get_node_or_null("StateMachine") is StateMachine, true, "Actor 模板含状态机")
	actor.queue_free()

func _test_visual_entity() -> void:
	var entity: VisualEntity = load("res://scenes/prefabs/visual_entity.tscn").instantiate()
	entity.item_id = &"spirit_grass"
	add_child(entity)
	await get_tree().process_frame
	var sprite := entity.get_node_or_null("Sprite") as Sprite2D
	var item_data: ItemData = ConfigDB.get_item(&"spirit_grass")
	_assert_eq(sprite != null, true, "VisualEntity 含 Sprite")
	if sprite != null and item_data != null:
		_assert_eq(sprite.texture == item_data.icon, true, "VisualEntity 按 item_id 设置图标")
	entity.queue_free()

func _test_interactable_prefab() -> void:
	var interactable: PrefabInteractable = load("res://scenes/prefabs/interactable_base.tscn").instantiate()
	interactable.item_id = &"spirit_grass"
	add_child(interactable)
	await get_tree().process_frame
	var sprite := interactable.get_node_or_null("Sprite") as Sprite2D
	var item_data: ItemData = ConfigDB.get_item(&"spirit_grass")
	_assert_eq(sprite != null, true, "Interactable 模板含 Sprite")
	if sprite != null and item_data != null:
		_assert_eq(sprite.texture == item_data.icon, true, "Interactable 模板按 item_id 设置图标")
	interactable.queue_free()

func _test_item_pickup() -> void:
	_pickup_events = 0
	_pickup_item_id = &""
	_pickup_amount = 0
	SignalBus.item_pickup_requested.connect(_on_item_pickup_requested)

	var fake_player := Node2D.new()
	add_child(fake_player)
	fake_player.add_to_group(GameConstants.GROUP_PLAYER)
	var pickup: ItemPickup = load("res://scenes/items/item_pickup.tscn").instantiate()
	pickup.item_id = &"spirit_grass"
	pickup.amount = 2
	add_child(pickup)
	await get_tree().process_frame
	var icon := pickup.get_node_or_null("ItemIcon") as Sprite2D
	var item_data: ItemData = ConfigDB.get_item(&"spirit_grass")
	_assert_eq(icon != null, true, "ItemPickup 含图标节点")
	if icon != null and item_data != null:
		_assert_eq(icon.texture == item_data.icon, true, "ItemPickup 显示物品图标")

	pickup.body_entered.emit(fake_player)
	await get_tree().process_frame
	_assert_eq(_pickup_events, 1, "抛出拾取请求")
	_assert_eq(_pickup_item_id, &"spirit_grass", "拾取物品 id")
	_assert_eq(_pickup_amount, 2, "拾取数量")
	_assert_eq(is_instance_valid(pickup), false, "拾取后场景节点被移除")

	SignalBus.item_pickup_requested.disconnect(_on_item_pickup_requested)
	fake_player.queue_free()

func _on_item_pickup_requested(item_id: StringName, amount: int) -> void:
	_pickup_events += 1
	_pickup_item_id = item_id
	_pickup_amount = amount

func _finish() -> void:
	if _failed:
		print("PREFABS_TEST_FAILED")
		get_tree().quit(1)
		return
	print("PREFABS_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("PrefabsTest：" + message)
