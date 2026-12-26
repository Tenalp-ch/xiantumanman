extends Node
## 游戏流程管理器（Autoload：GameManager）。
##
## 负责：
## 1. 维护当前游戏流程阶段（启动 / 菜单 / 加载 / 游戏中 / 暂停 / 结算）；
## 2. 响应 UI 发出的“意图”信号，决定下一步流程；
## 3. 通过 SignalBus 请求 SceneRouter 切换场景。
##
## 不负责：直接操作 UI 节点、在场景里查找节点、自己加载场景资源（这些分别由 UI 自己和 SceneRouter 负责）。

## 当前流程阶段，初始为启动阶段。
var _phase: GameEnums.GamePhase = GameEnums.GamePhase.BOOT

## 本局游戏的十二时辰时间系统（纯逻辑对象，由 GameManager 持有并驱动）。
var _time_system: TimeSystem = TimeSystem.new()
## 本局背包系统（纯逻辑对象）。
var _inventory_system: InventorySystem = InventorySystem.new()
## 本局灵田系统（纯逻辑对象）。
var _farm_system: FarmSystem = FarmSystem.new()
## 本局对话系统（纯逻辑对象）；对话文本由 ConfigDB 提供。
var _dialogue_system: DialogueSystem = DialogueSystem.new()
## 当前房间 id 与出生点 id（由 WorldManager 的 room_changed 更新）。
var _current_room_id: StringName = &""
var _current_spawn_id: StringName = &""
## 读档后，等游戏主场景加载完再请求切换到的房间 id。
var _pending_room_id: StringName = &""
## 本局剧情 / 流程标记（来自新游戏模板或存档）。
var _flags: Dictionary = {}
## 当前灵田照料模式（GameEnums.FarmCareMode；仅属于本次运行的界面状态，不写入存档）。
var _farm_care_mode: int = GameEnums.FarmCareMode.NORMAL

## 数值调参资源路径。
const BALANCE_TUNING_PATH: String = "res://data/tuning/balance_tuning.tres"
## 新游戏初始模板路径。
const NEW_GAME_TEMPLATE_PATH: String = "res://data/templates/new_game_template.tres"

## 数值调参（缺失时使用脚本默认值）。
var _tuning: BalanceTuning = BalanceTuning.new()
## 新游戏初始模板（缺失时退回旧逻辑：按作物发放种子）。
var _new_game_template: NewGameTemplate = null

func _ready() -> void:
	_load_runtime_config()
	# 时间系统发出的“时辰 / 日期变化”信号，在这里统一转发到事件总线。
	_time_system.time_changed.connect(_on_time_system_changed)
	# 对话系统的事件同样统一转发到 SignalBus，供对话框界面监听。
	_dialogue_system.set_dialogue_lookup(Callable(ConfigDB, "get_dialogue"))
	_dialogue_system.dialogue_started.connect(_on_dialogue_started)
	_dialogue_system.line_changed.connect(_on_dialogue_line_changed)
	_dialogue_system.dialogue_finished.connect(_on_dialogue_finished)
	set_process(false)
	# 这些是全局信号，连接一次即可，整个游戏生命周期都有效。
	SignalBus.boot_finished.connect(_on_boot_finished)
	SignalBus.new_game_requested.connect(_on_new_game_requested)
	SignalBus.continue_game_requested.connect(_on_continue_game_requested)
	SignalBus.settings_requested.connect(_on_settings_requested)
	SignalBus.credits_requested.connect(_on_credits_requested)
	SignalBus.return_to_menu_requested.connect(_on_return_to_menu_requested)
	SignalBus.quit_requested.connect(_on_quit_requested)
	SignalBus.pause_requested.connect(_on_pause_requested)
	SignalBus.resume_requested.connect(_on_resume_requested)
	SignalBus.interact_requested.connect(_on_interact_requested)
	SignalBus.dialogue_advance_requested.connect(_on_dialogue_advance_requested)
	SignalBus.seed_selection_requested.connect(_on_seed_selection_requested)
	SignalBus.farm_cell_clicked.connect(_on_farm_cell_clicked)
	SignalBus.farm_care_mode_requested.connect(_on_farm_care_mode_requested)
	SignalBus.item_pickup_requested.connect(_on_item_pickup_requested)
	SignalBus.save_slot_requested.connect(_on_save_slot_requested)
	SignalBus.load_slot_requested.connect(_on_load_slot_requested)
	SignalBus.delete_slot_requested.connect(_on_delete_slot_requested)
	SignalBus.room_changed.connect(_on_room_changed)
	SignalBus.scene_load_started.connect(_on_scene_load_started)
	SignalBus.scene_changed.connect(_on_scene_changed)

