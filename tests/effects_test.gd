extends Node
## 特效自检：伤害数字请求 → 锚点 ObjectPool 复用 DamageNumber → 淡出后隐藏待复用。
## 运行方式：
## godot --headless --path . res://tests/effects_test.tscn

var _failed: bool = false
var _damage_requests: int = 0
var _last_damage_amount: float = 0.0

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	SignalBus.damage_number_requested.connect(_on_damage_requested)
	var spawner: Node = load("res://scenes/effects/vfx_spawner.tscn").instantiate()
	add_child(spawner)
	await get_tree().process_frame

	# 直接向总线发一个伤害数字请求。
	var anchor := Node2D.new()
	add_child(anchor)
	SignalBus.damage_number_requested.emit(anchor, 7.0)
	await get_tree().process_frame
	_assert_eq(_damage_requests, 1, "伤害数字请求信号")
	_assert_approx(_last_damage_amount, 7.0, "伤害数字请求数值")
	var anchor_pool := anchor.get_node_or_null("DamageNumberPool") as ObjectPool
	_assert_eq(anchor_pool != null, true, "锚点下创建伤害数字对象池")
	if anchor_pool == null:
		_finish()
		return
	_assert_eq(anchor_pool.get_total_count(), 1, "伤害数字池按预热数量创建实例")
	_assert_eq(anchor_pool.get_active_count(), 1, "伤害数字从池中激活")
	var number: DamageNumber = anchor_pool.get_child(0) as DamageNumber
	_assert_eq(number != null, true, "生成的是 DamageNumber")
	if number != null:
		var label := number.get_node_or_null("DamageLabel") as Label
		_assert_eq(label != null, true, "DamageNumber 含 Label")
		if label != null:
			_assert_eq(label.text, "7", "伤害数字显示值")

	# 0 伤害不应生成数字。
	SignalBus.damage_number_requested.emit(anchor, 0.0)
	await get_tree().process_frame
	_assert_eq(anchor_pool.get_active_count(), 1, "0 伤害不会额外取用数字")
	_assert_eq(anchor_pool.get_total_count(), 1, "0 伤害不会扩大对象池")

	# 通过 HurtboxComponent 的完整受击链路触发（有生命组件和预置锚点）。
	var second_anchor := Node2D.new()
	add_child(second_anchor)
	var health := HealthComponent.new()
	health.configure(20.0)
	add_child(health)
	var hurtbox := HurtboxComponent.new()
	hurtbox.health_component = health
	hurtbox.damage_anchor = second_anchor
	add_child(hurtbox)
	await get_tree().process_frame
	hurtbox.receive_hit({"damage": 4.0, "damage_type": GameEnums.DamageType.PHYSICAL, "source_id": &"test"})
	await get_tree().process_frame
	var second_pool := second_anchor.get_node_or_null("DamageNumberPool") as ObjectPool
	_assert_eq(second_pool != null, true, "受击框锚点下创建对象池")
	if second_pool == null:
		_finish()
		return
	_assert_eq(second_pool.get_active_count(), 1, "受击框触发伤害数字")
	var second_number: DamageNumber = second_pool.get_child(0) as DamageNumber
	_assert_eq(second_number != null, true, "受击框生成 DamageNumber")
	if second_number != null:
		var second_label := second_number.get_node_or_null("DamageLabel") as Label
		if second_label != null:
			_assert_eq(second_label.text, "4", "受击框伤害数字显示实际伤害")
	_assert_approx(health.get_health(), 16.0, "受击后生命值")

	# 等待数字淡出；节点不会销毁，而是隐藏并回到对象池等待复用。
	await get_tree().create_timer(1.0).timeout
	_assert_eq(anchor_pool.get_active_count(), 0, "直接请求的数字淡出后归还池")
	_assert_eq(anchor_pool.get_available_count(), 1, "直接请求的数字可被复用")
	_assert_eq(second_pool.get_active_count(), 0, "受击框的数字淡出后归还池")
	if number != null:
		_assert_eq(number.visible, false, "归还后的伤害数字隐藏")

	# 再次请求应从池中复用，而不是新建实例。
	SignalBus.damage_number_requested.emit(anchor, 3.0)
	await get_tree().process_frame
	_assert_eq(anchor_pool.get_total_count(), 1, "复用后对象池总量不增加")
	_assert_eq(anchor_pool.get_active_count(), 1, "复用实例重新激活")
	if number != null:
		var reused_label := number.get_node_or_null("DamageLabel") as Label
		if reused_label != null:
			_assert_eq(reused_label.text, "3", "复用实例显示新伤害数值")
	await get_tree().create_timer(1.0).timeout
	_assert_eq(anchor_pool.get_active_count(), 0, "复用后的数字再次归还池")
	SignalBus.damage_number_requested.disconnect(_on_damage_requested)
	spawner.queue_free()
	anchor.queue_free()
	second_anchor.queue_free()
	await get_tree().process_frame
	_finish()

func _on_damage_requested(anchor: Node2D, amount: float) -> void:
	_damage_requests += 1
	_last_damage_amount = amount
	# 使用一下 anchor，避免“未使用参数”警告。
	if anchor == null:
		pass

func _finish() -> void:
	if _failed:
		print("EFFECTS_TEST_FAILED")
		get_tree().quit(1)
		return
	print("EFFECTS_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx(actual: float, expected: float, label: String, tolerance: float = 0.001) -> void:
	if absf(actual - expected) > tolerance:
		_fail("%s 失败（期望≈%s，实际=%s）" % [label, str(expected), str(actual)])

func _fail(message: String) -> void:
	_failed = true
	push_error("EffectsTest：" + message)
