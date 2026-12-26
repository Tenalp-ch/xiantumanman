extends Node
## 示例敌人集成测试：状态机 + 组件 + 伤害系统 + 玩家受击。
## 使用测试场地 room_test_arena.tscn，等待灵兔发现并攻击玩家，再测试玩家对灵兔的反击。
## 运行方式：
## godot --headless --path . res://tests/enemy_combat_test.tscn

var _failed: bool = false

func _ready() -> void:
	_run_test.call_deferred()

func _run_test() -> void:
	var room: Node = load("res://scenes/world/rooms/room_test_arena.tscn").instantiate()
	add_child(room)
	await get_tree().process_frame

	var player := room.get_node_or_null("YSortRoot/Player") as CharacterBody2D
	var enemy := room.get_node_or_null("YSortRoot/SpiritRabbit") as SpiritRabbitEnemy
	if player == null or enemy == null:
		_fail("测试场地中找不到 Player 或 SpiritRabbit")
		return
	var player_health := player.get_node_or_null("HealthComponent") as HealthComponent
	var enemy_health := enemy.get_node_or_null("HealthComponent") as HealthComponent
	if player_health == null or enemy_health == null:
		_fail("测试角色缺少 HealthComponent")
		return
	_assert_eq(player_health.get_health(), 100.0, "玩家初始生命")
	_assert_approx(enemy_health.get_max_health(), 30.0, "灵兔最大生命来自 EnemyData")
	_assert_approx(enemy_health.get_health(), 30.0, "灵兔初始生命")

	# 等待灵兔发现并攻击玩家（最多 5 秒）。
	var deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline and player_health.get_health() >= 100.0:
		await get_tree().physics_frame
	_assert_approx_bool(player_health.get_health() < 100.0, "灵兔应追逐并攻击到玩家")
	if player_health.get_health() >= 100.0:
		_fail("等待超时：玩家没有受到灵兔伤害（距离=%s，灵兔状态=%s）" % [
			str(player.global_position.distance_to(enemy.global_position)),
			str(enemy.get_node("StateMachine").call("get_current_state_name")),
		])
		room.queue_free()
		await get_tree().process_frame
		_finish()
		return

	# 玩家普通攻击：调用玩家自己的攻击入口（实际游戏中由鼠标左键触发），
	# 让 AttackHitbox 命中灵兔的 Hurtbox 并扣血。
	var enemy_hurtbox := enemy.get_node_or_null("Hurtbox") as HurtboxComponent
	if enemy_hurtbox == null:
		_fail("灵兔缺少 HurtboxComponent")
		return
	var enemy_health_before_attack: float = enemy_health.get_health()
	var attack_started: bool = bool(player.call("try_attack"))
	_assert_eq(attack_started, true, "玩家可以发起普通攻击")
	var attack_deadline: int = Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < attack_deadline and is_equal_approx(enemy_health.get_health(), enemy_health_before_attack):
		await get_tree().physics_frame
	_assert_eq(
		enemy_health.get_health() < enemy_health_before_attack, true,
		"玩家普通攻击命中灵兔"
	)

	# 受击框继续承受测试伤害，检查生命值与死亡状态。
	var enemy_health_before_direct: float = enemy_health.get_health()
	enemy_hurtbox.receive_hit({
		"damage": 5.0,
		"damage_type": GameEnums.DamageType.PHYSICAL,
		"source_id": &"test_player",
	})
	_assert_approx(
		enemy_health.get_health(), maxf(0.0, enemy_health_before_direct - 5.0), "受击框继续扣血"
	)
	enemy_hurtbox.receive_hit({
		"damage": 100.0,
		"damage_type": GameEnums.DamageType.PHYSICAL,
		"source_id": &"test_player",
	})
	_assert_eq(enemy.is_dead(), true, "生命归零后敌人进入死亡状态")
	_assert_eq(enemy_health.is_dead(), true, "敌人生命组件死亡")
	await get_tree().process_frame
	_assert_eq(enemy.visible, false, "死亡后的示例敌人隐藏")

	room.queue_free()
	await get_tree().process_frame
	_finish()

func _finish() -> void:
	if _failed:
		print("ENEMY_COMBAT_TEST_FAILED")
		get_tree().quit(1)
		return
	print("ENEMY_COMBAT_TEST_OK")
	get_tree().quit(0)

func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		_fail("%s 失败（期望=%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx(actual: float, expected: float, label: String, tolerance: float = 0.001) -> void:
	if absf(actual - expected) > tolerance:
		_fail("%s 失败（期望≈%s，实际=%s）" % [label, str(expected), str(actual)])

func _assert_approx_bool(actual: bool, label: String) -> void:
	if not actual:
		_fail(label)

func _fail(message: String) -> void:
	_failed = true
	push_error("EnemyCombatTest：" + message)
