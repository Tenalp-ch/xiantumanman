# 开发日志

## 2026-12-16 · P1 灵田照料（v0.7.0）：浇水 / 施肥 · 品质 · 新灵材 · 照料面板

> 本轮按用户要求不处理 Steam 上架步骤，继续推进 P1 经营内容。

### 本次交付

- **灵田照料逻辑**：
  - `FarmSystem` 的每个地块新增 `watered`、`fertilized`、`growth_bonus_shichen`；实际生长时间 = 已过时辰 + 额外生长时辰；
  - 新增 `water()` / `fertilize()`：每株作物各一次，返回是否成功与原因；空格子 / 重复照料会被拒绝；
  - 品质由照料标记推导：0 凡品、1 良品、2 上品（3 极品预留）；`get_plot_quality()` 与 `get_harvest_amount()` 提供纯计算，供 GameManager 与后续系统复用；
  - 收获返回品质与照料标记；旧存档缺少字段时按“未浇水 / 未施肥 / 无额外生长”恢复。
- **GameManager 接入**：
  - 新增 `FarmCareMode`（常规 / 浇水 / 施肥）与 `SignalBus.farm_care_mode_requested / farm_care_mode_changed / farm_care_feedback`；
  - 常规点击仍为空格播种、成熟收获；浇水 / 施肥模式只照料已有作物；
  - 浇水按 `BalanceTuning.water_growth_bonus_shichen` 推进生长；施肥校验并扣除 1 个灵肥；
  - 收获数量 = 基础数量 + 品质 × `quality_harvest_bonus_per_tier`；反馈通过结构化 action id 发给面板，不在 GameManager 拼接界面文字；
  - 新游戏 / 读档会把照料模式重置为常规并在新场景加载后广播；照料模式本身不写入存档。
- **HUD 照料面板**：
  - 新增 `FarmCarePanel`（右下角）：常规 / 浇水 / 施肥三个模式按钮、当前模式提示、最近一次照料反馈；按钮显示选中标记与灵肥数量；
  - 面板只发 `farm_care_mode_requested`、只监听 `farm_care_mode_changed / farm_care_feedback / inventory_changed / language_changed`，不直接读写 FarmSystem / 背包；
  - 背包面板新增 `ScrollContainer`，物品变多后可以在面板内滚动；主要 HUD 节点路径相应更新（测试助手已适配）。
- **新灵材与配置**：
  - 新增灵材「金露草」（4 时辰成熟）、「月华莲」（5 时辰成熟）及各自种子 / 收获物与占位图标；
  - 新增消耗品「灵肥」；新游戏模板加入两种新种子各 2 个与 5 个灵肥；
  - 占位图块集从 10 块扩充到 16 块（新增 6 个作物生长阶段）；`ItemDatabase` / `CropDatabase` 已登记新配置；
  - `BalanceTuning` 新增浇水 / 施肥额外生长时辰与每品质收获加成，默认浇水 +1 时辰、每品质 +1 份收获。
- **本地化**：
  - 新增新物品 / 作物名称与描述、照料面板标题、模式、提示、反馈模板与品质名称（凡品 / 良品 / 上品 / 极品）的中英翻译；
  - 照料反馈使用数量 / 作物 / 品质 id + 模板拼接，语言切换后会重建当前反馈文字。
- **测试（共 21 个）**：
  - 新增 `farm_care_ui_test`：模式按钮、灵肥数量、浇水 / 施肥 / 收获 / 缺肥 / 生长中反馈、语言切换和请求信号；
  - 扩充 `farm_system_test`：新作物与灵肥配置、浇水 / 施肥 / 品质 / 收获量公式、照料状态导出导入；
  - 扩充 `data_setup_test`：新调参字段、模板包含新种子与灵肥、所有作物收获物存在；
  - 扩充 `flow_test`：通过 HUD 切换照料模式、浇水 / 施肥反馈与灵肥扣除；在末尾手动读档后等待被照料的清心草成熟并收获，验证上品收获 4 份与存档恢复。

### 验证结果（Godot 4.8.stable，headless）

