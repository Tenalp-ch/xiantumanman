class_name QuestSystem
extends RefCounted
## 任务系统（纯逻辑）：记录任务状态与目标进度，不直接改背包、不直接操作界面。
##
## 使用方式：
## - start_quest(quest)：开始一个任务；
## - advance_objective(quest_id, objective_id, amount)：推进某个目标；
## - 所有目标达到 required 后自动完成并发出 quest_completed；
## - 奖励物品由监听 quest_completed 的 GameManager 发放（本系统只负责状态与目标）。
##
## 目标进度统一由调用方推进（例如拾取 / 收获 / 击败敌人时调用 advance_objective），
## 这样任务系统不需要知道玩法细节。

## 任务开始。
signal quest_started(quest_id: StringName)
## 某个目标进度变化。
signal quest_progress_changed(quest_id: StringName, objective_id: StringName, progress: int, required: int)
## 任务完成。
signal quest_completed(quest_id: StringName)
## 从存档恢复完所有任务后发出。
signal restored

## quest_id -> { "data": QuestData, "status": QuestStatus, "objectives": {objective_id: {description, required, progress}} }
var _quests: Dictionary = {}

## 清空所有任务状态（新游戏）。
func reset() -> void:
	_quests.clear()

## 开始一个任务。任务为空、没有 id、已经存在或没有有效目标时返回 false。
func start_quest(quest: QuestData) -> bool:
	if quest == null or quest.id == &"":
		return false
	if _quests.has(quest.id):
		return false
	var objectives: Dictionary = _build_objectives(quest)
	if objectives.is_empty():
		push_warning("QuestSystem：任务 %s 没有有效目标，无法开始。" % quest.id)
		return false
	_quests[quest.id] = {
		"data": quest,
		"status": GameEnums.QuestStatus.ACTIVE,
		"objectives": objectives,
	}
	quest_started.emit(quest.id)
	_complete_if_ready(quest.id)
	return true

## 推进某个任务目标的进度（amount > 0）。只有任务进行中且进度真的增加时返回 true。
func advance_objective(quest_id: StringName, objective_id: StringName, amount: int) -> bool:
	if amount <= 0 or not _quests.has(quest_id):
		return false
	var state: Dictionary = _quests[quest_id]
	if int(state["status"]) != GameEnums.QuestStatus.ACTIVE:
		return false
	var objectives: Dictionary = state["objectives"]
	if not objectives.has(objective_id):
		return false
	var objective_state: Dictionary = objectives[objective_id]
	var required: int = int(objective_state["required"])
	var before: int = int(objective_state["progress"])
	var after: int = mini(required, before + amount)
	if after == before:
		return false
	objective_state["progress"] = after
	quest_progress_changed.emit(quest_id, objective_id, after, required)
	_complete_if_ready(quest_id)
	return true

func get_quest_status(quest_id: StringName) -> GameEnums.QuestStatus:
	if not _quests.has(quest_id):
		return GameEnums.QuestStatus.NOT_STARTED
	return _quests[quest_id]["status"] as GameEnums.QuestStatus

func is_active(quest_id: StringName) -> bool:
	return _quests.has(quest_id) and int(_quests[quest_id]["status"]) == GameEnums.QuestStatus.ACTIVE

func is_completed(quest_id: StringName) -> bool:
	return _quests.has(quest_id) and int(_quests[quest_id]["status"]) == GameEnums.QuestStatus.COMPLETED

## 取某个目标的当前进度；任务或目标不存在时返回 -1。
func get_objective_progress(quest_id: StringName, objective_id: StringName) -> int:
	if not _quests.has(quest_id):
		return -1
	var objectives: Dictionary = _quests[quest_id]["objectives"]
	if not objectives.has(objective_id):
		return -1
	return int(objectives[objective_id]["progress"])

