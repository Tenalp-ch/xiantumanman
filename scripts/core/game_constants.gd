class_name GameConstants
extends RefCounted
## 全局常量唯一真源（不实例化，只作为“字典”使用）。
##
## 这里只放“不会变化”的配置：场景路径、输入动作名、物理层编号、z_index 约定、CanvasLayer 层级。
## 运行时可变的数据（背包、任务进度、时间等）不要放这里，放到对应系统或 SaveData 中。
##
## 重要约定：
## - z_index 与 CanvasLayer 层级在 .tscn 场景里填写，本文件的常量只作为对照。
## - 禁止在代码里运行时修改 z_index（SKILL 硬性规则）。

# ============================================================
# 场景路径
# ============================================================
const SCENE_BOOT: String = "res://scenes/boot/boot.tscn"              # 启动页（项目主场景）
const SCENE_MAIN_MENU: String = "res://scenes/menu/main_menu.tscn"    # 主菜单
const SCENE_SETTINGS: String = "res://scenes/menu/settings_screen.tscn"  # 设置界面
const SCENE_CREDITS: String = "res://scenes/menu/credits.tscn"        # 制作名单
const SCENE_GAME_MAIN: String = "res://scenes/game/game_main.tscn"    # 游戏主场景

# ============================================================
# 输入动作（必须与 project.godot 的 [input] 中定义一致）
# ============================================================
const ACTION_MOVE_LEFT: StringName = &"move_left"
const ACTION_MOVE_RIGHT: StringName = &"move_right"
const ACTION_MOVE_UP: StringName = &"move_up"
const ACTION_MOVE_DOWN: StringName = &"move_down"
const ACTION_INTERACT: StringName = &"interact"    # 交互键：E
const ACTION_ATTACK: StringName = &"attack"        # 攻击键：鼠标左键
const ACTION_PAUSE: StringName = &"pause"          # 暂停键：Esc

## 全部游戏输入动作（冲突检测用，含不可改键的 attack）。
const ALL_INPUT_ACTIONS: Array[StringName] = [
	ACTION_MOVE_LEFT, ACTION_MOVE_RIGHT, ACTION_MOVE_UP, ACTION_MOVE_DOWN,
	ACTION_INTERACT, ACTION_ATTACK, ACTION_PAUSE,
]
## 允许在设置界面改绑的动作（移动、交互、暂停）；攻击保持鼠标左键。
const REBINDABLE_INPUT_ACTIONS: Array[StringName] = [
	ACTION_MOVE_UP, ACTION_MOVE_DOWN, ACTION_MOVE_LEFT, ACTION_MOVE_RIGHT,
	ACTION_INTERACT, ACTION_PAUSE,
]

# ============================================================
# 可交互物 ID（InteractableBase 通过 SignalBus.interact_requested 发出）
# ============================================================
const INTERACTION_MEDITATE: StringName = &"meditate"   # 洞天内打坐 / 休息，快进 6 个时辰
## 对话类交互的 id 前缀：interaction_id = "dialogue:<dialogue_id>" 时会开始对应对话。
const INTERACTION_DIALOGUE_PREFIX: String = "dialogue:"
## 房间传送类交互的前缀：interaction_id = "room:<room_id>" 时会请求切换房间。
const INTERACTION_ROOM_PREFIX: String = "room:"

## 成就 id（示例目标：后续接入 Steam 时可在 Steamworks 后台建同名成就）。
const ACHIEVEMENT_FIRST_PLANT: StringName = &"first_plant"
const ACHIEVEMENT_FIRST_HARVEST: StringName = &"first_harvest"
const ACHIEVEMENT_FIRST_DIALOGUE: StringName = &"first_dialogue"

## 灵肥物品 id（灵田施肥消耗；新游戏模板会发放初始数量）。
const ITEM_SPIRIT_FERTILIZER: StringName = &"spirit_fertilizer"

## 作物品质名称（下标与 GameEnums.CropQuality 一致，中文为 UI 翻译源文本）。
const CROP_QUALITY_NAMES: Array[String] = ["凡品", "良品", "上品", "极品"]

