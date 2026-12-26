class_name NpcMentor
extends ActorBase
## 示例 NPC：大能元神。
##
## 当前版本这是一位悬浮在前庭的引路人：
## - 根节点继承 ActorBase，方便后续接入移动 / 状态机；
## - 子节点 Interactable 负责鼠标点击（InteractableBase）；
## - 通过 dialogue_id 自动生成 interaction_id = "dialogue:<dialogue_id>"，
##   GameManager 收到后从 ConfigDB 取出对话并交给 DialogueSystem。
## 本脚本不直接操作对话框或剧情流程。

## 点击后要播放的对话 id（对应 DialogueData.id）。
@export var dialogue_id: StringName = &"mentor_intro"

@onready var _interactable: InteractableBase = %Interactable

func _ready() -> void:
	if _interactable == null:
		push_warning("NpcMentor：找不到子节点 Interactable。")
		return
	if dialogue_id == &"":
		push_warning("NpcMentor：没有配置 dialogue_id。")
		return
	_interactable.interaction_id = StringName(
		GameConstants.INTERACTION_DIALOGUE_PREFIX + String(dialogue_id)
	)