## 启动时读取调参资源与新游戏模板；缺失或损坏时给出警告并使用安全默认值。
func _load_runtime_config() -> void:
	if FileAccess.file_exists(BALANCE_TUNING_PATH):
		var tuning: BalanceTuning = load(BALANCE_TUNING_PATH) as BalanceTuning
		if tuning != null:
			_tuning = tuning
		else:
			push_warning("GameManager：数值调参资源格式不正确：%s" % BALANCE_TUNING_PATH)
	else:
		push_warning("GameManager：找不到数值调参资源，使用默认调参：%s" % BALANCE_TUNING_PATH)
	if FileAccess.file_exists(NEW_GAME_TEMPLATE_PATH):
		_new_game_template = load(NEW_GAME_TEMPLATE_PATH) as NewGameTemplate
		if _new_game_template == null:
			push_warning("GameManager：新游戏模板格式不正确：%s" % NEW_GAME_TEMPLATE_PATH)
	else:
		push_warning("GameManager：找不到新游戏模板，新游戏将按作物自动发放种子：%s" % NEW_GAME_TEMPLATE_PATH)

## 供调试 / 自动化测试读取当前生效的调参资源（只读使用）。
func get_balance_tuning() -> BalanceTuning:
	return _tuning

## 供调试 / 自动化测试读取当前生效的新游戏模板。
func get_new_game_template() -> NewGameTemplate:
	return _new_game_template

## 仅当游戏处于 PLAYING 阶段时由引擎每帧调用：推进游戏时钟。
## 这里推进的是游戏时间，不是轮询 UI 或玩家状态，符合 SKILL 规则。
func _process(delta: float) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	_time_system.advance(delta)

## 供其他系统查询当前流程阶段（只读语义，不要在外部直接修改 _phase）。
func get_phase() -> GameEnums.GamePhase:
	return _phase

## 修改流程阶段，并通过事件总线广播变化。
func _set_phase(new_phase: GameEnums.GamePhase) -> void:
	if _phase == new_phase:
		return
	_phase = new_phase
	# 只有在游戏进行中才需要每帧推进时间；其他阶段自动停止。
	set_process(_phase == GameEnums.GamePhase.PLAYING)
	SignalBus.game_phase_changed.emit(_phase)

## 启动页展示完毕 → 进入主菜单。
func _on_boot_finished() -> void:
	if _phase != GameEnums.GamePhase.BOOT:
		return
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_MAIN_MENU)

## 新游戏：重置本局数据（时间、背包、灵田），然后进入游戏主场景。
func _on_new_game_requested() -> void:
	if _phase != GameEnums.GamePhase.MENU:
		return
	get_tree().paused = false
	_stop_dialogue_if_active()
	_prepare_new_run()
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_GAME_MAIN)

## 初始化一局新游戏的数据：时间重置、背包与灵田清空、发放初始种子并默认选中第一个种子。
func _prepare_new_run() -> void:
	_pending_room_id = &""
	_current_room_id = &""
	_current_spawn_id = &""
	_time_system.start_new_game()
	_inventory_system.reset()
	_farm_system.reset()
	_farm_care_mode = GameEnums.FarmCareMode.NORMAL
	_flags = {}
	if _new_game_template != null:
		# 数据驱动路径：初始物品、选中种子和剧情标记全部来自模板。
		var template_room_id: StringName = _new_game_template.room_id
		if template_room_id != &"":
			if ConfigDB.get_room(template_room_id) != null:
				_pending_room_id = template_room_id
			else:
				push_warning("GameManager：新游戏模板引用了不存在的房间：%s" % template_room_id)
		for item_key in _new_game_template.inventory_counts.keys():
			var item_id: StringName = StringName(item_key)
			var count: int = int(_new_game_template.inventory_counts[item_key])
			if count <= 0:
				continue
			if ConfigDB.get_item(item_id) == null:
				push_warning("GameManager：新游戏模板引用了不存在的物品：%s" % item_id)
				continue
			_inventory_system.add_item(item_id, count)
		var selected_seed_id: StringName = _new_game_template.selected_seed_id
		if selected_seed_id != &"" and ConfigDB.get_crop_by_seed(selected_seed_id) != null:
			_inventory_system.set_selected_seed(selected_seed_id)
		_flags = _new_game_template.flags.duplicate(true)
		_ensure_default_selected_seed()
	else:
		# 兜底路径：模板缺失时，按 ConfigDB 的所有作物发放种子。
		var crops: Array[CropData] = ConfigDB.get_all_crops()
		for crop in crops:
			if crop == null:
				continue
			_inventory_system.add_item(crop.seed_item_id, maxi(0, _tuning.starting_seeds_per_crop))
		_ensure_default_selected_seed()

