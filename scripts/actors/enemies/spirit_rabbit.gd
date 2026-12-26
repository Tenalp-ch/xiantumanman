class_name SpiritRabbitEnemy
extends ActorBase
## 示例敌人：灵兔。
##
## 这是一个“最小可运行”的敌人样例，用来演示架构中的多个模块如何协作：
## - ActorBase：统一用 velocity + move_and_slide() 移动；
## - StateMachine / StateBase：Idle → Chase → Attack 三个状态；
## - StatSystem：从 EnemyData.stats 计算移动速度与最大生命值；
## - HealthComponent / HurtboxComponent：被玩家攻击时扣血（当前没有玩家攻击，但可以被测试 / 后续技能命中）；
## - HitboxComponent：进入攻击状态时启动，命中玩家的受击框；
## - DamageSystem：根据 basic_strike 与自身攻击力计算每次攻击的最终伤害。
##
## 它不直接加入当前洞天房间，而是放在测试用房间 / 后续战斗房间中使用。

## 读取的敌人配置 id。
@export var enemy_id: StringName = &"spirit_rabbit"
## 发现目标与攻击距离；_ready 时会从 EnemyData 覆盖默认值。
@export var detect_range: float = 180.0
@export var attack_range: float = 22.0
## 一次攻击动作持续的时间（秒）。
@export var attack_duration: float = 0.6

# ---------- 状态：空闲 ----------
class IdleState extends StateBase:
	func physics_update(_delta: float) -> void:
		var enemy := get_actor() as SpiritRabbitEnemy
		if enemy == null or enemy.is_dead():
			return
		if enemy.has_target_in_detect_range():
			request_transition(&"chase")

# ---------- 状态：追击 ----------
class ChaseState extends StateBase:
	func physics_update(_delta: float) -> void:
		var enemy := get_actor() as SpiritRabbitEnemy
		if enemy == null or enemy.is_dead():
			return
		var target: Node2D = enemy.get_target()
		if target == null:
			request_transition(&"idle")
			return
		var distance: float = enemy.global_position.distance_to(target.global_position)
		# 目标跑得太远就放弃追击。
		if distance > enemy.detect_range * 1.5:
			request_transition(&"idle")
			return
		if distance <= enemy.attack_range:
			request_transition(&"attack")
			return
		var direction: Vector2 = (target.global_position - enemy.global_position).normalized()
		enemy.move_in_direction(direction)

# ---------- 状态：攻击 ----------
class AttackState extends StateBase:
	var _remaining: float = 0.0

	func enter(_previous_state: StateBase) -> void:
		var enemy := get_actor() as SpiritRabbitEnemy
		if enemy == null:
			return
		_remaining = enemy.attack_duration
		enemy.perform_attack()

	func exit() -> void:
		var enemy := get_actor() as SpiritRabbitEnemy
		if enemy != null:
			enemy.stop_attack()

	func physics_update(delta: float) -> void:
		_remaining -= delta
		if _remaining <= 0.0:
			request_transition(&"chase")

@onready var _state_machine: StateMachine = %StateMachine
@onready var _health: HealthComponent = %HealthComponent
@onready var _hurtbox: HurtboxComponent = %Hurtbox
@onready var _attack_hitbox: HitboxComponent = %AttackHitbox
@onready var _damage_anchor: Node2D = %DamageAnchor

## 数值系统：以 EnemyData.stats 为基础计算最终数值。
var _stat_system: StatSystem = StatSystem.new()
## 伤害系统：计算攻击时的最终伤害。
var _damage_system: DamageSystem = DamageSystem.new()
var _enemy_data: EnemyData = null
var _attack_skill: SkillData = null
var _is_dead: bool = false

func _ready() -> void:
	_enemy_data = ConfigDB.get_enemy(enemy_id)
	if _enemy_data != null:
		if _enemy_data.stats != null:
			_stat_system.set_base_stats(_enemy_data.stats)
		detect_range = _enemy_data.detect_range
		attack_range = _enemy_data.attack_range
		if not _enemy_data.skill_ids.is_empty():
			_attack_skill = ConfigDB.get_skill(_enemy_data.skill_ids[0])
	else:
		push_warning("SpiritRabbitEnemy：找不到敌人配置 %s，使用默认数值。" % enemy_id)
	move_speed = _stat_system.get_stat(&"move_speed")
	_health.configure(_stat_system.get_stat(&"max_health"))
	_hurtbox.health_component = _health
	_hurtbox.damage_anchor = _damage_anchor
	_health.died.connect(_on_died)

	_register_state(IdleState.new(), &"idle", "IdleState")
	_register_state(ChaseState.new(), &"chase", "ChaseState")
	_register_state(AttackState.new(), &"attack", "AttackState")
	_state_machine.initialize(self, &"idle")

## 当前是否已经死亡（状态机会停止，不再移动 / 攻击）。
func is_dead() -> bool:
	return _is_dead or (_health != null and _health.is_dead())

## 当前玩家目标（通过 player 分组查找；没有玩家时返回 null）。
func get_target() -> Node2D:
	return get_tree().get_first_node_in_group(GameConstants.GROUP_PLAYER) as Node2D

## 目标是否进入了发现距离。
func has_target_in_detect_range() -> bool:
	var target: Node2D = get_target()
	if target == null:
		return false
	return global_position.distance_to(target.global_position) <= detect_range

## 执行一次攻击：计算最终伤害并启动攻击框。由 AttackState 在进入时调用。
func perform_attack() -> void:
	if is_dead() or _attack_skill == null:
		return
	# 目前玩家还没有数值系统，先用一个默认的防御者数值（防御 0）来计算。
	var defender_stats: StatBlock = StatBlock.new()
	var result: Dictionary = _damage_system.resolve_damage(
		_stat_system.get_final_stats(),
		defender_stats,
		_attack_skill
	)
	_attack_hitbox.damage = float(result["final_damage"])
	_attack_hitbox.damage_type = _attack_skill.damage_type
	_attack_hitbox.source_id = enemy_id
	_attack_hitbox.start_hit()

## 结束当前攻击：由 AttackState 离开时调用。
func stop_attack() -> void:
	_attack_hitbox.stop_hit()

## 注册一个由代码创建的状态节点，并挂到状态机下面。
func _register_state(state: StateBase, state_id: StringName, node_name: String) -> void:
	state.state_name = state_id
	state.name = node_name
	_state_machine.add_child(state)

func _on_died() -> void:
	_is_dead = true
	# 死亡后停止所有状态更新与攻击。
	_state_machine.set_process(false)
	_state_machine.set_physics_process(false)
	_state_machine.set_process_unhandled_input(false)
	stop_attack()
	velocity = Vector2.ZERO
	# 示例敌人没有专门的死亡动画：隐藏并关闭受击检测，避免玩家继续攻击残影。
	visible = false
	_hurtbox.set_deferred("monitorable", false)
