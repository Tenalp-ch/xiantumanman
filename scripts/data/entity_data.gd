class_name EntityData
extends Resource
## 实体基础配置：名称、表现场景、基础数值、阵营、标签、掉落表。
##
## 敌人 / NPC 等内容可以继承它（例如 EnemyData），补充各自独有的字段；
## 运行时状态（当前血量、位置、AI 状态）不放在这里，由组件和系统维护。

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
## 表现场景路径（例如 res://scenes/actors/enemies/enemy_spirit_rabbit.tscn）。
## 用路径而不是直接引用 PackedScene，方便按需加载。
@export var scene_path: String = ""
@export var stats: StatBlock
@export var faction: GameEnums.Faction = GameEnums.Faction.NEUTRAL
## 标签：例如 &"beast"、&"boss"、&"friendly"，供系统按标签查规则。
@export var tags: Array[StringName] = []
## 掉落表 id（对应 DropTable.id）；为空表示不掉落。
@export var drop_table_id: StringName = &""

## 是否带有某个标签。
func has_tag(tag: StringName) -> bool:
	return tags.has(tag)