## 如果模板没有选默认种子（或模板缺失），用第一个已配置作物的种子作为默认选中项。
func _ensure_default_selected_seed() -> void:
	if _inventory_system.get_selected_seed() != &"":
		return
	var crops: Array[CropData] = ConfigDB.get_all_crops()
	if not crops.is_empty() and crops[0] != null:
		_inventory_system.set_selected_seed(crops[0].seed_item_id)

## 继续游戏：读取最近存档，恢复系统数据后进入游戏主场景（由场景加载流程切换到 PLAYING）。
func _on_continue_game_requested() -> void:
	if _phase != GameEnums.GamePhase.MENU:
		return
	var data: SaveData = SaveManager.load_latest()
	if data == null:
		push_warning("GameManager：没有可读取的存档。")
		return
	get_tree().paused = false
	_stop_dialogue_if_active()
	_prepare_loaded_run(data)
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_GAME_MAIN)

## 手动存档：把当前进度保存到指定手动槽位。仅在游戏进行中 / 暂停中可用。
func _on_save_slot_requested(slot_id: int) -> void:
	if _phase != GameEnums.GamePhase.PLAYING and _phase != GameEnums.GamePhase.PAUSED:
		return
	if slot_id < 1 or slot_id > SaveManager.MANUAL_SLOT_COUNT:
		push_warning("GameManager：手动存档槽编号越界：%d" % slot_id)
		return
	var data: SaveData = _build_save_data()
	if not SaveManager.save_manual(slot_id, data):
		push_warning("GameManager：手动存档失败：槽位 %d" % slot_id)

## 读取指定手动存档槽：恢复数据后重新进入游戏主场景。
## 主菜单读取和暂停菜单读取共用这条路径；暂停中读取会先解除场景树暂停。
func _on_load_slot_requested(slot_id: int) -> void:
	if _phase == GameEnums.GamePhase.BOOT or _phase == GameEnums.GamePhase.LOADING:
		return
	if slot_id < 1 or slot_id > SaveManager.MANUAL_SLOT_COUNT:
		push_warning("GameManager：手动读档槽编号越界：%d" % slot_id)
		return
	var data: SaveData = SaveManager.load_slot(slot_id)
	if data == null:
		push_warning("GameManager：手动读档失败，槽位 %d 没有可用存档。" % slot_id)
		return
	if get_tree().paused:
		get_tree().paused = false
	_stop_dialogue_if_active()
	_prepare_loaded_run(data)
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_GAME_MAIN)

## 删除指定手动存档槽。
func _on_delete_slot_requested(slot_id: int) -> void:
	if _phase == GameEnums.GamePhase.BOOT or _phase == GameEnums.GamePhase.LOADING:
		return
	if slot_id < 1 or slot_id > SaveManager.MANUAL_SLOT_COUNT:
		push_warning("GameManager：手动删除槽编号越界：%d" % slot_id)
		return
	SaveManager.delete_slot(slot_id)

## 主菜单点击「设置」。
func _on_settings_requested() -> void:
	if _phase != GameEnums.GamePhase.MENU:
		return
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_SETTINGS)

## 主菜单点击「制作名单」。
func _on_credits_requested() -> void:
	if _phase != GameEnums.GamePhase.MENU:
		return
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_CREDITS)

