class_name DialogueData
extends Resource
## 一段线性对话（按 lines 顺序显示，显示完后可跳到 next_dialogue_id）。
##
## 需要分支选项时可以在后续扩展字段；当前先保证对话流程最简单可用。

@export var id: StringName = &""
@export var speaker_name: String = ""
@export var lines: Array[String] = []
## 显示完最后一句后自动进入的下一段对话 id；为空表示结束。
@export var next_dialogue_id: StringName = &""
