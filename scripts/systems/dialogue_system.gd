class_name DialogueSystem
extends RefCounted
## 对话系统（纯逻辑）：按行推进一段对话，可自动接续 next_dialogue_id 指向的下一段。
##
## 使用方式：
## - set_dialogue_lookup(func(id): return ConfigDB.get_dialogue(id)) 设置后续对话查询；
## - start_dialogue(data) 开始显示第一句；
## - 每次玩家继续（点击 / 空格）调用 advance()：
##     还有下一句 → 进入下一句；
##     已经到最后一句 → 发出 dialogue_finished；若 next_dialogue_id 可查到，则自动开始下一段；
## - 返回 true 表示当前仍有对话在进行中，false 表示全部结束。
##
## 本系统不操作任何 UI 节点；对话框界面监听它的信号并显示文字。

## 一段对话开始。
signal dialogue_started(dialogue_id: StringName)
## 当前显示的行发生变化。
signal line_changed(speaker_name: String, line: String, line_index: int, line_count: int)
## 一段对话结束（即使后面自动接续了下一段，也会为上一段发出这个信号）。
signal dialogue_finished(dialogue_id: StringName)

var _current_dialogue: DialogueData = null
var _line_index: int = -1
## 用于按 id 查询下一段对话（由 GameManager / NPC 设置）。
var _dialogue_lookup: Callable = Callable()

## 设置“按 id 查询 DialogueData”的回调；不设置时不会自动接续下一段。
func set_dialogue_lookup(lookup: Callable) -> void:
	_dialogue_lookup = lookup

## 是否有对话正在进行中。
func is_active() -> bool:
	return _current_dialogue != null

## 开始一段对话。数据为空、id 为空或没有任何台词时返回 false。
func start_dialogue(dialogue: DialogueData) -> bool:
	if dialogue == null or dialogue.id == &"" or dialogue.lines.is_empty():
		push_warning("DialogueSystem：对话数据为空或没有台词，无法开始。")
		return false
	if _current_dialogue != null:
		stop()
	_current_dialogue = dialogue
	_line_index = 0
	dialogue_started.emit(dialogue.id)
	_emit_current_line()
	return true

## 推进一句。返回 true 表示推进后仍有对话在进行中。
func advance() -> bool:
	if _current_dialogue == null:
		return false
	if _line_index + 1 < _current_dialogue.lines.size():
		_line_index += 1
		_emit_current_line()
		return true

	var finished_id: StringName = _current_dialogue.id
	var next_id: StringName = _current_dialogue.next_dialogue_id
	_current_dialogue = null
	_line_index = -1
	dialogue_finished.emit(finished_id)

	if next_id != &"" and _dialogue_lookup.is_valid():
		var next_dialogue: DialogueData = _dialogue_lookup.call(next_id) as DialogueData
		if next_dialogue != null and not next_dialogue.lines.is_empty():
			return start_dialogue(next_dialogue)
	return false

## 主动停止当前对话（例如玩家走开 / 弹窗关闭），会发出 dialogue_finished。
func stop() -> void:
	if _current_dialogue == null:
		return
	var stopped_id: StringName = _current_dialogue.id
	_current_dialogue = null
	_line_index = -1
	dialogue_finished.emit(stopped_id)

func get_current_dialogue() -> DialogueData:
	return _current_dialogue

func get_current_dialogue_id() -> StringName:
	return _current_dialogue.id if _current_dialogue != null else &""

func get_current_line_index() -> int:
	return _line_index

func get_current_line_text() -> String:
	if _current_dialogue == null or _line_index < 0 or _line_index >= _current_dialogue.lines.size():
		return ""
	return _current_dialogue.lines[_line_index]

func get_current_speaker_name() -> String:
	return _current_dialogue.speaker_name if _current_dialogue != null else ""

func _emit_current_line() -> void:
	if _current_dialogue == null or _line_index < 0:
		return
	var line_count: int = _current_dialogue.lines.size()
	if _line_index >= line_count:
		return
	line_changed.emit(
		_current_dialogue.speaker_name,
		_current_dialogue.lines[_line_index],
		_line_index,
		line_count
	)