## 从 SaveData 恢复时间、背包、灵田和房间目标。
## 这里只恢复数据；HUD / 光照 / 作物图块要等游戏主场景加载后再广播。
func _prepare_loaded_run(data: SaveData) -> void:
	_time_system.restore_elapsed_seconds(data.elapsed_seconds)
	_inventory_system.import_state({
		"counts": data.inventory_counts,
		"selected_seed": data.selected_seed_id,
	})
	_farm_system.import_plots(data.farm_plots, Callable(ConfigDB, "get_crop"))
	_farm_care_mode = GameEnums.FarmCareMode.NORMAL
	# 用恢复后的时间重新对齐一次作物阶段（防止存档中的阶段字段与时间不一致）。
	_farm_system.update(_time_system.get_total_shichen_count())
	_flags = data.flags.duplicate(true)

	_pending_room_id = data.room_id
	_current_room_id = &""
	_current_spawn_id = &""
	if _pending_room_id != &"" and ConfigDB.get_room(_pending_room_id) == null:
		push_warning("GameManager：存档中的房间不存在：%s，将使用场景默认房间。" % _pending_room_id)
		_pending_room_id = &""

## 暂停：只在游戏进行中生效。阶段切到 PAUSED，同时暂停整个场景树（玩家、敌人等全部停止）。
## 时间由 _set_phase 自动停掉（非 PLAYING 时关闭 _process）。
func _on_pause_requested() -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	_set_phase(GameEnums.GamePhase.PAUSED)
	get_tree().paused = true

## 恢复：只在暂停阶段生效。先恢复场景树，再切回 PLAYING（时间继续走）。
func _on_resume_requested() -> void:
	if _phase != GameEnums.GamePhase.PAUSED:
		return
	get_tree().paused = false
	_set_phase(GameEnums.GamePhase.PLAYING)

## 处理可交互物发出的交互请求。
## 目前只有「打坐」：在洞天内按调参数快进若干时辰（默认 6 个）。是否在洞天由交互物所在场景保证。
func _on_interact_requested(interaction_id: StringName) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	if interaction_id == GameConstants.INTERACTION_MEDITATE:
		# skip_shichen 会发出 time_changed，HUD 和昼夜光照会自动更新。
		_time_system.skip_shichen(_tuning.meditation_skip_shichen)
		return

	# NPC 等对话交互：interaction_id = "dialogue:<dialogue_id>"。
	var interaction_text: String = String(interaction_id)
	if interaction_text.begins_with(GameConstants.INTERACTION_ROOM_PREFIX):
		var target_room_id: StringName = StringName(
			interaction_text.substr(GameConstants.INTERACTION_ROOM_PREFIX.length())
		)
		if target_room_id != &"":
			SignalBus.room_change_requested.emit(target_room_id)
		return
	if interaction_text.begins_with(GameConstants.INTERACTION_DIALOGUE_PREFIX):
		var dialogue_id: StringName = StringName(
			interaction_text.substr(GameConstants.INTERACTION_DIALOGUE_PREFIX.length())
		)
		if dialogue_id != &"":
			_try_start_dialogue(dialogue_id)

## 开始一段对话；已有对话进行中或找不到对话配置时忽略。
func _try_start_dialogue(dialogue_id: StringName) -> void:
	if _dialogue_system.is_active():
		return
	var dialogue_data: DialogueData = ConfigDB.get_dialogue(dialogue_id)
	if dialogue_data == null:
		push_warning("GameManager：找不到对话配置：%s" % dialogue_id)
		return
	if _dialogue_system.start_dialogue(dialogue_data):
		SignalBus.achievement_unlock_requested.emit(GameConstants.ACHIEVEMENT_FIRST_DIALOGUE)

## 对话系统 → SignalBus 的转发回调。
func _on_dialogue_started(dialogue_id: StringName) -> void:
	SignalBus.dialogue_started.emit(dialogue_id)

func _on_dialogue_line_changed(
	speaker_name: String, line: String, line_index: int, line_count: int
) -> void:
	SignalBus.dialogue_line_changed.emit(speaker_name, line, line_index, line_count)

func _on_dialogue_finished(dialogue_id: StringName) -> void:
	SignalBus.dialogue_finished.emit(dialogue_id)

## 玩家点击对话框 / 按空格继续：推进一句对话。
func _on_dialogue_advance_requested() -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	if not _dialogue_system.is_active():
		return
	_dialogue_system.advance()