## 当前所有进行中的任务 id（按开始顺序）。
func get_active_quest_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for quest_id in _quests.keys():
		if is_active(quest_id):
			result.append(quest_id)
	return result

## 导出任务状态（给 SaveData / SaveManager 使用）。只保存 id、状态和目标进度。
func export_state() -> Dictionary:
	var result: Dictionary = {}
	for quest_id in _quests.keys():
		var state: Dictionary = _quests[quest_id]
		var objective_progress: Dictionary = {}
		for objective_id in state["objectives"].keys():
			objective_progress[objective_id] = int(state["objectives"][objective_id]["progress"])
		result[quest_id] = {
			"status": int(state["status"]),
			"objectives": objective_progress,
		}
	return result

## 从存档恢复任务状态。quest_resolver 是一个 Callable：输入任务 id，返回对应 QuestData。
func import_state(state: Dictionary, quest_resolver: Callable) -> void:
	reset()
	if not quest_resolver.is_valid():
		push_warning("QuestSystem：恢复任务时没有提供有效的任务查询 Callable。")
		restored.emit()
		return

	for quest_id in state.keys():
		var saved: Dictionary = state[quest_id]
		var quest: QuestData = quest_resolver.call(quest_id) as QuestData
		if quest == null:
			push_warning("QuestSystem：恢复任务时找不到任务数据：%s" % quest_id)
			continue
		var objectives: Dictionary = _build_objectives(quest)
		if objectives.is_empty():
			push_warning("QuestSystem：恢复任务时任务 %s 没有有效目标，已跳过。" % quest_id)
			continue
		var saved_objectives: Dictionary = saved.get("objectives", {})
		for objective_id in objectives.keys():
			var objective_state: Dictionary = objectives[objective_id]
			var required: int = int(objective_state["required"])
			objective_state["progress"] = clampi(int(saved_objectives.get(objective_id, 0)), 0, required)

		var saved_status_value: int = int(saved.get("status", GameEnums.QuestStatus.ACTIVE))
		var saved_status: GameEnums.QuestStatus
		if saved_status_value == GameEnums.QuestStatus.ACTIVE \
				or saved_status_value == GameEnums.QuestStatus.COMPLETED \
				or saved_status_value == GameEnums.QuestStatus.FAILED:
			saved_status = saved_status_value as GameEnums.QuestStatus
		else:
			push_warning("QuestSystem：任务 %s 的状态值无效，按进行中恢复。" % quest_id)
			saved_status = GameEnums.QuestStatus.ACTIVE
		_quests[quest_id] = {
			"data": quest,
			"status": saved_status,
			"objectives": objectives,
		}
	restored.emit()

## 根据 QuestData 生成目标状态字典。
func _build_objectives(quest: QuestData) -> Dictionary:
	var objectives: Dictionary = {}
	for objective in quest.objectives:
		if objective == null or objective.id == &"":
			push_warning("QuestSystem：任务 %s 有一个目标缺少 id，已跳过。" % quest.id)
			continue
		if objectives.has(objective.id):
			push_warning("QuestSystem：任务 %s 的目标 id 重复：%s，已跳过后一个。" % [quest.id, objective.id])
			continue
		objectives[objective.id] = {
			"description": objective.description,
			"required": maxi(1, objective.required_amount),
			"progress": 0,
		}
	return objectives

## 如果所有目标都达到 required，则把任务标记为完成并发出 quest_completed。
func _complete_if_ready(quest_id: StringName) -> void:
	if not _quests.has(quest_id):
		return
	var state: Dictionary = _quests[quest_id]
	if int(state["status"]) != GameEnums.QuestStatus.ACTIVE:
		return
	var objectives: Dictionary = state["objectives"]
	if objectives.is_empty():
		return
	for objective_state in objectives.values():
		if int(objective_state["progress"]) < int(objective_state["required"]):
			return
	state["status"] = GameEnums.QuestStatus.COMPLETED
	quest_completed.emit(quest_id)