- `--import` 无错误；主场景 headless 启动 60 帧无错误 / 警告。
- 全量 21 个测试场景通过：`TIME_SYSTEM_TEST_OK`、`FARM_SYSTEM_TEST_OK`、`ARCHITECTURE_FOUNDATION_TEST_OK`、`ARCHITECTURE_RULES_TEST_OK`、`SYSTEMS_TEST_OK`、`PREFABS_TEST_OK`、`WORLD_MANAGER_TEST_OK`、`ENEMY_COMBAT_TEST_OK`、`SAVE_SYSTEM_TEST_OK`、`SETTINGS_AUDIO_TEST_OK`、`EFFECTS_TEST_OK`、`UI_WIDGETS_TEST_OK`、`PLATFORM_TEST_OK`、`FLOW_TEST_OK`、`SAVE_UI_TEST_OK`、`ACHIEVEMENT_UI_TEST_OK`、`LOCALIZATION_TEST_OK`、`INPUT_BINDINGS_TEST_OK`、`DATA_SETUP_TEST_OK`、`STEAM_ADAPTER_TEST_OK`、`FARM_CARE_UI_TEST_OK`。
- 流程测试新增确认：灵田照料模式切换、浇水、施肥、灵肥从 5 扣到 4、手动读档后品质字段恢复、上品清心草收获 4 份、照料品质反馈。
- 1280×720 布局检查：背包面板 300×312（内部滚动区 268×254，9 件测试物品时内容高 525，可滚动）；照料面板 390×252（最小 390×177）；两个面板均完整显示且不重叠。
- 已知测试提示：`flow_test` 退出时仍会报告 `1 ObjectDB instance was leaked`（单个 RefCounted，退出码 0，断言全部通过）。

### 已知限制 / 下一步

- 品质目前只影响收获数量；**物品级品质**（同一物品的不同品质、进入炼丹 / 出售价格与成功率）尚未实现。
- 浇水是免费的，暂时没有洒水壶 / 水源 / 体力等约束；施肥只有一次性消耗品「灵肥」，尚无购买 / 生产来源。
- 作物图块目前只显示生长阶段，浇水 / 施肥 / 品质通过右下角面板反馈查看，没有单独的田间湿土 / 品质徽章图层。
- 灵兽协助照料、灵兽养殖、炼丹与出售仍未开始。
- Steam 上架相关步骤按要求暂不处理。

## 2026-12-16 · 收尾功能（v0.6.0）：存档/成就界面 · 本地化 · 改键 · 对象池 · 示例战斗 · Steam 适配器

### 本次交付

- **手动存档 / 读档界面**：
  - 新增 `SaveSlotRow` / `SaveLoadPanel`（主菜单与暂停菜单共用），可显示 3 个手动槽的空 / 损坏 / 摘要状态；
  - 主菜单「读取存档」只在存在手动存档时显示；暂停菜单「存档 / 读档」可保存、读取、删除；
  - 覆盖保存、游戏内读档、删除都有 `ConfirmDialog` 二次确认；保存 / 删除后通过 `SignalBus.save_slots_changed` 刷新界面；
  - `GameManager` 的手动保存只在 `PLAYING / PAUSED` 生效；读档会解除暂停、停止对话并按存档房间恢复。
- **成就提示与列表**：
  - 新增 `AchievementData`、`AchievementDatabase` 与三条成就配置（`first_plant`、`first_harvest`、`first_dialogue`），由 `ConfigDB` 统一索引；
  - HUD 增加 `AchievementToast`（队列提示，自动隐藏）；主菜单右上角「成就」按钮打开 `AchievementListPanel`；
  - Platform 仍只负责解锁与广播，UI 完全通过 `achievement_unlocked` 与 `language_changed` 信号刷新。
- **本地化（简体中文 / English）**：
  - 新增 `Localization` Autoload 与 `localization/translations.json`；以中文源文本为 key，支持 `t()`、语言切换与 `SignalBus.language_changed`；
  - 静态 Label / Button 在加入场景树时自动绑定源文本；HUD 时间、背包、对话框、存档槽、成就、按键面板等动态文本在语言切换后重建 / 刷新；
  - 设置界面增加「语言」下拉（简体中文 / English）；测试覆盖翻译键完整性、静态 / 动态文本与设置页切换。
- **按键重绑定**：
  - `SettingsData.input_bindings` 保存动作 → 物理键码；`SettingsManager` 负责校验、持久化与重建 InputMap（保留方向键副键、处理重复键）；
  - 设置界面新增「按键设置」与 `KeyBindingsPanel`，支持点击捕获、Esc 取消、冲突提示、恢复默认；可改动作集中在 `GameConstants.REBINDABLE_INPUT_ACTIONS`。
- **伤害数字对象池化**：
  - `ObjectPool` 改为 Node2D 基类，可挂在角色 `DamageAnchor`（Marker2D）下并继承世界变换；
  - `VfxSpawner` 为每个锚点按需创建对象池，`DamageNumber` 淡出后发 `animation_finished` 归还，不再自动销毁；
  - `DamageNumber.show_damage()` / `on_pool_released()` 支持复用；`effects_test` 验证激活 / 空闲数量、隐藏与再次复用。
- **调参资源与新游戏模板**：
  - 新增 `BalanceTuning` + `data/tuning/balance_tuning.tres`（打坐快进时辰、兜底初始种子数量）；
  - 新增 `NewGameTemplate` + `data/templates/new_game_template.tres`（初始物品、默认选中种子、初始房间、剧情标记）；
  - `GameManager._prepare_new_run()` 改为从模板读取初始数据，模板缺失时回退按作物发放种子；`SaveData.flags` 与本局标记打通；`GameManager` 增加只读调参 / 模板访问器供测试检查。
