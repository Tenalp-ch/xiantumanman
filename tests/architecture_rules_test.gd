extends Node
## 规则层自检：状态机、弹窗基类、组件、对象池。
## 运行方式：
## godot --headless --path . res://tests/architecture_rules_test.tscn

class TestState extends StateBase:
	var enter_count: int = 0
	var exit_count: int = 0
	var update_count: int = 0

	func enter(_previous_state: StateBase) -> void:
		enter_count += 1

	func exit() -> void:
		exit_count += 1

	func update(_delta: float) -> void:
		update_count += 1

var _failed: bool = false

var _state_changes: Array = []
var _popup_opened_count: int = 0
var _popup_closed_count: int = 0
var _popup_close_requests: int = 0

var _health_damaged_events: int = 0
var _health_healed_events: int = 0
var _health_death_events: int = 0
var _hit_landed_count: int = 0
var _hurt_hit_count: int = 0
var _hurt_damage_events: int = 0

var _interact_target_changes: int = 0
var _interact_signals: int = 0
var _pickup_requests: int = 0
var _pickup_last_amount: int = 0
var _pool_acquired: int = 0
var _pool_released: int = 0

func _ready() -> void:
	_run_all.call_deferred()

func _run_all() -> void:
	await _test_state_machine()
	await _test_popup_base()
	_test_health_component()
	_test_hitbox_hurtbox()
	_test_interaction_component()
	await _test_pickup_component()
	_test_object_pool()
	_finish()

func _test_state_machine() -> void:
	_state_changes.clear()
	var machine := StateMachine.new()
	add_child(machine)
	var state_a := TestState.new()
	state_a.state_name = &"a"
	var state_b := TestState.new()
	state_b.state_name = &"b"
	machine.add_child(state_a)
	machine.add_child(state_b)
	var actor := Node.new()
	add_child(actor)
	machine.state_changed.connect(_on_state_changed)
	machine.initialize(actor, &"a")
	_assert_eq(machine.get_current_state_name(), &"a", "状态机初始状态")
	_assert_eq(machine.get_owner_actor() == actor, true, "状态机绑定角色")
	_assert_eq(machine.is_active(), true, "状态机已激活")
	_assert_eq(state_a.enter_count, 1, "初始状态 enter 调用")
	_assert_eq(_state_changes.size(), 1, "初始切换信号")
	if _state_changes.size() == 1:
		_assert_eq(_state_changes[0], [&"", &"a"], "初始切换来源与目标")

	_assert_eq(machine.change_state(&"b"), true, "切换到 b 状态")
	_assert_eq(state_a.exit_count, 1, "离开 a 状态")
	_assert_eq(state_b.enter_count, 1, "进入 b 状态")
	_assert_eq(machine.get_current_state_name(), &"b", "当前状态名 b")
	_assert_eq(_state_changes.size(), 2, "切换信号次数")
	_assert_eq(machine.change_state(&"b"), false, "切换到相同状态返回 false")
	_assert_eq(machine.change_state(&"missing"), false, "切换到不存在状态返回 false")

	await get_tree().process_frame
	await get_tree().process_frame
	_assert_eq(state_b.update_count > 0, true, "状态机转发 update")

	machine.queue_free()
	actor.queue_free()

func _test_popup_base() -> void:
	var popup := PopupBase.new()
	add_child(popup)
	await get_tree().process_frame
	_assert_eq(popup.is_open(), false, "弹窗默认关闭")
	popup.opened.connect(_on_popup_opened)
	popup.closed.connect(_on_popup_closed)
	popup.close_requested.connect(_on_popup_close_requested)
	popup.open_popup()
	_assert_eq(popup.is_open(), true, "open_popup 打开")
	_assert_eq(_popup_opened_count, 1, "opened 信号")
	popup.open_popup()
	_assert_eq(_popup_opened_count, 1, "重复打开不重复发信号")
	popup.request_close()
	_assert_eq(_popup_close_requests, 1, "request_close 信号")
	_assert_eq(popup.is_open(), true, "request_close 不自行关闭")
	popup.close_popup()
	_assert_eq(popup.is_open(), false, "close_popup 关闭")
	_assert_eq(_popup_closed_count, 1, "closed 信号")
	popup.queue_free()