## 如果当前有对话就结束它（新游戏 / 读档 / 换房间 / 返回菜单前调用）。
func _stop_dialogue_if_active() -> void:
	if _dialogue_system.is_active():
		_dialogue_system.stop()

## 玩家在背包里点击种子：切换当前播种种子（必须是种子物品且库存 > 0）。
func _on_seed_selection_requested(seed_item_id: StringName) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	var item_data: ItemData = ConfigDB.get_item(seed_item_id)
	if item_data == null or item_data.category != GameEnums.ItemCategory.SEED:
		return
	if _inventory_system.get_count(seed_item_id) <= 0:
		return
	_inventory_system.set_selected_seed(seed_item_id)
	_broadcast_inventory()

## 玩家点击灵田：按当前照料模式处理。
## - 常规：空格子播种；有作物则尝试收获（未成熟会给出“生长中”反馈）；
## - 浇水 / 施肥：只对已有作物生效，不播种也不收获。
func _on_farm_cell_clicked(field_id: StringName, cell: Vector2i) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	if _farm_care_mode == GameEnums.FarmCareMode.WATER:
		_try_water(field_id, cell)
		return
	if _farm_care_mode == GameEnums.FarmCareMode.FERTILIZE:
		_try_fertilize(field_id, cell)
		return
	var plot_state: Dictionary = _farm_system.get_plot_state(field_id, cell)
	if plot_state.is_empty():
		_try_plant(field_id, cell)
	else:
		_try_harvest(field_id, cell)

## 在空格子播种当前选中的种子：扣 1 个种子、记录作物、通知界面与显示层。
func _try_plant(field_id: StringName, cell: Vector2i) -> void:
	var seed_item_id: StringName = _inventory_system.get_selected_seed()
	if seed_item_id == &"":
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_NO_SEED)
		return
	var crop: CropData = ConfigDB.get_crop_by_seed(seed_item_id)
	if crop == null:
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_NO_SEED)
		return
	if not _inventory_system.remove_item(seed_item_id, 1):
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_NO_SEED)
		return
	var current_shichen: int = _time_system.get_total_shichen_count()
	_farm_system.plant(field_id, cell, crop, current_shichen)
	_broadcast_inventory()
	# 通知作物显示层：这个格子现在是作物第 0 阶段。
	SignalBus.farm_plot_changed.emit(field_id, cell, crop.id, 0, false)
	SignalBus.play_sfx_requested.emit(&"sfx_plant")
	SignalBus.achievement_unlock_requested.emit(GameConstants.ACHIEVEMENT_FIRST_PLANT)
	_emit_farm_feedback(
		GameConstants.FARM_FEEDBACK_PLANTED, _farm_system.get_plot_state(field_id, cell)
	)

## 尝试收获已成熟的作物：把收获物与返还的种子加入背包，并通知显示层清空格子。
func _try_harvest(field_id: StringName, cell: Vector2i) -> void:
	var current_shichen: int = _time_system.get_total_shichen_count()
	var plot_state: Dictionary = _farm_system.get_plot_state(field_id, cell)
	var harvest_result: Dictionary = _farm_system.harvest(field_id, cell, current_shichen)
	if harvest_result.is_empty():
		# 有作物但还没成熟（或数据异常）：告诉玩家它还在生长，而不是静默忽略。
		if not plot_state.is_empty():
			_emit_farm_feedback(GameConstants.FARM_FEEDBACK_GROWING, plot_state)
		return
	var crop: CropData = harvest_result["crop"] as CropData
	if crop == null:
		return
	var quality: int = int(harvest_result.get("quality", 0))
	var harvest_amount: int = FarmSystem.get_harvest_amount(
		crop, quality, _tuning.quality_harvest_bonus_per_tier
	)
	_inventory_system.add_item(crop.harvest_item_id, harvest_amount)
	if crop.seed_return_count > 0:
		_inventory_system.add_item(crop.seed_item_id, crop.seed_return_count)
	_broadcast_inventory()
	SignalBus.farm_plot_changed.emit(field_id, cell, &"", 0, false)
	SignalBus.play_sfx_requested.emit(&"sfx_harvest")
	SignalBus.achievement_unlock_requested.emit(GameConstants.ACHIEVEMENT_FIRST_HARVEST)
	_emit_farm_feedback(
		GameConstants.FARM_FEEDBACK_HARVESTED,
		plot_state,
		{"amount": harvest_amount, "seed_return": crop.seed_return_count}
	)