- **示例战斗接入主流程**：
  - 新增 `RoomPortal` + `scenes/world/room_portal.tscn`；洞天前庭 `PortalToArena` 指向 `test_arena`，测试场地 `PortalToCourtyard` 返回 `courtyard`；
  - `GameManager` 支持 `room:<room_id>` 交互前缀并请求房间切换；
  - 玩家新增预置 `AttackHitbox`、`AttackActiveTimer` / `AttackCooldownTimer`，鼠标左键按 `basic_strike` 发动普通攻击；玩家死亡后停止操作并请求显示现有失败结算弹窗；
  - 示例灵兔被击败后隐藏并关闭受击检测；流程测试新增传送门到达 / 返回验证，敌人测试新增玩家普通攻击命中验证。
- **Steam 适配器与本地回退**：
  - 新增 `SteamPlatformAdapter`：通过 `Engine.has_singleton("Steam")` 检测 GodotSteam，`steamInitEx()` 状态为 0 才启用；
  - 成就走 `setAchievement / getAchievement / storeStats`，云存档走 `fileWrite / getFileSize / fileRead`；所有外部调用均为动态 `call()`，缺少插件时项目仍可解析运行；
  - `Platform` 启动时优先尝试 Steam，失败回退 `LocalPlatformAdapter`；`steam_adapter_test` 使用假 Steam 后端验证成就去重、storeStats、云文件上传下载、初始化失败与无插件回退。
- **测试（共 20 个）**：
  - 新增 `save_ui_test`、`achievement_ui_test`、`localization_test`、`input_bindings_test`、`data_setup_test`、`steam_adapter_test`；
  - 扩充 `effects_test`（对象池）、`enemy_combat_test`（玩家攻击）、`flow_test`（手动存档 / 读档、示例战斗场地到达与返回）；相关测试使用独立设置 / 存档 / 平台目录。

### 验证结果（Godot 4.8.stable，headless）

- 全量 20 个测试场景通过：`TIME_SYSTEM_TEST_OK`、`FARM_SYSTEM_TEST_OK`、`ARCHITECTURE_FOUNDATION_TEST_OK`、`ARCHITECTURE_RULES_TEST_OK`、`SYSTEMS_TEST_OK`、`PREFABS_TEST_OK`、`WORLD_MANAGER_TEST_OK`、`ENEMY_COMBAT_TEST_OK`、`SAVE_SYSTEM_TEST_OK`、`SETTINGS_AUDIO_TEST_OK`、`EFFECTS_TEST_OK`、`UI_WIDGETS_TEST_OK`、`PLATFORM_TEST_OK`、`FLOW_TEST_OK`、`SAVE_UI_TEST_OK`、`ACHIEVEMENT_UI_TEST_OK`、`LOCALIZATION_TEST_OK`、`INPUT_BINDINGS_TEST_OK`、`DATA_SETUP_TEST_OK`、`STEAM_ADAPTER_TEST_OK`。
- `--import` 无错误；主场景启动与房间切换无错误。
- 1280×720 布局检查：主菜单面板 690 高、设置面板 642、按键面板 666、成就列表 549、存读档面板 566，均可完整显示；暂停菜单 445。
- 流程测试覆盖启动 → 主菜单（设置 / 制作名单 / 手动存读档）→ 新游戏 → 种植收获 → 打坐 → 夜晚 → 暂停 / 恢复 → 自动存档 → 继续 → NPC 对话 → 成就解锁检查 → 自动 / 手动存读档 → 传送到试炼场并返回；成就列表、语言切换、按键设置由各自的 UI 测试覆盖。
- 已知测试提示：`flow_test` 退出时 Godot 报告 `1 ObjectDB instance was leaked`（单个 RefCounted，退出码为 0，全部断言通过）；其余 19 个测试无该提示，后续再排查。

### 已知限制 / 下一步

- **Steam 真机未验证**：当前环境没有安装 GodotSteam / Steam 客户端 / App ID；适配器逻辑由假后端测试，真实联调（初始化、成就上报、Steam Cloud 读写）需接入插件后补测。
- **正式素材未替换**：玩家、灵兔、传送门、图标与音频仍为占位资源。
- **示例战斗仍是最小闭环**：没有攻击动画、血条、受击硬直、掉落结算、战斗 BGM；玩家失败弹窗不切换 `GamePhase.RESULT`，也不会阻止时间继续流动。
- **云同步**：自动上传 / 下载、冲突策略与云存档 UI 尚未接入。
- **内容进度**：P1 的灵兽、炼丹、出售与 P2 的正式探索战斗内容未开始；当前重点是架构与收尾基础能力。
- 下一步建议：回到 P1 经营内容；或在发布前安装 GodotSteam 做真机联调，并替换正式美术 / 音频。