func _test_health_component() -> void:
	_health_damaged_events = 0
	_health_healed_events = 0
	_health_death_events = 0
	var health := HealthComponent.new()
	health.configure(20.0)
	add_child(health)
	health.damaged.connect(_on_health_damaged)
	health.healed.connect(_on_health_healed)
	health.died.connect(_on_health_died)
	_assert_eq(health.get_health(), 20.0, "生命组件初始血量")
	_assert_eq(health.get_health_ratio(), 1.0, "生命组件初始比例")
	_assert_eq(health.apply_damage(5.0), 5.0, "扣血返回实际值")
	_assert_eq(health.get_health(), 15.0, "扣血后血量")
	_assert_eq(_health_damaged_events, 1, "damaged 信号")
	_assert_eq(health.apply_damage(99.0), 15.0, "过量伤害只扣剩余血量")
	_assert_eq(health.is_dead(), true, "生命归零后死亡")
	_assert_eq(_health_death_events, 1, "died 信号只发一次")
	_assert_eq(health.apply_damage(1.0), 0.0, "死亡后不再扣血")
	_assert_eq(_health_death_events, 1, "死亡后 died 不再发")
	_assert_eq(health.heal(5.0), 0.0, "死亡后不能治疗")
	health.queue_free()

	var healing := HealthComponent.new()
	healing.configure(20.0, 10.0)
	add_child(healing)
	healing.healed.connect(_on_health_healed)
	_assert_eq(healing.get_health(), 10.0, "可配置当前血量")
	_assert_eq(healing.heal(5.0), 5.0, "治疗返回实际值")
	_assert_eq(healing.get_health(), 15.0, "治疗后血量")
	_assert_eq(healing.heal(100.0), 5.0, "治疗不超过最大值")
	_assert_eq(healing.get_health(), 20.0, "治疗封顶")
	_assert_eq(_health_healed_events, 2, "healed 信号次数")
	healing.queue_free()

func _test_hitbox_hurtbox() -> void:
	_hit_landed_count = 0
	_hurt_hit_count = 0
	_hurt_damage_events = 0
	var health := HealthComponent.new()
	health.configure(20.0)
	add_child(health)

	var hurtbox := HurtboxComponent.new()
	hurtbox.health_component = health
	add_child(hurtbox)
	hurtbox.hit_received.connect(_on_hurtbox_hit)
	hurtbox.damage_applied.connect(_on_hurtbox_damage)

	var hitbox := HitboxComponent.new()
	hitbox.damage = 5.0
	hitbox.damage_type = GameEnums.DamageType.PHYSICAL
	hitbox.source_id = &"test_attacker"
	add_child(hitbox)
	hitbox.hit_landed.connect(_on_hit_landed)

	hitbox.start_hit()
	_assert_eq(hitbox.try_hit(hurtbox), true, "一次攻击命中受击框")
	_assert_eq(health.get_health(), 15.0, "命中后扣血")
	_assert_eq(_hit_landed_count, 1, "hit_landed 信号")
	_assert_eq(_hurt_hit_count, 1, "hit_received 信号")
	_assert_eq(_hurt_damage_events, 1, "damage_applied 信号")
	_assert_eq(hitbox.try_hit(hurtbox), false, "同一轮攻击不重复命中")
	_assert_eq(health.get_health(), 15.0, "重复命中不扣血")
	hitbox.reset_hit_targets()
	_assert_eq(hitbox.try_hit(hurtbox), true, "重置后可再次命中")
	_assert_eq(health.get_health(), 10.0, "再次命中扣血")
	hitbox.stop_hit()
	_assert_eq(hitbox.try_hit(hurtbox), false, "停止攻击后不能命中")

	hitbox.queue_free()
	hurtbox.queue_free()
	health.queue_free()

func _test_interaction_component() -> void:
	_interact_target_changes = 0
	_interact_signals = 0
	SignalBus.interact_requested.connect(_on_interact_requested_signal)

	var interactable := InteractableBase.new()
	interactable.interaction_id = GameConstants.INTERACTION_MEDITATE
	add_child(interactable)
	var component := InteractionComponent.new()
	add_child(component)
	component.target_changed.connect(_on_interaction_target_changed)
	await get_tree().process_frame

	component.area_entered.emit(interactable)
	_assert_eq(component.get_current_target() == interactable, true, "检测到交互目标")
	_assert_eq(_interact_target_changes, 1, "target_changed 信号")
	_assert_eq(component.trigger_interact(), true, "触发交互成功")
	_assert_eq(_interact_signals, 1, "交互请求信号")
	component.area_exited.emit(interactable)
	_assert_eq(component.get_current_target() == null, true, "离开后没有目标")
	_assert_eq(_interact_target_changes, 2, "目标清空信号")
	_assert_eq(component.trigger_interact(), false, "没有目标时触发失败")

	SignalBus.interact_requested.disconnect(_on_interact_requested_signal)
	component.queue_free()
	interactable.queue_free()

