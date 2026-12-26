extends ActorBase
## 玩家控制器（P0 版本）。
##
## 当前实现：
## - WASD / 方向键移动（输入动作由 SettingsManager 支持改键）；
## - 鼠标左键（attack 动作）发动普通攻击，使用场景里预置的 AttackHitbox
##   与 basic_strike 技能；同一时间只检测一次命中；
## - 受击框 / 生命组件接线；生命归零时停止操作并请求显示失败结算。
## 后续阶段再加入：动画、更多技能、修为 / 属性面板等。

@onready var _health_component: HealthComponent = %HealthComponent
@onready var _hurtbox_component: HurtboxComponent = %Hurtbox
@onready var _damage_anchor: Node2D = %DamageAnchor
@onready var _attack_hitbox: HitboxComponent = %AttackHitbox
@onready var _attack_active_timer: Timer = %AttackActiveTimer
@onready var _attack_cooldown_timer: Timer = %AttackCooldownTimer

## 普通攻击技能（来自 ConfigDB）。
var _attack_skill: SkillData = null
## 伤害结算系统。
var _damage_system: DamageSystem = DamageSystem.new()
## 玩家侧的攻击数值（当前只有基础技能伤害；后续由装备 / 修为系统接入）。
var _attacker_stats: StatBlock = StatBlock.new()
var _dead: bool = false

func _ready() -> void:
	# 把同一角色里的受击框关到生命组件上；场景布局在 .tscn 中配置，这里只做组件之间的接线。
	_hurtbox_component.health_component = _health_component
	_hurtbox_component.damage_anchor = _damage_anchor
	_health_component.died.connect(_on_died)
	_attack_skill = ConfigDB.get_skill(&"basic_strike")
	_attacker_stats.attack = 0.0
	_attacker_stats.crit_chance = 0.0
	_attacker_stats.crit_multiplier = 1.0
	_attack_hitbox.damage_type = GameEnums.DamageType.PHYSICAL
	_attack_hitbox.source_id = &"player"
	_attack_active_timer.timeout.connect(_on_attack_active_timer_timeout)

func _physics_process(_delta: float) -> void:
	if _dead:
		move_in_direction(Vector2.ZERO)
		return
	# Input.get_vector 会自动把方向长度限制为 1，所以斜向移动不会比直线更快。
	# 这里只读取“想往哪走”，真正的位移在 ActorBase.move_in_direction 中通过
	# velocity + move_and_slide() 完成。
	var input_direction: Vector2 = Input.get_vector(
		GameConstants.ACTION_MOVE_LEFT,
		GameConstants.ACTION_MOVE_RIGHT,
		GameConstants.ACTION_MOVE_UP,
		GameConstants.ACTION_MOVE_DOWN
	)
	move_in_direction(input_direction)

## 鼠标左键（attack 动作）触发普通攻击。GUI / 对话 / 暂停菜单会先拦截点击，
## 所以只有真正落到游戏世界的左键才会走到这里。
func _unhandled_input(event: InputEvent) -> void:
	if _dead:
		return
	if not event.is_action_pressed(GameConstants.ACTION_ATTACK):
		return
	if GameManager.get_phase() != GameEnums.GamePhase.PLAYING:
		return
	try_attack()

## 尝试发动一次普通攻击；冷却中、死亡或技能配置缺失时返回 false。
## 返回 true 表示这次攻击已经启动（攻击框开启、冷却开始）。
func try_attack() -> bool:
	if _dead or _attack_skill == null:
		return false
	if _attack_cooldown_timer.time_left > 0.0:
		return false
	var defender_stats := StatBlock.new()
	var result: Dictionary = _damage_system.resolve_damage(
		_attacker_stats, defender_stats, _attack_skill
	)
	_attack_hitbox.damage = float(result["final_damage"])
	_attack_hitbox.damage_type = _attack_skill.damage_type
	_attack_hitbox.source_id = &"player"
	_attack_cooldown_timer.start(maxf(_attack_skill.cooldown, 0.1))
	_attack_active_timer.start()
	_attack_hitbox.start_hit()
	return true

func _on_attack_active_timer_timeout() -> void:
	_attack_hitbox.stop_hit()

## 玩家生命归零：停止移动 / 攻击，并通过结算弹窗提示。
func _on_died() -> void:
	_dead = true
	_attack_hitbox.stop_hit()
	move_in_direction(Vector2.ZERO)
	SignalBus.result_requested.emit("试炼失败", "你被灵兔击败，请返回主菜单重新开始。")
