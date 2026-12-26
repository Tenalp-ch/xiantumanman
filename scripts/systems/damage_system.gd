class_name DamageSystem
extends RefCounted
## 伤害 / 治疗结算系统（纯逻辑，不直接操作场景节点）。
##
## 伤害公式（由本系统统一计算）：
##   raw = skill.damage + 攻击者攻击力 × skill.attack_scale
##   物理 / 灵力伤害：raw × 100 / (100 + 目标防御)
##   真实伤害：无视防御，直接取 raw
##   最后按暴击率与暴击倍率处理；正的原始伤害至少造成 1 点最终伤害
##
## 本系统不修改 HealthComponent；调用方拿到 final_damage 后再交给受击框 / 生命组件。
## 结算结果通过自己的信号发出，GameManager 后续可把它接到 SignalBus 或 HUD。

## 一次伤害计算完成。
signal damage_resolved(result: Dictionary)
## 一次治疗数值结算完成。
signal heal_resolved(amount: float)

## 计算一次伤害，返回结果字典（不发出 damage_resolved）。
## 结果字段：
##   skill_id、damage_type、base_damage、attack_contribution、raw_damage、
##   defense_mitigation、critical、final_damage
func calculate_damage(
	attacker_stats: StatBlock,
	defender_stats: StatBlock,
	skill: SkillData,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if skill == null:
		push_warning("DamageSystem：skill 为空，返回 0 伤害。")
		return {
			"skill_id": &"",
			"damage_type": GameEnums.DamageType.PHYSICAL,
			"base_damage": 0.0,
			"attack_contribution": 0.0,
			"raw_damage": 0.0,
			"defense_mitigation": 1.0,
			"critical": false,
			"final_damage": 0.0,
		}

	var attacker: StatBlock = attacker_stats if attacker_stats != null else StatBlock.new()
	var defender: StatBlock = defender_stats if defender_stats != null else StatBlock.new()
	var attack_contribution: float = attacker.attack * skill.attack_scale
	var raw_damage: float = maxf(0.0, skill.damage + attack_contribution)

	# 物理 / 灵力伤害按“100 / (100 + 防御)”递减；真实伤害无视防御。
	var defense_mitigation: float = 1.0
	if skill.damage_type != GameEnums.DamageType.TRUE:
		defense_mitigation = 100.0 / (100.0 + maxf(0.0, defender.defense))
	var final_damage: float = raw_damage * defense_mitigation

	# 暴击。为了测试和可复现，rng 可以传固定种子；不传则使用全局随机数。
	var critical: bool = false
	if raw_damage > 0.0 and attacker.crit_chance > 0.0:
		var roll: float = rng.randf() if rng != null else randf()
		if roll < attacker.crit_chance:
			critical = true
			final_damage *= maxf(0.0, attacker.crit_multiplier)
	if raw_damage > 0.0:
		final_damage = maxf(1.0, final_damage)
	else:
		final_damage = 0.0

	return {
		"skill_id": skill.id,
		"damage_type": skill.damage_type,
		"base_damage": skill.damage,
		"attack_contribution": attack_contribution,
		"raw_damage": raw_damage,
		"defense_mitigation": defense_mitigation,
		"critical": critical,
		"final_damage": final_damage,
	}

## 计算一次伤害并广播 damage_resolved；返回值与 calculate_damage 相同。
func resolve_damage(
	attacker_stats: StatBlock,
	defender_stats: StatBlock,
	skill: SkillData,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var result: Dictionary = calculate_damage(attacker_stats, defender_stats, skill, rng)
	damage_resolved.emit(result)
	return result

## 治疗结算：负值按 0 处理，并广播 heal_resolved；返回实际可用治疗量。
func resolve_heal(amount: float) -> float:
	var safe_amount: float = maxf(0.0, amount)
	heal_resolved.emit(safe_amount)
	return safe_amount