## 2026-12-15 · 架构补全（v0.5.0）：基础设施 · 通用模块 · 存档/设置/音频 · 对话与平台

### 本次交付

- **基础设施与数据层**：
  - 补齐 `scripts/utils/`（数学、集合、格子、调试）与 `scripts/core/`（常量、枚举、昼夜色板、`ObjectPool`）；
  - 补齐数据 Resource：`ItemData`、`CropData`、`EnemyData`、`SkillData`、`EffectData`、`DropTable`、`DropEntry`、`DialogueData`、`QuestData`、`QuestObjective`、`RoomData`、`SaveData` 等，以及 9 类 `*Database` 清单（脚本统一放在 `scripts/data/databases/`，由 `ConfigDB` 启动时加载并校验）；
  - 示例配置：2 种灵材与 4 件物品、示例敌人/技能/效果/掉落表/对话/任务、2 个房间元数据。
- **公共底座与通用模块**：
  - 基类：`ActorBase`、`InteractableBase`、`PopupBase`、`StateBase`、`StateMachine`；
  - 组件：`HealthComponent`、`HitboxComponent`、`HurtboxComponent`、`InteractionComponent`、`PickupComponent`；
  - 纯逻辑系统：`TimeSystem`、`StatSystem`、`DamageSystem`、`InventorySystem`、`FarmSystem`、`LootSystem`、`QuestSystem`、`DialogueSystem`；
  - 预制体：角色骨架、纯表现实体、可交互物模板；示例敌人（灵兔）与测试场地；地面拾取物；
  - 世界/房间：`MapState`、`Room`、`WorldManager` 与房间切换，初始房间会广播 `room_changed`；
  - 通用界面/表现：`ConfirmDialog`、`ResultPopup`、`ItemIcon`、`HudSlot`、对话框、伤害数字与 `VfxSpawner`（挂在角色预置的 `DamageAnchor` 上）。
- **存档系统**：
  - `SaveManager` + `SaveData`：自动槽 0 + 手动槽 1~3；版本号、保存时间、背包、选中种子、灵田、任务状态、房间 id + 出生点 id；
  - 返回主菜单 / 退出时自动存档；主菜单「继续游戏」恢复时间、背包、作物与房间；自动槽与手动槽的读写/最近存档/删除均有测试；
  - 暂不存玩家生命等战斗状态，手动存档/读档界面尚未实现。
- **设置与音频**：
  - `SettingsData` + `SettingsManager`：音量、全屏、语言字段；`user://settings.tres` 持久化；设置请求与变更通过 `SignalBus`；
  - `AudioManager`：Master / Music / SFX 总线、BGM / 音效请求、设置音量联动；
  - 主菜单新增「设置」「制作名单」页面；设置页提供三条音量滑条与全屏开关；
  - 新增占位 BGM（菜单、洞天）与 4 个占位音效（按钮、播种、收获、拾取），曲目映射在 `data/config/audio/audio_library.tres`。
- **对话、NPC 与示例剧情**：
  - `DialogueSystem` 接入 GameManager，事件转发到 HUD 的 `DialogueBox`；
  - 洞天前庭新增示例 NPC「大能元神」（占位灵体图），点击后播放 `mentor_intro` 三段对话；对话通过鼠标点击或空格/回车推进；
  - 对话框显示时全屏拦截鼠标，避免误点灵田 / 按钮。
- **平台适配与示例成就**：
  - 新增 `PlatformAdapter` 接口、`LocalPlatformAdapter` 本地回退与 `Platform` Autoload；
  - 成就保存在 `user://platform/achievements.json`；云存档本地回退目录为 `user://platform/cloud_saves/`；支持上传 / 下载；
  - 示例成就：`first_plant`、`first_harvest`、`first_dialogue`，由 GameManager 通过 `SignalBus.achievement_unlock_requested` 请求；
  - 新增 `SaveManager.upload_slot_to_cloud / download_slot_from_cloud` 包装，并在测试中验证了「存档 → 上传 → 删除本地 → 云下载 → 读回」；
  - 当前没有接入 GodotSteam 插件 / Steamworks，所以 Steam 适配器、成就展示 UI、自动云同步与冲突策略留待 P4。
- **测试**：
  - 新增或扩充的测试场景：`architecture_foundation_test`、`architecture_rules_test`、`systems_test`、`prefabs_test`、`world_manager_test`、`enemy_combat_test`、`save_system_test`、`settings_audio_test`、`effects_test`、`ui_widgets_test`、`platform_test`、`flow_test`；
  - 设置 / 存档 / 平台测试使用独立测试目录，不污染真实存档、设置或成就；流程测试覆盖设置页、制作名单页、NPC 对话与成就解锁。

### 验证结果（Godot 4.8.stable，headless）

