class_name GameEnums
extends RefCounted
## 跨系统共享的枚举定义。
##
## 只放“多个模块都要用到、且含义固定”的枚举；某个模块内部使用的枚举请放回该模块自己的脚本。

## 游戏流程阶段（由 GameManager 维护并广播）。
## BOOT      启动页
## MENU      主菜单
## LOADING   正在加载 / 切换场景
## PLAYING   游戏进行中
## PAUSED    暂停（后续阶段启用）
## RESULT    结算（后续阶段启用）
enum GamePhase {
	BOOT,
	MENU,
	LOADING,
	PLAYING,
	PAUSED,
	RESULT,
}

## 一天中的昼夜阶段（由十二时辰分段推导）。
## DAWN  黎明（卯时）
## DAY   白昼（辰、巳、午、未、申时）
## DUSK  黄昏（酉时）
## NIGHT 夜晚（戌、亥、子、丑、寅时）
enum DayPhase {
	DAWN,
	DAY,
	DUSK,
	NIGHT,
}

## 物品类别（用于背包界面显示与种子选择等）。
## SEED      种子（点击可切换为当前播种种子）
## MATERIAL  材料（灵草等，可炼丹或出售）
## PILL      丹药
## TOOL      工具
enum ItemCategory {
	SEED,
	MATERIAL,
	PILL,
	TOOL,
}

## 灵田照料模式（由 HUD 的照料面板切换，GameManager 处理点击时使用）。
## NORMAL     常规：空地播种、成熟作物收获
## WATER      浇水：每株作物一次，额外获得生长进度
## FERTILIZE  施肥：每株作物一次，消耗灵肥并提升品质
enum FarmCareMode {
	NORMAL,
	WATER,
	FERTILIZE,
}

## 作物品质等级（由照料程度推导，当前为 0~2；3 预留给后续更多照料手段）。
## 品质会提高收获数量；后续炼丹 / 出售接入后可继续作为灵材品质使用。
enum CropQuality {
	COMMON,
	FINE,
	SUPERIOR,
	EXQUISITE,
}

## 阵营（用于判断谁是敌人、谁是友方）。
enum Faction {
	PLAYER,
	ENEMY,
	NPC,
	NEUTRAL,
}

## 伤害类型。
## PHYSICAL 物理伤害；SPIRIT 灵力伤害；TRUE 真实伤害（无视防御）。
enum DamageType {
	PHYSICAL,
	SPIRIT,
	TRUE,
}

## 持续时间效果的类型。
## BUFF 增益；DEBUFF 减益；DAMAGE_OVER_TIME 持续伤害；HEAL_OVER_TIME 持续治疗。
enum EffectType {
	BUFF,
	DEBUFF,
	DAMAGE_OVER_TIME,
	HEAL_OVER_TIME,
}

## 技能的作用目标。
enum SkillTarget {
	ENEMY,
	SELF,
	AREA,
}

## 任务目标的类型（用于将来按不同目标接入进度）。
enum QuestObjectiveType {
	COLLECT_ITEM,
	TALK_TO,
	REACH_LOCATION,
	DEFEAT_ENEMY,
}

## 任务状态。
enum QuestStatus {
	NOT_STARTED,
	ACTIVE,
	COMPLETED,
	FAILED,
}