## 浇水模式点击：每株作物只能浇一次，成功时获得额外生长时辰。
func _try_water(field_id: StringName, cell: Vector2i) -> void:
	var plot_state: Dictionary = _farm_system.get_plot_state(field_id, cell)
	if plot_state.is_empty():
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_CARE_EMPTY)
		return
	var result: Dictionary = _farm_system.water(
		field_id, cell, _tuning.water_growth_bonus_shichen
	)
	if bool(result.get("applied", false)):
		# 生长加成可能立刻推进到下一阶段，需要把变化同步给作物图层。
		_update_farm_growth()
		_emit_farm_feedback(
			GameConstants.FARM_FEEDBACK_WATERED, _farm_system.get_plot_state(field_id, cell)
		)
		return
	if StringName(result.get("reason", &"")) == &"already_watered":
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_WATER_ALREADY, plot_state)
	else:
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_CARE_EMPTY)

## 施肥模式点击：每株作物只能施一次；校验并消耗 1 个灵肥，成功后提升品质。
func _try_fertilize(field_id: StringName, cell: Vector2i) -> void:
	var plot_state: Dictionary = _farm_system.get_plot_state(field_id, cell)
	if plot_state.is_empty():
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_CARE_EMPTY)
		return
	if bool(plot_state.get("fertilized", false)):
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_FERTILIZE_ALREADY, plot_state)
		return
	if _inventory_system.get_count(GameConstants.ITEM_SPIRIT_FERTILIZER) <= 0:
		_emit_farm_feedback(GameConstants.FARM_FEEDBACK_NO_FERTILIZER)
		return
	var result: Dictionary = _farm_system.fertilize(
		field_id, cell, _tuning.fertilizer_growth_bonus_shichen
	)
	if not bool(result.get("applied", false)):
		if StringName(result.get("reason", &"")) == &"already_fertilized":
			_emit_farm_feedback(GameConstants.FARM_FEEDBACK_FERTILIZE_ALREADY, plot_state)
		else:
			_emit_farm_feedback(GameConstants.FARM_FEEDBACK_CARE_EMPTY)
		return
	# 先确认地块可施肥，再扣灵肥；正常流程中不会扣款失败。
	_inventory_system.remove_item(GameConstants.ITEM_SPIRIT_FERTILIZER, 1)
	_broadcast_inventory()
	_update_farm_growth()
	_emit_farm_feedback(
		GameConstants.FARM_FEEDBACK_FERTILIZED, _farm_system.get_plot_state(field_id, cell)
	)

## 玩家在 HUD 上选择灵田照料模式。
func _on_farm_care_mode_requested(mode: int) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	if mode < GameEnums.FarmCareMode.NORMAL or mode > GameEnums.FarmCareMode.FERTILIZE:
		return
	if _farm_care_mode == mode:
		return
	_farm_care_mode = mode
	_broadcast_farm_care_mode()

## 把当前照料模式广播给 HUD；新场景加载后也会主动广播一次。
func _broadcast_farm_care_mode() -> void:
	SignalBus.farm_care_mode_changed.emit(_farm_care_mode)

## 统一组织灵田反馈快照，供照料面板按 action 显示本地化文字。
## plot_state 为空时只保留 action（例如没有可播种的种子）。
func _emit_farm_feedback(
	action: StringName, plot_state: Dictionary = {}, extra: Dictionary = {}
) -> void:
	var info: Dictionary = {
		"action": action,
		"crop_id": &"",
		"quality": 0,
		"watered": false,
		"fertilized": false,
		"amount": 0,
		"seed_return": 0,
	}
	var crop: CropData = plot_state.get("crop", null) as CropData
	if crop != null:
		info["crop_id"] = crop.id
		info["quality"] = FarmSystem.get_plot_quality(plot_state)
		info["watered"] = bool(plot_state.get("watered", false))
		info["fertilized"] = bool(plot_state.get("fertilized", false))
	for key in extra.keys():
		info[key] = extra[key]
	SignalBus.farm_care_feedback.emit(info)