- 全量 14 个测试场景通过：`TIME_SYSTEM_TEST_OK`、`FARM_SYSTEM_TEST_OK`、`ARCHITECTURE_FOUNDATION_TEST_OK`、`ARCHITECTURE_RULES_TEST_OK`、`SYSTEMS_TEST_OK`、`PREFABS_TEST_OK`、`WORLD_MANAGER_TEST_OK`、`ENEMY_COMBAT_TEST_OK`、`SAVE_SYSTEM_TEST_OK`、`SETTINGS_AUDIO_TEST_OK`、`EFFECTS_TEST_OK`、`UI_WIDGETS_TEST_OK`、`PLATFORM_TEST_OK`、`FLOW_TEST_OK`。
- 流程测试确认：启动 → 主菜单 → 设置/制作名单返回 → 新游戏 → 移动 → 灵田/背包 → 打坐 → 夜晚 → 暂停/恢复 → 返回主菜单自动存档 → 继续游戏 → NPC 对话 → 成就解锁。
- `--import` 无错误；主场景无头运行无错误 / 警告。
- 两个负向用例（状态机缺失状态、空对话数据）按预期输出警告，但测试进程退出码为 0。

### 已知限制 / 待反馈

- **Steam 真实接入未做**：本地回退已真实可用，但 Steam 成就 / Steam Cloud / Overlay 需要后续安装 GodotSteam 并实现 `SteamPlatformAdapter`。
- **手动存档界面未做**：手动槽 API 已可用，但暂停菜单 / 主菜单还没有存档槽列表 UI。
- **语言**：设置里有 `language` 字段，但还没有英文翻译与切换控件；当前界面与数据仍是简体中文。
- **按键重映射**：还没有开始；当前只有默认 WASD / Esc / 鼠标操作。
- **成就展示**：解锁只在本地文件与 `achievement_unlocked` 信号中发生，还没有成就弹窗 / 列表界面。
- **战斗内容**：示例灵兔与测试场地没有放进主流程；洞天里目前只有大能元神对话示例，没有正式战斗。
- **性能优化**：`ObjectPool` 已实现并测试；伤害数字目前按锚点即时创建、淡出后自动销毁，尚未池化。
- **音频 / 美术**：目前全部是占位素材；`data/tuning/` 与 `data/templates/` 仍为后续数值调参与新游戏模板保留。
- 对话内容暂不入存档；游戏时间在对话期间仍会流动，且玩家仍可用键盘移动（鼠标点击会被对话框拦截）。

### 下一步建议

- 方案 A（推荐）：先做**手动存档 / 读档界面**与成就提示 UI，让现有存档和平台能力真正进入玩家操作流程；
- 方案 B：回到 P1 内容，补灵田照料、灵兽、炼丹与出售；
- 正式进入 P4 时：接入 GodotSteam / Steamworks、实现 `SteamPlatformAdapter`，再做简体中文 + 英文文本与导出。

## 2026-12-15 · P1 第三步（v0.4.0）：灵田种植 + 背包最小闭环

### 本次交付

- **数据层与 ConfigDB（首次接入）**：
  - 新增 `ItemData`、`CropData` 两个 Resource 类，以及 `ItemDatabase`、`CropDatabase` 两份清单资源；
  - `autoload/ConfigDB.gd` 注册为 Autoload（顺序：SignalBus → ConfigDB → GameManager → SceneRouter），启动时加载 `data/config/databases/` 下的物品总表与作物总表，按 id 提供只读查询，并在加载时检查重复 id、缺失物品、空阶段图块等问题；
  - 新增 2 种灵材、4 件物品、4 个占位图标：
    - 灵草：种子 → 2 个时辰成熟 → 收获灵草 ×2 + 返还种子 ×1；
    - 清心草：种子 → 3 个时辰成熟 → 收获清心草 ×2 + 返还种子 ×1。
- **背包最小闭环**：
  - 新增 `InventorySystem`（纯逻辑）：记录物品 id → 数量与当前选中种子，由 GameManager 持有；
  - 新增 HUD 左下角 [背包面板](C:/projects/xiantumanman/scenes/ui/inventory_panel.tscn)：监听 `SignalBus.inventory_changed`，动态显示物品按钮；
  - 点击种子按钮可切换“当前播种种子”（选中项带 ▶ 标记，数量为 0 的种子与普通材料显示为禁用）；
  - 新游戏为每种已配置作物发放 4 个种子，并默认选中第一种作物的种子；种子消耗 / 收获入包后界面自动刷新。
- **灵田**：
  - 新增 `FarmSystem`（纯逻辑）：按“全局累计时辰”记录每格作物、播种时辰与当前阶段；跨日不清零；
  - 整片灵田只用 **一个** `FarmField`（Area2D）接收点击，换算成田块内格子后发出 `farm_cell_clicked`；没有为每个格子创建节点；
  - 点击规则：空格子播种当前选中的种子；成熟作物收获；未成熟作物暂不处理（浇水 / 施肥下一步加入）；
  - 新增房间里的 `Crops`（TileMapLayer，z = -82）作为作物显示层：监听 `farm_plot_changed`，用 `CropData.stage_tiles` 在共享 TileSet 中切换生长阶段图块；
  - 作物生长由 GameManager 在 `time_changed` 时刷新，所以打坐快进 6 个时辰也会让作物一起长大 / 成熟；暂停与菜单阶段停止；
  - 占位图块集从 4 块扩展到 10 块（地形 4 + 两种作物 × 3 个生长阶段），TileSet、房间与所有现有图块坐标保持兼容。