func _test_pickup_component() -> void:
	_pickup_requests = 0
	_pickup_last_amount = 0
	var player := Node2D.new()
	add_child(player)
	player.add_to_group(GameConstants.GROUP_PLAYER)

	var pickup := PickupComponent.new()
	pickup.item_id = &"spirit_grass_seed"
	pickup.amount = 2
	add_child(pickup)
	pickup.pickup_requested.connect(_on_pickup_requested)
	await get_tree().process_frame

	pickup.body_entered.emit(player)
	_assert_eq(_pickup_requests, 1, "玩家进入后发出拾取请求")
	_assert_eq(_pickup_last_amount, 2, "拾取数量")
	pickup.body_entered.emit(player)
	_assert_eq(_pickup_requests, 1, "one_shot 不重复触发")

	pickup.queue_free()
	player.queue_free()
	await get_tree().process_frame

func _test_object_pool() -> void:
	_pool_acquired = 0
	_pool_released = 0
	var packed := PackedScene.new()
	var probe := Node2D.new()
	probe.name = "Probe"
	var pack_error: int = packed.pack(probe)
	probe.free()
	_assert_eq(pack_error == OK, true, "测试用 PackedScene 创建成功")

	var pool := ObjectPool.new()
	add_child(pool)
	pool.instance_acquired.connect(_on_pool_acquired)
	pool.instance_released.connect(_on_pool_released)
	pool.setup(packed, 1)
	_assert_eq(pool.get_total_count(), 1, "预热 1 个实例")
	_assert_eq(pool.get_available_count(), 1, "预热实例空闲")
	var first: Node = pool.acquire()
	_assert_eq(pool.get_active_count(), 1, "acquire 后激活数量")
	_assert_eq(_pool_acquired, 1, "acquire 信号")
	_assert_eq((first as Node2D).visible, true, "acquire 后显示")
	var second: Node = pool.acquire()
	_assert_eq(pool.get_total_count(), 2, "空闲用完后自动创建")
	_assert_eq(_pool_acquired, 2, "第二次 acquire 信号")
	pool.release(first)
	_assert_eq(pool.get_active_count(), 1, "release 后激活数量")
	_assert_eq(pool.get_available_count(), 1, "release 后空闲数量")
	_assert_eq(_pool_released, 1, "release 信号")
	_assert_eq((first as Node2D).visible, false, "release 后隐藏")
	var reused: Node = pool.acquire()
	_assert_eq(reused == first, true, "优先复用已释放实例")
	_assert_eq(second != first, true, "新实例与旧实例不同")
	pool.release(second)
	pool.release(reused)
	_assert_eq(pool.get_active_count(), 0, "全部归还后没有激活实例")
	pool.queue_free()

func _on_state_changed(from_state: StringName, to_state: StringName) -> void:
	_state_changes.append([from_state, to_state])

func _on_popup_opened() -> void:
	_popup_opened_count += 1

func _on_popup_closed() -> void:
	_popup_closed_count += 1

func _on_popup_close_requested() -> void:
	_popup_close_requests += 1

func _on_health_damaged(_amount: float) -> void:
	_health_damaged_events += 1

func _on_health_healed(_amount: float) -> void:
	_health_healed_events += 1

func _on_health_died() -> void:
	_health_death_events += 1

func _on_hit_landed(_hurtbox: HurtboxComponent, _info: Dictionary) -> void:
	_hit_landed_count += 1

func _on_hurtbox_hit(_info: Dictionary) -> void:
	_hurt_hit_count += 1

func _on_hurtbox_damage(_actual: float, _info: Dictionary) -> void:
	_hurt_damage_events += 1

func _on_interaction_target_changed(_target: InteractableBase) -> void:
	_interact_target_changes += 1

func _on_interact_requested_signal(_interaction_id: StringName) -> void:
	_interact_signals += 1

func _on_pickup_requested(_item_id: StringName, amount: int) -> void:
	_pickup_requests += 1
	_pickup_last_amount = amount

func _on_pool_acquired(_instance: Node) -> void:
	_pool_acquired += 1

func _on_pool_released(_instance: Node) -> void:
	_pool_released += 1

func _finish() -> void:
	if _failed:
		print("ARCHITECTURE_RULES_TEST_FAILED")
		get_tree().quit(1)
		return
	print("ARCHITECTURE_RULES_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_failed = true
		push_error("ArchitectureRulesTest：%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])