## 玩家拾取地面物品：把物品加入背包并刷新界面。
## 场景里的物品拾取节点只负责发出请求，这里统一决定是否入包。
func _on_item_pickup_requested(item_id: StringName, amount: int) -> void:
	if _phase != GameEnums.GamePhase.PLAYING:
		return
	if item_id == &"" or amount <= 0:
		return
	if ConfigDB.get_item(item_id) == null:
		push_warning("GameManager：尝试拾取未配置的物品：%s" % item_id)
		return
	_inventory_system.add_item(item_id, amount)
	_broadcast_inventory()
	SignalBus.play_sfx_requested.emit(&"sfx_pickup")

## 返回主菜单：只有处于游戏中或暂停阶段时才允许。
func _on_return_to_menu_requested() -> void:
	# 设置 / 制作名单页面的「返回主菜单」也走这个信号；此时只是切回菜单场景。
	if _phase == GameEnums.GamePhase.MENU:
		SignalBus.scene_change_requested.emit(GameConstants.SCENE_MAIN_MENU)
		return
	if _phase != GameEnums.GamePhase.PLAYING and _phase != GameEnums.GamePhase.PAUSED:
		return
	_stop_dialogue_if_active()
	# 返回主菜单前先自动存档；这样「继续游戏」可以回到这次离开时的状态。
	_auto_save_current_run()
	# 从暂停菜单返回时，必须先解除场景树暂停，否则加载场景和加载页都无法运行。
	if get_tree().paused:
		get_tree().paused = false
	SignalBus.scene_change_requested.emit(GameConstants.SCENE_MAIN_MENU)

## 退出游戏：如果正在进行游戏 / 暂停中，先自动存档再退出。
func _on_quit_requested() -> void:
	if _phase == GameEnums.GamePhase.PLAYING or _phase == GameEnums.GamePhase.PAUSED:
		_auto_save_current_run()
	get_tree().quit()

## 任何场景开始加载时进入 LOADING 阶段。
func _on_scene_load_started(_scene_path: String) -> void:
	_set_phase(GameEnums.GamePhase.LOADING)

## 场景切换完成后，根据目标场景更新流程阶段。
func _on_scene_changed(scene_path: String) -> void:
	if scene_path == GameConstants.SCENE_MAIN_MENU \
			or scene_path == GameConstants.SCENE_SETTINGS \
			or scene_path == GameConstants.SCENE_CREDITS:
		_set_phase(GameEnums.GamePhase.MENU)
		SignalBus.play_bgm_requested.emit(&"bgm_menu")
	elif scene_path == GameConstants.SCENE_GAME_MAIN:
		_set_phase(GameEnums.GamePhase.PLAYING)
		# 新场景里的 HUD 已经 _ready 并连好信号，此时主动广播一次当前时间。
		_broadcast_current_time()
		# 同样广播一次背包快照，让背包界面立刻显示当前物品。
		_broadcast_inventory()
		# 读档 / 新场景加载后，把已有作物重新画到当前场景的作物图层上。
		_broadcast_all_farm_plots()
		# 新场景的照料面板需要知道当前模式（新游戏 / 读档会重置为常规）。
		_broadcast_farm_care_mode()
		# 如果读档存档里记录的是另一个房间，再请求 WorldManager 切过去。
		_apply_pending_room_after_scene_ready()
		# 按当前房间的 RoomData.bgm_id 请求背景音乐。
		_request_current_room_bgm()
	# 后续加入其他场景时，在这里补充对应阶段。

## 房间就绪 / 切换完成：记录当前房间和默认出生点，并在游戏进行中刷新光照与作物显示。
func _on_room_changed(room_id: StringName) -> void:
	_current_room_id = room_id
	var room_data: RoomData = ConfigDB.get_room(room_id)
	if room_data != null and room_data.default_spawn_id != &"":
		_current_spawn_id = room_data.default_spawn_id
	else:
		_current_spawn_id = &"default"
	# 游戏进行中切换房间时，新房间需要重新接收一次时间（昼夜光照 / 玩家光源）与作物显示数据。
	# 初始房间就绪时阶段是 LOADING，真正的广播由 _on_scene_changed 负责。
	if _phase == GameEnums.GamePhase.PLAYING:
		_stop_dialogue_if_active()
		_broadcast_current_time()
		_broadcast_all_farm_plots()
		_request_current_room_bgm()