- **鼠标层级与交互安全**：
  - HUD 顶部信息面板与背包面板使用默认 STOP 鼠标过滤，挡住其下方的世界点击；HUD 根节点与布局容器为 IGNORE，空白处点击仍落到世界；
  - 玩家节点设置 `input_pickable = false`，避免角色自己挡住灵田 / 蒲团的点击拾取；
  - 自动化测试里新增真实输入链路测试：用 `Viewport.push_input` 真实点击背包种子按钮和灵田格子（走 GUI 拦截 + 物理拾取完整流程），而不只是直接触发信号。
- **自动化测试**：
  - 新增 `tests/farm_system_test.tscn` / `farm_system_test.gd`：检查 ConfigDB 数据、背包增减/选中、灵田生长阶段、未成熟不可收获、成熟收获与清空；
  - `tests/flow_test.tscn` 新增：背包界面显示种子、真实鼠标点击切换种子、播种、种子扣减、打坐催熟、收获入包、真实鼠标点击灵田播种；
  - `tests/time_system_test.tscn` 新增累计时辰计数检查（`get_total_shichen_count()`）。

### 验证结果（Godot 4.8.stable，headless）

- `tests/farm_system_test.tscn`：`FARM_SYSTEM_TEST_OK`。
- `tests/time_system_test.tscn`：`TIME_SYSTEM_TEST_OK`。
- `tests/flow_test.tscn`：`FLOW_TEST_OK`
  - 既有链路（启动 → 菜单 → 游戏 → 移动 → 打坐 → 夜晚/暂停）全部通过；
  - 背包种子按钮显示正常；真实鼠标点击第二个种子按钮可切换当前种子；
  - 播种后种子数量 4 → 3，作物图层在 (53, 29) 出现清心草幼苗图块；
  - 打坐快进 6 个时辰后清心草（3 时辰成熟）进入成熟阶段图块；
  - 收获后作物图块被清除，背包出现「清心草 ×2」，种子数量回到 4；
  - 真实鼠标点击灵田另一个格子可以再次播种（屏幕坐标由相机变换实时计算）；
  - 暂停、继续、返回主菜单等原有测试保持通过。
- `--import` 无错误。

### 已知限制 / 待反馈

- 浇水、施肥、作物品质与生长加速尚未实现；目前灵田照料只有“点击播种 / 成熟后点击收获”。
- 灵兽、炼丹、出售、存档与夜间专属内容仍未实现。
- 背包面板按当前 4 件物品设计的固定大小（约 302×312，左下角），以后物品变多会需要扩大或增加滚动；如果你换成不同字体的美术，告诉我，我调整布局。
- 起始种子数量（每种 4 个）、生长时辰（2 / 3 个时辰）、收获与返还数量都是占位数值，可在 `.tres` 里直接改；如果整体数值不合理，告诉我。
- 背包、灵田状态目前只存在于本局内存中，尚未接入存档。

### 下一步建议（P1-4）

- 方案 A（推荐）：灵田照料与品质——浇水、施肥、品质等级、更多灵材与对应图块；让“半自动种植 + 可选照料”完整成立。
- 方案 B：灵兽养殖——灵兽产出材料，并让功能型灵兽协助浇水 / 施肥。
- 之后再做炼丹、出售与存档。

## 2026-12-15 · P1 第二步（v0.3.0）：暂停 · 昼夜视野 · 打坐 · 16×16 图块

### 本次交付

- **Esc 暂停**：
  - HUD 在 PLAYING 阶段监听 Esc，发出 `pause_requested`；
  - `GameManager` 切到 PAUSED、关闭时间推进并暂停整个场景树；
  - 暂停菜单（`scenes/game/popups/pause_menu.tscn`，`process_mode = WHEN_PAUSED`）显示「继续游戏 / 返回主菜单」；
  - 暂停时再按 Esc 或点击「继续游戏」恢复；点击「返回主菜单」会先解除场景树暂停，再切换场景。
- **昼夜视野**：
  - 房间新增 `DayNight`（CanvasModulate），按昼夜阶段调整世界环境色；
  - 玩家新增 `NightLight`（PointLight2D），黄昏微亮、夜晚照亮玩家周围一圈；
  - 环境色与光源能量统一由 `scripts/core/day_night_palette.gd` 提供，后续可在一处调整明暗。