## 灵田照料反馈的动作类型（由 GameManager 发出，FarmCarePanel 显示为文字）。
const FARM_FEEDBACK_PLANTED: StringName = &"planted"
const FARM_FEEDBACK_NO_SEED: StringName = &"no_seed"
const FARM_FEEDBACK_GROWING: StringName = &"growing"
const FARM_FEEDBACK_HARVESTED: StringName = &"harvested"
const FARM_FEEDBACK_WATERED: StringName = &"watered"
const FARM_FEEDBACK_WATER_ALREADY: StringName = &"water_already"
const FARM_FEEDBACK_FERTILIZED: StringName = &"fertilized"
const FARM_FEEDBACK_FERTILIZE_ALREADY: StringName = &"fertilize_already"
const FARM_FEEDBACK_NO_FERTILIZER: StringName = &"no_fertilizer"
const FARM_FEEDBACK_CARE_EMPTY: StringName = &"care_empty"

## 把品质数值安全映射为中文名称；界面再用 Localization.t() 翻译。
static func get_crop_quality_name(quality: int) -> String:
	if CROP_QUALITY_NAMES.is_empty():
		return ""
	return CROP_QUALITY_NAMES[clampi(quality, 0, CROP_QUALITY_NAMES.size() - 1)]

# ============================================================
# 物理层（2D Physics Layers）
# 位值：第 1 层 = 1、第 2 层 = 2、第 3 层 = 4……以此类推。
# .tscn 里填写的是这些十进制数值；project.godot 里的图层名与此对应。
# ============================================================
const PHYS_LAYER_WORLD: int = 1 << 0            # 1    世界 / 障碍
const PHYS_LAYER_PLAYER: int = 1 << 1           # 2    玩家
const PHYS_LAYER_ENEMY: int = 1 << 2            # 4    敌人
const PHYS_LAYER_NPC: int = 1 << 3              # 8    NPC
const PHYS_LAYER_PLAYER_ATTACK: int = 1 << 4    # 16   玩家攻击判定
const PHYS_LAYER_ENEMY_ATTACK: int = 1 << 5     # 32   敌人攻击判定
const PHYS_LAYER_INTERACTABLE: int = 1 << 6     # 64   可交互物
const PHYS_LAYER_PICKUP: int = 1 << 7           # 128  拾取物
const PHYS_LAYER_TRIGGER: int = 1 << 8          # 256  触发区

# 玩家只与世界 / 障碍发生实体碰撞（P0 测试房间使用）。
const PHYS_MASK_PLAYER: int = PHYS_LAYER_WORLD

# ============================================================
# z_index 固定区间（对应《架构设计》第 7.4 节）
# 角色层必须为 0，并且放在 YSortRoot 下，由 y_sort_enabled 负责前后遮挡。
# ============================================================
class ZLayer:
	const BACKGROUND: int = -100       # 背景、远景（-100 ~ -91）
	const TILE_GROUND: int = -90       # 地面瓦片（-90 ~ -81）
	const TILE_DECAL: int = -80        # 地面装饰（-80 ~ -71）
	const LOW_OBJECT: int = -70        # 贴地物件、阴影（-70 ~ -61）
	const ACTOR: int = 0               # 角色：必须为 0，放在 YSortRoot 内
	const PROJECTILE: int = 10         # 投射物（10 ~ 19）
	const EFFECT: int = 20             # 特效、伤害数字（20 ~ 29）
	const TILE_OVERHEAD: int = 30      # 头顶瓦片（30 ~ 39）
	const WORLD_UI: int = 40           # 场景内血条等（40 ~ 49）

# ============================================================
# CanvasLayer 层级（屏幕空间 UI）
# ============================================================
class CanvasLayerIndex:
	const HUD: int = 10                # 常驻 HUD
	const POPUP: int = 20              # 弹窗（暂停、结算等）
	const TRANSITION: int = 30         # 加载页 / 转场
	const DEBUG: int = 100             # 调试界面

# ============================================================
# 常用分组名（统一登记，避免各处手写字符串出错）
# ============================================================
const GROUP_PLAYER: StringName = &"player"
const GROUP_INTERACTABLE: StringName = &"interactable"
const GROUP_ENEMY: StringName = &"enemy"
const GROUP_NPC: StringName = &"npc"
const GROUP_PICKUP: StringName = &"pickup"