## 按当前房间配置请求背景音乐；bgm_id 为空时会请求停止音乐。
func _request_current_room_bgm() -> void:
	var room_data: RoomData = ConfigDB.get_room(_current_room_id)
	var bgm_id: StringName = room_data.bgm_id if room_data != null else &""
	SignalBus.play_bgm_requested.emit(bgm_id)

## 读档后切换房间：必须等主场景和 WorldManager 都准备好之后才能请求。
func _apply_pending_room_after_scene_ready() -> void:
	if _pending_room_id == &"":
		return
	var target_room_id: StringName = _pending_room_id
	_pending_room_id = &""
	if target_room_id == _current_room_id:
		return
	SignalBus.room_change_requested.emit(target_room_id)

## 时间系统跨过时辰边界时，转发给全局事件总线。
func _on_time_system_changed(day: int, shichen_index: int, day_phase: GameEnums.DayPhase) -> void:
	# 先刷新作物生长阶段（有成熟/阶段变化的格子会发给显示层），再广播时间给 HUD/光照。
	_update_farm_growth()
	SignalBus.time_changed.emit(day, shichen_index, day_phase)

## 时辰变化或打坐快进后刷新所有作物；把发生阶段变化的格子逐个通知显示层。
func _update_farm_growth() -> void:
	var changes: Array[Dictionary] = _farm_system.update(_time_system.get_total_shichen_count())
	for change in changes:
		SignalBus.farm_plot_changed.emit(
			change["field_id"],
			change["cell"],
			change["crop_id"],
			change["stage"],
			change["mature"]
		)

## 把当前所有作物重新广播给当前场景的作物图层（读档 / 新场景加载 / 切换房间后使用）。
func _broadcast_all_farm_plots() -> void:
	var visuals: Array[Dictionary] = _farm_system.get_plot_visuals(_time_system.get_total_shichen_count())
	for visual in visuals:
		SignalBus.farm_plot_changed.emit(
			visual["field_id"],
			visual["cell"],
			visual["crop_id"],
			visual["stage"],
			visual["mature"]
		)

## 组装当前本局的存档数据（只放可序列化数据；不保存节点引用）。
func _build_save_data() -> SaveData:
	var data := SaveData.new()
	data.version = SaveManager.CURRENT_SAVE_VERSION
	data.elapsed_seconds = _time_system.get_elapsed_seconds()
	data.room_id = _current_room_id
	data.spawn_id = _current_spawn_id
	if data.room_id == &"":
		# 极端兜底：当前房间信息还没收到时，默认回到洞天前庭。
		data.room_id = &"courtyard"
		data.spawn_id = &"default"
	var inventory_state: Dictionary = _inventory_system.export_state()
	var counts: Dictionary = inventory_state.get("counts", {})
	data.inventory_counts = counts
	data.selected_seed_id = _inventory_system.get_selected_seed()
	data.farm_plots = _farm_system.export_plots()
	data.flags = _flags.duplicate(true)
	# quest_states 目前还没有对应的运行系统；保留空字典供后续接入。
	return data

## 自动存档。只在游戏进行中 / 暂停中执行。
func _auto_save_current_run() -> bool:
	if _phase != GameEnums.GamePhase.PLAYING and _phase != GameEnums.GamePhase.PAUSED:
		return false
	var data: SaveData = _build_save_data()
	var success: bool = SaveManager.save_auto(data)
	if not success:
		push_warning("GameManager：自动存档失败。")
	return success

## 把背包快照广播给界面：物品数据 + 数量 + 当前选中的种子。
func _broadcast_inventory() -> void:
	var items: Array = []
	var counts: Dictionary = _inventory_system.get_all_counts()
	for item_id in counts.keys():
		var item_data: ItemData = ConfigDB.get_item(item_id)
		if item_data == null:
			push_warning("GameManager：物品 %s 缺少 ItemData 配置" % item_id)
			continue
		items.append({
			"id": item_id,
			"count": int(counts[item_id]),
			"data": item_data,
		})
	SignalBus.inventory_changed.emit(items, _inventory_system.get_selected_seed())

## 主动广播一次当前时间（用于新场景刚加载完成时刷新界面）。
func _broadcast_current_time() -> void:
	SignalBus.time_changed.emit(
		_time_system.get_day(),
		_time_system.get_shichen_index(),
		_time_system.get_day_phase()
	)