- **洞天内打坐**：
  - 新增 `InteractableBase`（`Area2D`）：左键点击时发出 `SignalBus.interact_requested(interaction_id)`；
  - 洞天房间新增蒲团 `MeditationSpot`（interaction_id = "meditate"），点击后由 `GameManager` 调用 `TimeSystem.skip_shichen(6)` 快进 6 个时辰；
  - 打坐会正常跨日；HUD 与昼夜光照同步更新。
- **图块尺寸改为 16×16**（按要求）：
  - 占位图块集重绘为 4 格横排、每格 16×16；TileSet 的 `tile_size` 为 16×16，岩壁碰撞半格为 8；
  - 洞天前庭按 16px 图块重建：120×68 格 = 1920×1088 像素；包含 2 格厚岩壁、两根 4×4 石柱、12×6 格灵田预留区、随机分布（固定种子）的灵花；
  - 为保持原有屏幕比例与手感：房间相机 `zoom = (2, 2)`；玩家占位图恢复 1 倍缩放（32×32）；碰撞圆半径 12 → 6；默认移动速度 220 → 110。
- **自动化测试更新**：
  - `tests/flow_test.tscn` 新增：黎明光照、16×16 图块、暂停菜单、Esc 暂停/恢复、时间冻结、继续按钮、返回主菜单按钮、打坐快进、黄昏/夜晚光照检查等；
  - `tests/time_system_test.tscn` 新增：打坐快进 6 / 12 个时辰与跨日、信号次数检查。

### 验证结果（Godot 4.8.stable，headless）

- `tests/time_system_test.tscn`：`TIME_SYSTEM_TEST_OK`。
- `tests/flow_test.tscn`：`FLOW_TEST_OK`
  - 启动页 → 主菜单 → 游戏主场景；
  - 初始时间「第 1 日 · 卯时 · 黎明」，初始环境光为黎明、玩家光源关闭；
  - 图块尺寸为 16×16，岩壁碰撞对齐、草地无碰撞；
  - 玩家向右移动，相机跟随；
  - 点击蒲团 → 「第 1 日 · 酉时 · 黄昏」，环境光与光源切到黄昏；
  - 加速时间到夜晚 → 环境光与玩家光源切到夜晚；
  - Esc 暂停：场景树暂停、阶段 PAUSED、暂停菜单显示、时间冻结；
  - 暂停中再按 Esc 恢复；再次暂停点「继续游戏」恢复；再暂停点「返回主菜单」回到菜单并保持未暂停。
- `--import` 无错误。

### 已知限制 / 待反馈

- 夜间专属内容（仅在夜晚出现的妖兽、灵兽、灵植）尚未实现。
- 夜晚亮度、玩家照亮半径、黄昏/夜晚颜色是占位参数；实际观感需要你在编辑器里运行后反馈，我再微调 `DayNightPalette` 和 `NightLight` 的 `texture_scale`。
- 暂停菜单目前只有「继续游戏」「返回主菜单」，设置与退出功能后续再补。
- 灵田目前仍只是视觉预留区，不能播种 / 生长 / 收获；灵兽、炼丹、出售、外出历练均未实现。
- 打坐快进目前只推进时间（没有修为收益、没有动画）；距离限制和只能在洞天内进行由“蒲团只放在洞天里”保证，后续可接入通用交互范围系统。
- 占位图块、玩家、蒲团仍为占位美术；中文字体仍使用系统字体。

### 下一步建议（P1-3）

- 灵田种植与背包最小闭环：灵田格子状态、种子、播种 / 生长 / 收获、背包显示。
- 随后做灵兽养殖与炼丹、出售，逐步完成洞天经营主循环。

## 2026-12-15 · P1 第一步（v0.2.0）：十二时辰 + 洞天前庭

### 本次交付

- **十二时辰时间系统**（`scripts/systems/time_system.gd`）：一日 12 时辰 = 现实 12 分钟，每时辰 60 秒；新游戏从第 1 日卯时开始；顺序为卯、辰、巳、午、未、申、酉、戌、亥、子、丑、寅。
- **昼夜分段**：卯 = 黎明；辰～申 = 白昼；酉 = 黄昏；戌～寅 = 夜晚。
- **时间只在 PLAYING 阶段推进**：由 `GameManager` 每帧调用时间系统；主菜单、加载、非游戏阶段自动停止。
- **时间 HUD**：顶部新增时间面板，显示「第 X 日 · 某时 · 昼夜阶段」；监听 `SignalBus.time_changed` 更新，不每帧轮询。
- **正式 TileMapLayer 洞天前庭**：
  - 占位图块集 `assets/tiles/placeholder_tileset.svg` + `assets/tiles/tileset.tres`（32×32 图块：草地、灵田、岩壁、灵花；岩壁带碰撞）。
  - 房间 `scenes/world/rooms/room_courtyard.tscn`：Ground / Soil / Decal / Wall 四个 TileMapLayer，共享同一个 TileSet；房间 60×34 格；包含 12×6 格灵田预留区和两根石柱。
  - `scenes/world/world.tscn` 改为房间容器，实例化洞天前庭。
