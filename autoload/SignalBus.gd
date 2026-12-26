extends Node
## 全局事件总线（Autoload：SignalBus）。
##
## 作用：让互不认识的模块通过“广播—监听”通信，而不是互相持有节点引用。
## 使用规则：
## 1. 本脚本只声明信号，不写业务逻辑、不存数据。
## 2. 发送方：SignalBus.xxx.emit(参数...)
## 3. 监听方：SignalBus.xxx.connect(回调函数)
## 4. 禁止用 get_parent() / get_node("../../") 跨系统找节点传数据。
## 5. 新增信号时，命名描述“发生了什么”，而不是“某个节点应该做什么”。
##
## 注意：本脚本故意不写 _ready / _process，它是一个纯信号声明中心。

# ---------- 启动与流程意图（由 UI / 启动页发出，GameManager 处理） ----------

## 启动页展示完毕，请求进入主菜单。
signal boot_finished

## 玩家在主菜单点击「开始新游戏」。
signal new_game_requested

## 玩家在主菜单点击「继续游戏」；GameManager 负责读取最近存档并恢复。
signal continue_game_requested

## 玩家请求返回主菜单（P0 中由测试房间 HUD 的按钮发出；后续由暂停菜单发出）。
signal return_to_menu_requested

## 玩家在主菜单点击「设置」。
signal settings_requested

## 玩家在主菜单点击「制作名单」。
signal credits_requested

## 玩家请求退出游戏。
signal quit_requested

## 玩家请求暂停游戏（在游戏场景内按 Esc）。
signal pause_requested

## 玩家请求从暂停中恢复（暂停菜单的「继续游戏」或再次按 Esc）。
signal resume_requested

## 可交互物请求触发一次交互。interaction_id 用来区分具体是什么交互（见 GameConstants）。
signal interact_requested(interaction_id: StringName)

## 对话开始。监听者：HUD 的对话框。
signal dialogue_started(dialogue_id: StringName)

## 对话当前显示的行发生变化。监听者：HUD 的对话框。
signal dialogue_line_changed(speaker_name: String, line: String, line_index: int, line_count: int)

## 对话结束。监听者：HUD 的对话框。
signal dialogue_finished(dialogue_id: StringName)

## 玩家请求推进一句对话（点击对话框 / 按空格或回车）。监听者：GameManager。
signal dialogue_advance_requested

## 请求显示一个结算弹窗（标题 + 内容）。监听者：ResultPopup。
signal result_requested(title: String, message: String)

## 请求在某个世界锚点上方显示伤害数字。监听者：VfxSpawner。
## anchor 是场景里预先配置好的 Marker2D / Node2D（例如角色的 DamageAnchor）。
signal damage_number_requested(anchor: Node2D, amount: float)

# ---------- 平台能力 ----------

## 游戏逻辑请求解锁成就。监听者：Platform 服务。
signal achievement_unlock_requested(achievement_id: StringName)

## 成就刚刚被首次解锁。监听者：成就提示界面 / 平台相关展示。
signal achievement_unlocked(achievement_id: StringName)

## 背包内容或“当前选中的种子”发生变化。
## items 是一份只读快照：[{"id": StringName, "count": int, "data": ItemData}, ...]
signal inventory_changed(items: Array, selected_seed_id: StringName)

## 玩家在背包里点击了某个种子，请求切换当前播种的种子。
signal seed_selection_requested(seed_item_id: StringName)

## 玩家点击了灵田中的某一格（field_id 标识哪块田，cell 是田块内的格子坐标）。
signal farm_cell_clicked(field_id: StringName, cell: Vector2i)

## 玩家在照料面板上选择了某种灵田照料模式（mode 为 GameEnums.FarmCareMode）。
## 监听者：GameManager；它校验并广播 farm_care_mode_changed。
signal farm_care_mode_requested(mode: int)

## 灵田照料模式发生变化。监听者：HUD 的 FarmCarePanel。
signal farm_care_mode_changed(mode: int)

## 灵田播种 / 照料 / 收获后的反馈快照（给 HUD 的 FarmCarePanel 显示）。
## 字段：action、crop_id、quality、watered、fertilized、amount、seed_return。
signal farm_care_feedback(info: Dictionary)

## 玩家请求拾取地面物品。监听者：GameManager（加入背包并广播界面）。
signal item_pickup_requested(item_id: StringName, amount: int)

## 田间某一格的作物状态发生变化（给作物显示层用）。
## crop_id 为空表示这个格子已经清空；stage 是生长阶段下标；mature 表示是否成熟。
signal farm_plot_changed(field_id: StringName, cell: Vector2i, crop_id: StringName, stage: int, mature: bool)

## 游戏流程阶段发生变化（由 GameManager 发出）。
signal game_phase_changed(phase: GameEnums.GamePhase)

## 游戏时间发生变化，或需要刷新时间显示时广播（由 GameManager 发出）。
## day：第几游戏日（从 1 开始）；shichen：0~11 的时辰序号；day_phase：昼夜阶段。
## 当前监听者：HUD 的时间显示；后续阶段的昼夜光照也会监听它。
signal time_changed(day: int, shichen: int, day_phase: GameEnums.DayPhase)

# ---------- 场景切换与加载（由 GameManager 请求，SceneRouter 执行） ----------

## 请求切换场景。监听者：SceneRouter。
signal scene_change_requested(scene_path: String)

## 场景开始加载。监听者：GameManager（用于进入 LOADING 阶段）等。
signal scene_load_started(scene_path: String)

## 场景加载进度（0.0 ~ 1.0）。监听者：加载页的进度条。
signal scene_load_progress_changed(progress: float)

## 新场景已经切换完成。监听者：GameManager（更新流程阶段）等。
signal scene_changed(scene_path: String)

## 场景加载失败。监听者：需要做错误处理的系统。
signal scene_load_failed(scene_path: String)

# ---------- 世界与房间（由世界管理器监听并执行） ----------

## 请求切换到一个房间（room_id 对应 RoomData.id）。
signal room_change_requested(room_id: StringName)

## 房间已就绪 / 切换完成（初始房间进入场景时也会广播一次）。
signal room_changed(room_id: StringName)

# ---------- 设置与音频 ----------

## 玩家修改了某个设置项。监听者：SettingsManager。
## key 为设置键名（见 SettingsManager.KEY_*）；value 为新值。
signal setting_change_requested(key: StringName, value: Variant)

## 设置已更新（已应用并保存）。监听者：SettingsScreen、AudioManager 等。
signal settings_changed(settings: SettingsData)

## 界面语言已切换。监听者：需要动态刷新文字的界面脚本。
signal language_changed(language: String)

## 请求播放背景音乐；track_id 为空表示停止当前音乐。监听者：AudioManager。
signal play_bgm_requested(track_id: StringName)

## 请求播放一次音效。监听者：AudioManager。
signal play_sfx_requested(sfx_id: StringName)

# ---------- 存档槽界面 ----------

## 请求把当前游戏进度保存到手动存档槽（1~3）。监听者：GameManager。
signal save_slot_requested(slot_id: int)

## 请求读取某个手动存档槽。监听者：GameManager。
signal load_slot_requested(slot_id: int)

## 请求删除某个手动存档槽。监听者：GameManager。
signal delete_slot_requested(slot_id: int)

## 存档槽内容发生变化（保存 / 删除）。监听者：主菜单、存档槽界面。
signal save_slots_changed