- **相机方案更新**：玩家场景移除内嵌 Camera2D，改用 RemoteTransform2D 自动跟随房间根节点下带 limits 的 Camera2D；代码不写 position，每个房间可以有自己的镜头范围。
- **测试**：
  - `tests/flow_test.tscn` 新增时间 HUD 初始化、房间相机生效与跟随、岩壁碰撞对齐、时间推进驱动 HUD 更新的检查；
  - 新增 `tests/time_system_test.tscn`，验证时辰边界、黄昏/夜晚分段和跨日。

### 验证结果（Godot 4.8.stable，headless）

- `tests/flow_test.tscn`：`FLOW_TEST_OK`
  - 启动页 → 主菜单 → 游戏主场景；
  - 时间 HUD 初值为「第 1 日 · 卯时 · 黎明」；
  - 岩壁图块内部有碰撞、草地格没有碰撞；
  - 玩家向右移动成功，相机跟随玩家；
  - 加速时间后 HUD 更新为「第 1 日 · 辰时 · 白昼」。
- `tests/time_system_test.tscn`：`TIME_SYSTEM_TEST_OK`（同一时辰内不发信号、跨时辰进入白昼/黄昏/夜晚、720 秒后进入第 2 日卯时）。
- 本轮修改后 `--import` 无脚本/资源报错。

### 已知限制（下一步继续）

- 夜晚目前只体现在 HUD 文字上，**视野受限与夜间专属内容尚未实现**。
- 洞天内打坐 / 休息快进 6 个时辰尚未实现。
- 灵田目前只是视觉占位，不能播种 / 生长 / 收获；灵兽、炼丹、出售、灵兽帮忙干活均未实现。
- Esc 暂停菜单尚未实现；HUD 仍保留临时的「返回主菜单」按钮。
- 图块和玩家图仍是占位美术；中文字体仍是系统字体。

### 下一步（P1-2）建议

- Esc 暂停菜单（时间自动冻结、继续 / 返回主菜单）。
- 昼夜光照与夜晚视野（CanvasModulate + 玩家光源），接入 TimeSystem 的昼夜阶段。
- 洞天内「打坐 / 休息」交互：只在洞天内可用，快进 6 个时辰。
- 之后进入灵田种植 / 收获与背包。

## 2026-12-15 · 第 0 阶段（P0）：项目地基完成

### 本次交付

- 完成 12 轮需求问答，结论记录在 `docs/DESIGN.md`。
- 按确认后的架构整理项目：清理空占位文件，建立目标目录结构。
- 实现可运行闭环：启动页 → 自动进入主菜单 → 点击开始新游戏 → 加载页 → 测试房间 → 返回主菜单 → 退出游戏。
- 玩家角色用 WASD / 方向键移动（`ActorBase` + `Player`），支持墙体与石头碰撞、相机跟随、Y 排序占位。
- 新增自动加载：`SignalBus`、`GameManager`、`SceneRouter`。
- 新增核心常量与枚举：`GameConstants`、`GameEnums`，以及全局主题与中文字体（系统字体占位方案）。
- 新增开发自检：`tests/flow_test.tscn`（端到端冒烟测试）。

### 验证结果（Godot 4.8.stable）

- `godot --headless --path . --import`：资产导入无报错。
- `tests/flow_test.tscn` 运行通过，输出 `FLOW_TEST_OK`：
  - 启动页计时结束后自动进入主菜单；
  - 点击「开始新游戏」后进入游戏主场景；
  - 模拟按住向右动作，玩家从 x = 0.0 移动到 x = 80.7；
  - 点击 HUD「返回主菜单」后回到主菜单；
  - 加载页在切换完成后被正确销毁。
- 主场景 headless 启动 600 帧无报错。

### 已知占位与限制（将在后续阶段处理）

- 测试房间的地面、墙、石头是 `Polygon2D` 占位，不是最终 `TileMapLayer` 地形（P1 替换）。
- 主菜单暂时只有「开始新游戏」「退出游戏」；「继续游戏」「设置」「制作名单」等功能实现后加入。
- 还没有存档、十二时辰时间、灵材种植、灵兽养殖、炼丹、出售、外出历练等玩法。
- 中文暂时使用系统字体（微软雅黑等）；正式上架前替换为随游戏分发的可商用字体。
- Steam 成就、云存档、多语言尚未接入（P4 处理）。

### 下一阶段（P1）建议

- 十二时辰时间系统：一天 12 个时辰 = 现实 12 分钟，夜晚视野受限。
- 用 `TileMapLayer` 搭建正式的洞天分区场景，替换 P0 测试房间。
- 接入时间 HUD 与洞天种植 / 养殖的占位交互，逐步形成经营主循环。
