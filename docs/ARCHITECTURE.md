# xiantumanman 项目架构设计

> 引擎：Godot 4.8 Stable ｜ 语言：GDScript ｜ 目标平台：Steam（Windows 优先）  
> 版本：v1.7（灵田照料） ｜ 确认日期：2026-12-15 ｜ 最近更新：2026-12-16  
> 状态：核心架构、收尾界面与 P1 灵田照料已落地；后续重点为 P1 灵兽 / 炼丹 / 出售内容、正式素材与 Steam 真机联调。

## 1. 项目目标

- 使用 Godot 4.8 + GDScript 开发一款 2D 像素风格、可上架 Steam 的中大型游戏。
- 三大核心要求：**运行高性能、功能高扩展性、代码高可维护性**。
- 项目作者为零基础，不阅读、不修改、不调试 GDScript：
  - AI 负责全部 `.tscn` 节点树与 GDScript 代码；
  - 作者负责确认需求、在编辑器里调整 UI 容器布局、替换美术/音频资源、按清单做少量编辑器设置；
  - 所有代码必须带详细中文注释；每个阶段按「设计思路 → 完整代码 → 调用/修改说明」交付，并列出需要手动完成的编辑器操作。

## 2. 技术栈与硬性规则

### 2.1 技术栈

| 项目 | 约定 |
|---|---|
| 引擎 | Godot 4.8 Stable（Forward Plus；像素风格渲染设置按实际需求在项目中配置） |
| 语言 | GDScript，静态类型注解尽可能完整 |
| 场景 | `.tscn`，由 AI 生成；同一场景内用 `unique_name_in_owner` + `%节点名` 引用 |
| 数据/配置 | `Resource` 子类 + `.tres` 实例 |
| 存档 | `SaveData` Resource 序列化到 `user://` |
| 地形 | `TileMapLayer` + 共享 `TileSet` |
| 编辑器插件 | `addons/TileMapDual`（仅辅助画地形，不承载玩法） |
| 发布 | Godot 导出预设 → Steam（Windows 优先） |

### 2.2 硬性规则（来自 SKILL.md，违反即返工）

| # | 规则 | 在本项目中的执行方式 |
|---|---|---|
| 1 | 禁止使用 `TileMap` 节点 | 所有地形使用 `TileMapLayer`，每层一个节点，同房间兄弟层共享同一个 `TileSet` |
| 2 | 禁止用 `get_parent()` / `get_node("../../")` 跨系统传数据 | 事件与状态变化只走 `SignalBus`；跨场景引用用 `@export`、Resource 或 id；同场景用 `%唯一名` |
| 3 | 禁止在 `_process` 中轮询 UI 或玩家状态 | HUD、弹窗监听信号；只有移动、加载器内部状态等确需每帧的逻辑才使用 `_process` / `_physics_process` |
| 4 | 禁止为物品/实体/地块实例化节点来存数据 | 配置与存档用 `Resource`；运行期地块状态用独立数据结构；节点只负责表现 |
| 5 | `CharacterBody2D` 禁止直接改 `position` | 统一在 `ActorBase` 中使用 `velocity` + `move_and_slide()` |
| 6 | 运行时 `TileData` 只读，禁止 `set_custom_data()` 改状态 | 地块状态的读写放在 `map_state.gd` 等独立数据结构；`_tile_data_runtime_update()` 仅用于显示更新 |
| 7 | 生成任何 4.8 API 调用前必须验证签名 | 编码前查官方文档 / changelog；不确定的 API 不写入代码 |
| 8 | 代码中禁止写 `position` / `size` / `custom_minimum_size` / `anchor_*` / `offset_*` 赋值 | 布局只在 `.tscn` 中配置；动态生成物的落点由场景预置挂点 / 出生点决定 |
| 9 | 代码中禁止 `add_theme_font_size_override` / `add_theme_color_override` | 样式统一配置在 `assets/themes/theme.tres` |
| 10 | 禁止在预制体脚本中运行时修改 `z_index` | `z_index` 是场景配置，使用固定区间（见第 7 节） |
| 11 | 禁止用 `z_index = int(global_position.y)` 替代 Y-sort | Y 排序由 `YSortRoot`（`y_sort_enabled`）负责，不参与 Y 排序的对象使用固定 z 区间 |

## 3. 架构总览

### 3.1 分层

```text
┌──────────────────────────────────────────────────────────┐
│ 表现层   scenes/ + scripts/{actors,ui,world,effects,...}  │  显示、动画、接收输入
├──────────────────────────────────────────────────────────┤
│ 逻辑层   scripts/{systems,components,base}                │  数值、伤害、背包等规则计算
├──────────────────────────────────────────────────────────┤
│ 数据层   scripts/data（类定义）+ data/（.tres 数据实例）   │  配置表、地图元数据、存档结构
├──────────────────────────────────────────────────────────┤
│ 全局层   autoload/（常驻服务）+ SignalBus（事件总线）      │  流程、切场景、存档、音频、配置索引
└──────────────────────────────────────────────────────────┘
```

- **表现层 = 演员**：玩家、敌人、HUD 负责显示和动画，本身不做规则计算。
- **逻辑层 = 后台**：数值计算、伤害结算、背包堆叠等规则都在这里。
- **数据层 = 菜谱**：物品、敌人、关卡、存档有什么，都写成 Resource 数据文件，在检查器里可直接填写。
- **全局层 = 常驻服务台**：启动、切换场景、读写存档、播放音乐，全游戏只存在一份。
- **SignalBus = 对讲机**：任何系统通知别人只通过它广播；监听者自行决定怎么响应，彼此无需直接寻找对方节点。

### 3.2 唯一数据流

```text
玩家输入 / 按钮点击
        │
        ▼
表现层发出“意图”信号（例如：想攻击、想开新档）
        │
        ▼
SignalBus（对讲机）
        │
        ▼
逻辑系统计算规则 → 发出“结果 / 状态变化”信号
        │
        ▼
HUD、特效、音效、弹窗各自收到信号并更新自己
```

> 事件与状态变化一律走 `SignalBus`；对 `ConfigDB` 的只读配置查询属于公开服务接口，可直接调用。

### 3.3 设计原则

1. **数据驱动**：新增内容优先新增数据资源，而不是改代码。
2. **单向依赖**：表现层依赖逻辑层与数据层；逻辑层不依赖任何场景节点；数据层不依赖逻辑层。
3. **事件解耦**：系统之间不互相持有节点引用，只收发 `SignalBus` 信号。
4. **单一真源**：常量、配置、样式、z 区间各自只有一处定义。
5. **可运行优先**：每阶段只交付可运行内容，不生成 `pass` 空壳。

## 4. 目录结构（目标态）

```text
res://
│
├─ project.godot                 # 项目配置：主场景、Autoload、输入映射、物理层命名、像素渲染设置
├─ export_presets.cfg            # 导出预设（做 Steam 构建时创建）
├─ addons/
│  └─ TileMapDual/               # 已安装：编辑器里画地形用的插件，只辅助开发，不承载玩法
│
├─ autoload/                     # 全局常驻服务（必须在“项目设置 → 全局 → 自动加载”注册）
│  ├─ SignalBus.gd               # 事件总线：全游戏唯一的跨系统事件通道
│  ├─ ConfigDB.gd                # 配置表的只读索引（按 id 查物品/敌人/技能……）
│  ├─ SaveManager.gd             # 存档槽读写、版本迁移、自动存档
│  ├─ SettingsManager.gd         # 音量 / 全屏 / 语言 / 键位设置持久化与广播
│  ├─ Localization.gd            # 中文源文本 → 英文翻译；静态 / 动态界面切换
│  ├─ AudioManager.gd            # BGM / 音效的统一播放入口
│  ├─ GameManager.gd             # 游戏流程状态机 + 当前这一局的全局运行数据
│  ├─ SceneRouter.gd             # 场景切换、加载页驱动、异步加载进度
│  └─ （Platform 服务注册自 scripts/platform/platform_service.gd，见第 5 节）
│
├─ scenes/                       # 全部 .tscn；目录与 scripts/ 基本一一对应
│  ├─ boot/                      # 【启动阶段】
│  │  ├─ boot.tscn               # 启动页（游戏入口场景：显示 Logo，初始化后跳转）
│  │  └─ loading_screen.tscn     # 资源加载页（进度条，监听 SceneRouter 的进度信号）
│  ├─ menu/                      # 【菜单阶段】
│  │  ├─ main_menu.tscn          # 主菜单：新游戏 / 继续 / 设置 / 制作名单 / 退出
│  │  ├─ settings_screen.tscn    # 设置界面
│  │  └─ credits.tscn            # 制作人员名单
│  ├─ game/                      # 【游戏阶段】
│  │  ├─ game_main.tscn          # 游戏主场景：只负责装配 世界 + HUD + 弹窗，不写玩法逻辑
│  │  └─ popups/
│  │     ├─ pause_menu.tscn      # 暂停弹窗
│  │     └─ result_popup.tscn    # 结算弹窗
│  ├─ world/                     # 【世界与关卡】
│  │  ├─ world.tscn              # 世界容器：挂载当前房间，负责房间切换
│  │  └─ rooms/
│  │     └─ room_xxx.tscn        # 一个房间：TileMapLayer 分层 + YSortRoot + 出生点 Marker2D
│  ├─ actors/                    # 【角色】
│  │  ├─ player/player.tscn      # 玩家
│  │  ├─ enemies/enemy_xxx.tscn  # 敌人（一种敌人一个场景）
│  │  └─ npcs/npc_xxx.tscn       # NPC（按需）
│  ├─ ui/                        # 【常驻界面与通用控件】
│  │  ├─ hud.tscn                # 战斗 HUD
│  │  ├─ hud_slot.tscn           # HUD 里的单个格子（物品槽/技能槽）
│  │  ├─ dialogue_box.tscn       # 对话框（按需）
│  │  ├─ item_icon.tscn          # 物品图标控件
│  │  └─ popups/confirm_dialog.tscn  # 通用确认弹窗
│  ├─ items/item_pickup.tscn     # 地上可拾取物
│  ├─ effects/                   # 伤害数字、受击/爆发特效等表现场景
│  └─ prefabs/                   # 【通用预制体，可被继承或实例化】
│     ├─ actor.tscn              # 角色骨架模板：碰撞体、动画节点、组件插槽
│     ├─ visual_entity.tscn      # 数据驱动的纯表现实体（宝箱、机关外观等）
│     └─ interactable_base.tscn  # 可交互物模板
│
├─ scripts/
│  ├─ core/                      # 全局共用基础代码（不是场景节点）
│  │  ├─ game_constants.gd       # 常量唯一真源：z 区间、CanvasLayer、物理层、组名、动作名、路径
│  │  ├─ game_enums.gd           # 跨系统枚举：流程阶段、阵营、伤害类型……
│  │  ├─ day_night_palette.gd    # 昼夜环境色与玩家光源能量的唯一参数表
│  │  └─ object_pool.gd          # 对象池：复用特效/伤害数字/投射物，减少频繁创建销毁
│  ├─ base/                      # 公共基类（被继承，不直接进场景）
│  │  ├─ actor_base.gd           # 可移动角色基类：统一 velocity + move_and_slide()
│  │  ├─ interactable_base.gd    # 可交互物基类
│  │  ├─ popup_base.gd           # 弹窗基类：显隐与关闭请求
│  │  ├─ state_base.gd           # 状态基类
│  │  └─ state_machine.gd        # 状态机组件：玩家/敌人 AI 共用
│  ├─ components/                # 可挂到任意场景的“能力零件”
│  │  ├─ health_component.gd     # 生命值、扣血/治疗接口
│  │  ├─ hitbox_component.gd     # 攻击判定框
│  │  ├─ hurtbox_component.gd    # 受击判定框
│  │  ├─ interaction_component.gd # 交互检测与提示
│  │  └─ pickup_component.gd     # 拾取逻辑
│  ├─ systems/                   # 纯逻辑系统：不碰场景节点，不继承 Node
│  │  ├─ time_system.gd          # 十二时辰 / 日期 / 昼夜阶段计算
│  │  ├─ stat_system.gd          # 最终数值计算与缓存
│  │  ├─ damage_system.gd        # 伤害/治疗结算
│  │  ├─ inventory_system.gd     # 背包增删/查询/选中种子
│  │  ├─ farm_system.gd          # 灵田播种/生长阶段/收获逻辑
│  │  ├─ loot_system.gd          # 掉落抽取
│  │  ├─ quest_system.gd         # 任务进度（按需）
│  │  └─ dialogue_system.gd      # 对话流程（按需）
│  ├─ data/                      # Resource 类定义（只描述数据，不写玩法逻辑）
│  │  ├─ entity_data.gd          # EntityData：所有实体的基础配置
│  │  ├─ item_data.gd            # ItemData：物品配置
│  │  ├─ crop_data.gd            # CropData：作物配置（种子、生长时辰、阶段图块、收获）
│  │  ├─ stat_block.gd           # StatBlock：基础数值与成长
│  │  ├─ skill_data.gd           # SkillData：技能/招式配置
│  │  ├─ effect_data.gd          # EffectData：增益/减益/特效参数
│  │  ├─ drop_table.gd           # DropTable：掉落权重表
│  │  ├─ dialogue_data.gd        # DialogueData：对话表（按需）
│  │  ├─ quest_data.gd           # QuestData：任务表（按需）
│  │  ├─ room_data.gd            # RoomData：房间元数据
│  │  ├─ save_data.gd            # SaveData：存档结构（带版本号）
│  │  └─ databases/              # 分类清单类：ItemDatabase、EnemyDatabase……
│  ├─ utils/                     # 无状态工具函数（static），不保存任何数据
│  │  ├─ math_utils.gd
│  │  ├─ collection_utils.gd     # 权重抽取、洗牌、去重
│  │  ├─ grid_utils.gd           # 格子坐标 ↔ 世界坐标
│  │  └─ debug_utils.gd
│  │
│  ├─ boot/                      # boot.gd、loading_screen.gd
│  ├─ menu/                      # main_menu.gd、settings_screen.gd、credits.gd
│  ├─ game/popups/               # pause_menu.gd、result_popup.gd
│  ├─ world/                     # world_manager.gd、room.gd、map_state.gd、day_night_lighting.gd、
│  │                             #   farm_field.gd（灵田点击区）、farm_crop_layer.gd（作物图块显示）
│  │                             #   map_state.gd：运行时地块状态（字典），不改 TileData
│  ├─ actors/                    # player/、enemies/、npcs/ 与 scenes 对应
│  ├─ items/                     # item_pickup.gd
│  ├─ effects/                   # damage_number.gd、vfx_spawner.gd、night_light.gd
│  ├─ ui/                        # hud.gd、inventory_panel.gd、hud_slot.gd、dialogue_box.gd、item_icon.gd、popups/
│  ├─ prefabs/                   # visual_entity.gd、interactable.gd
│  └─ platform/                  # Steam 等平台适配（首版：成就 + 云存档；只加在这里）
│
├─ data/                         # Resource 实例（.tres），在检查器里编辑
│  ├─ config/                    # 配置内容：items/ crops/ enemies/ skills/ effects/ drops/ dialogues/ quests/
│  │  └─ databases/              # 各类 Database.tres：汇总同类配置，由 ConfigDB 加载
│  ├─ maps/rooms/                # 房间元数据资源（音乐、出生点、战斗/事件标记）
│  ├─ tuning/                    # 数值曲线、难度、平衡参数
│  └─ templates/                 # 新游戏初始存档模板
│
├─ assets/
│  ├─ sprites/                   # 图片：characters/ enemies/ npcs/ items/ effects/ world/ ui/
│  ├─ tiles/                     # 地形图集 + tileset.tres（当前占位图块 16×16；同房间 TileMapLayer 共用）
│  ├─ audio/                     # bgm/ sfx/ ui/
│  ├─ fonts/                     # 字体
│  ├─ shaders/                   # 着色器（受击闪白、溶解、描边等）
│  └─ themes/theme.tres          # 全局唯一主题：字体、字号、颜色、按钮样式
│
├─ docs/
│  ├─ ARCHITECTURE.md            # 本架构文档
│  ├─ DESIGN.md                  # 问答确定下来的玩法需求与规则
│  ├─ EDITOR_CHECKLIST.md        # 每阶段需要作者在编辑器里手动完成的步骤
│  └─ DEVLOG.md                  # 开发记录与变更
│
├─ tests/                        # 开发自检（冒烟测试），不参与游戏逻辑、不随游戏发布
│
└─ localization/                 # 多语言文本（首版：简中 + 英文）
```

> 这是目标态目录；标注“按需”的模块在问答确认需要后才创建。不会一次性生成空文件或 `pass` 占位函数。
> `scenes/game/game_main.tscn` 是纯装配场景，不需要玩法脚本。

## 5. 全局服务（Autoload）

| 名称 | 文件 | 负责什么 | 不负责什么 |
|---|---|---|---|
| SignalBus | `autoload/SignalBus.gd` | 集中声明并广播全游戏信号；系统、UI、场景之间的事件只走这里 | 不写业务逻辑、不存数据 |
| GameManager | `autoload/GameManager.gd` | 管理流程阶段（启动/主菜单/游戏中/暂停/结算）和本局运行数据；驱动游戏时钟；处理暂停/恢复与交互请求 | 不直接操作 UI 节点、不去场景里找节点 |
| SceneRouter | `autoload/SceneRouter.gd` | 接收切换请求，执行场景切换；驱动加载页；发加载进度信号 | 不保存游戏进度 |
| SaveManager | `autoload/SaveManager.gd` | `SaveData` 的读写、存档槽管理、版本迁移、自动存档 | 不定义存档字段（字段由 SaveData 类定义） |
| ConfigDB | `autoload/ConfigDB.gd` | 启动时加载各类 Database 资源并建立 id 索引，提供只读查询 | 不存运行时变化的数据（背包、任务进度不放这里） |
| AudioManager | `autoload/AudioManager.gd` | BGM/音效统一播放、音量对接设置 | 不决定“什么时候播”（由其他系统发信号） |
| SettingsManager | `autoload/SettingsManager.gd` | 设置（音量 / 全屏 / 语言 / 键位）的读写与变更广播；语言与输入映射变更会立即应用到设置与 InputMap | 不管存档进度；不负责翻译文本或决定战斗键位语义 |
| Localization | `autoload/Localization.gd` | 中文源文本 → 英文翻译；静态 Label / Button 文本自动绑定，切换语言时通过 `language_changed` 让动态界面刷新 | 不保存语言设置（由 SettingsManager 负责）；不翻译日志 / 警告 |
| Platform | `scripts/platform/platform_service.gd` | 平台服务封装：自动检测 Steam 适配器，失败回退本地；成就解锁 / 查询、云存档上传下载；监听成就请求并把结果广播出去 | 不决定何时解锁成就；不直接操作 UI 或解析存档字段 |

## 6. 脚本分层与模块设计

### 6.1 公共基类（scripts/base）

| 文件 | 职责 |
|---|---|
| `actor_base.gd` | 可移动角色基类（`CharacterBody2D`）：统一移动、朝向、动画接口；玩家/敌人/NPC 都继承它 |
| `interactable_base.gd` | 可点击交互物基类（`Area2D`）：鼠标左键点击时通过 `SignalBus.interact_requested(interaction_id)` 发出交互请求 |
| `popup_base.gd` | 弹窗基类：显隐、关闭请求；不写布局 |
| `state_base.gd` / `state_machine.gd` | 状态与状态机，供玩家和敌人 AI 复用 |

### 6.2 组件（scripts/components）

组件是“能挂到任何角色或场景上的能力零件”，自身只负责检测与发信号，不写全局规则：

| 文件 | 职责 |
|---|---|
| `health_component.gd` | 当前/最大生命、扣血、治疗 |
| `hitbox_component.gd` | 攻击判定框：检测命中并发出伤害请求 |
| `hurtbox_component.gd` | 受击判定框：接收伤害请求并通知生命组件 |
| `interaction_component.gd` | 检测可交互对象、请求显示交互提示 |
| `pickup_component.gd` | 拾取触发 |

### 6.3 纯逻辑系统（scripts/systems）

不继承 `Node`、不碰场景节点，只操作数据和发出信号：

| 文件 | 职责 |
|---|---|
| `time_system.gd` | 十二时辰 / 日期 / 昼夜阶段计算；跨时辰边界时发出时间变化信号（由 GameManager 转发给 SignalBus） |
| `stat_system.gd` | 最终数值 = 基础值 + 各类加成；仅在相关信号到来时重算并缓存 |
| `damage_system.gd` | 伤害/治疗结算，广播结算结果 |
| `inventory_system.gd` | 背包增删、查询、当前选中种子；只保存 id→数量，不保存物品名字/图标 |
| `farm_system.gd` | 灵田逻辑：记录每格作物、播种时辰、生长阶段，按全局时辰计数推进、判断是否成熟、收获后清空；不创建场景节点 |
| `loot_system.gd` | 按 `DropTable` 抽取掉落 |
| `quest_system.gd` | 任务进度（按需） |
| `dialogue_system.gd` | 对话流程（按需） |

### 6.4 数据层（scripts/data + data/）

| 类 | 存什么 | 谁用 |
|---|---|---|
| `EntityData` | id、名称、表现场景、基础 `StatBlock`、标签、阵营、掉落表引用 | 玩家/敌人/NPC |
| `ItemData` | id、名称、描述、图标、类别、堆叠上限、使用效果 | 背包、拾取物、UI |
| `CropData` | id、名称、种子/收获物品 id、收获数量、返还种子数量、生长时辰、阶段图块 | `FarmSystem`、作物显示层、灵田交互 |
| `StatBlock` | 生命/攻击/防御/移速等基础值与成长 | `StatSystem` |
| `SkillData` / `EffectData` | 技能参数、增益/减益参数 | 战斗系统 |
| `DropTable` | 掉落项与权重、数量范围 | `LootSystem` |
| `DialogueData` / `QuestData` | 对话表、任务表（按需） | 对话系统、任务系统 |
| `RoomData` | 房间 id、BGM、出生点 id、事件/战斗标记 | `world_manager` |
| `SaveData` | 版本号、进度、背包、任务状态、位置（房间 id + 出生点 id） | `SaveManager` |
| `*Database`（如 `ItemDatabase`） | 某类资源的清单 | `ConfigDB` 启动时加载 |

约定：

- 配置 Resource 运行时只读；配置实例放 `data/config/`；
- 每类配置用一份 `*Database` 资源汇总，存入 `data/config/databases/`，由 `ConfigDB` 加载并建索引；数据库类脚本统一放 `scripts/data/databases/`；
- 运行时状态（背包、任务、地块变化）不写回配置资源，放在系统或 `SaveData` 中；
- 配置实例的 `id` 必须唯一，`ConfigDB` 加载时会校验并在调试模式报错。

### 6.5 工具（scripts/utils）

只放无状态 `static` 函数，不保存数据，不访问场景树：`math_utils.gd`、`collection_utils.gd`（权重抽取/洗牌/去重）、`grid_utils.gd`（格子↔世界坐标）、`debug_utils.gd`。

### 6.6 平台适配（scripts/platform）

- `platform_adapter.gd`：平台适配接口；定义平台名称、成就解锁 / 查询、云存档上传 / 下载。
- `local_platform_adapter.gd`：本地回退实现；成就是 JSON（`user://platform/achievements.json`），云存档是本地目录（`user://platform/cloud_saves/`）文件复制。测试 / 设置可以通过 `Platform.use_local_storage()` 切换到独立目录。
- `steam_platform_adapter.gd`：Steam 适配器。启动时通过 `Engine.has_singleton("Steam")` 检测 GodotSteam，并调用 `steamInitEx()`；初始化成功才启用。成就走 `setAchievement / storeStats / getAchievement`，云存档走 Remote Storage 的 `fileWrite / getFileSize / fileRead`；所有调用都经 `Object.call()` 动态转发，缺少插件时项目仍可正常加载。
- `platform_service.gd`：注册为 `Platform` Autoload；默认优先尝试 Steam，初始化失败或没有 GodotSteam 时回退到本地目录。业务代码通过 `SignalBus.achievement_unlock_requested` 请求解锁，解锁成功后广播 `SignalBus.achievement_unlocked`；云存档由 `Platform.upload_save / download_save`（以及 `SaveManager.upload_slot_to_cloud / download_slot_from_cloud`）提供。
- 真实 Steam 联调仍未完成：需要安装 GodotSteam、启动 Steam 客户端、配置 App ID / Steamworks 成就与 Cloud；当前 `tests/steam_adapter_test` 使用假 Steam 后端验证适配器逻辑与本地回退。云同步 UI / 冲突策略、Steam Overlay、手柄仍未开始。

### 6.7 玩法模块

| 模块 | 场景 | 脚本 | 关键约定 |
|---|---|---|---|
| 玩家 | `scenes/actors/player/player.tscn` | `scripts/actors/player/player.gd` | 继承 `ActorBase`；输入只在这里处理；移动用 `velocity + move_and_slide()`；不直接改 position；鼠标左键普通攻击使用场景预置 `AttackHitbox` + `basic_strike` |
| 敌人 | `scenes/actors/enemies/*.tscn` | `scripts/actors/enemies/*.gd` | 继承 `ActorBase`；一种敌人 = 一个 `EnemyData` + 一个场景 + 状态/组件 |
| NPC | `scenes/actors/npcs/*.tscn` | `scripts/actors/npcs/*.gd` | 继承 `ActorBase`，复用交互组件 |
| UI | `scenes/ui/*.tscn`、`scenes/menu/*.tscn`、`scenes/game/popups/*.tscn` | `scripts/ui/*.gd`、`scripts/menu/*.gd`、`scripts/game/popups/*.gd` | 只监听信号刷新；不轮询；样式全在 `theme.tres` |
| 存档 / 成就界面 | `scenes/ui/save_load_panel.tscn`、`save_slot_row.tscn`、`achievement_list_panel.tscn`、`achievement_toast.tscn`、`achievement_row.tscn` | `scripts/ui/*.gd` | 监听 `save_slots_changed` / `achievement_unlocked` / `language_changed` 刷新；确认操作使用通用 `ConfirmDialog`；不直接读写文件 |
| 道具 | `scenes/items/item_pickup.tscn` | `scripts/items/item_pickup.gd` | 物品数据用 `ItemData`；背包里不为每件物品实例化节点 |
| 特效 | `scenes/effects/*.tscn` | `scripts/effects/*.gd` | 通过角色预置锚点挂接，固定 z 区间；每个锚点第一次受击时创建 Node2D 基类的 `ObjectPool`，伤害数字从池中获取、淡出后归还并复用（池随角色销毁） |
| 世界 | `scenes/world/world.tscn`、`scenes/world/rooms/*.tscn` | `scripts/world/world_manager.gd`、`room.gd`、`map_state.gd`、`day_night_lighting.gd` | 房间装配、TileMapLayer 分层、运行时地块状态、昼夜环境光；不写 TileData |
| 传送点 | `scenes/world/room_portal.tscn` | `scripts/world/room_portal.gd` | 继承 `InteractableBase`；根据 `target_room_id` 生成 `room:<room_id>` 交互 id；前庭 ↔ 试炼场已接入主流程 |
| 灵田与背包 | 房间里的 `FarmField` / `Crops`；HUD 里的 `InventoryPanel` | `scripts/world/farm_field.gd`、`farm_crop_layer.gd`、`scripts/ui/inventory_panel.gd` | 田块数据在 `FarmSystem`（含浇水 / 施肥标记、生长加成与品质）；图块与 UI 只监听信号刷新；不为每个田块创建节点；背包内容较多时在面板内滚动 |
| 灵田照料 | HUD 里的 `FarmCarePanel` | `scripts/ui/farm_care_panel.gd`、`scripts/systems/farm_system.gd` | 面板只发出 `farm_care_mode_requested` 并显示 `farm_care_feedback`；不在 UI 里直接改作物或扣背包 |

## 7. 场景分层与固定约定

### 7.1 场景分层

| 目录 | 作用 |
|---|---|
| `scenes/boot/` | 启动页 `boot.tscn`（游戏入口）与资源加载页 `loading_screen.tscn` |
| `scenes/menu/` | 主菜单、设置、制作名单 |
| `scenes/game/` | `game_main.tscn` 纯装配场景，以及暂停/结算弹窗 |
| `scenes/world/` | 世界容器与房间场景（TileMapLayer 分层、YSortRoot、出生点） |
| `scenes/actors/` | 玩家、敌人、NPC 场景 |
| `scenes/ui/` | HUD、对话框、物品图标、通用控件与弹窗 |
| `scenes/items/` | 地上拾取物 |
| `scenes/effects/` | 伤害数字、受击/爆发特效 |
| `scenes/prefabs/` | 角色骨架模板、纯表现实体、可交互物模板 |

### 7.2 游戏主场景节点骨架

```text
GameMain (Node)
├─ World (world.tscn 实例)
├─ VfxSpawner (VFX 生成器，监听伤害数字请求)
├─ HUDLayer (CanvasLayer, layer = 10)
│  └─ HUD (hud.tscn 实例)
└─ PopupLayer (CanvasLayer, layer = 20)
   ├─ PauseMenu (pause_menu.tscn 实例)
   └─ ResultPopup (result_popup.tscn 实例)
```

### 7.3 房间场景节点骨架

以当前的 `room_courtyard.tscn` 为例：

```text
RoomCourtyard (Node2D)
├─ Camera2D                               # 房间相机：limits 限定在房间范围内
├─ DayNight (CanvasModulate)               # 昼夜环境光：按昼夜阶段调整环境色
├─ Ground (TileMapLayer, z_index = -90)   # 地面瓦片（无碰撞）
├─ Soil (TileMapLayer, z_index = -88)     # 灵田等区域瓦片（无碰撞）
├─ Decal (TileMapLayer, z_index = -86)    # 灵花等装饰瓦片（无碰撞）
├─ Wall (TileMapLayer, z_index = -84)     # 岩壁瓦片（带碰撞）
├─ Crops (TileMapLayer, z_index = -82)    # 作物显示层：由 FarmCropLayer 根据信号改图块
├─ YSortRoot (Node2D, y_sort_enabled = true, z_index = 0)
│  └─ Player                              # Player 场景实例
├─ MeditationSpot (Area2D, z_index = -60) # 打坐蒲团：左键点击触发打坐快进
├─ FarmField (Area2D)                     # 整块灵田的点击区域（一个节点覆盖整片田）
├─ Effects (Node2D, z_index = 20)         # 后续阶段加入
└─ WorldUI (Node2D, z_index = 40)         # 后续阶段加入
```

- **相机方案**：`Player` 场景里不再放 `Camera2D`，而是放一个 `RemoteTransform2D`（`remote_path = ../../../Camera2D`）；每个房间在根节点下放一个 `Camera2D`，并在房间场景里配置 `limit_left/top/right/bottom`。`RemoteTransform2D` 由引擎自动把相机跟到玩家位置，代码里不写 `position`。因此房间结构要保持「房间根 → YSortRoot → Player」和「房间根 → Camera2D」的层级。
- **当前像素规格**：图块 16×16；玩家占位图 32×32（不缩放，占 2×2 格）；房间相机 `zoom = (2, 2)`，使 16px 图块在屏幕上按 32px 显示；HUD 与弹窗仍按 1:1 显示。玩家移动速度默认 110 px/s，保持和最初 32px 图块方案相同的屏幕移动速度。
- 同一房间内的 `Ground / Soil / Decal / Wall / Crops` 共享同一个 `TileSet` 资源；只有需要碰撞的瓦片（如岩壁）在 `TileSet` 里配置碰撞多边形。
- 夜晚视野：`DayNight`（`CanvasModulate`）按昼夜阶段给世界画布加环境色；玩家场景里的 `NightLight`（`PointLight2D`）按阶段调整亮度，在黄昏微亮、夜晚照亮玩家周围一圈。两者的颜色/能量都从 `DayNightPalette` 取，不在脚本里各写一份。
- 需要彼此按 y 排序的对象一律放在 `YSortRoot` 内，并保持相对 `z_index = 0`。
- 运行时地块状态存入 `map_state.gd`；需要刷新显示时使用 `TileMapLayer` 的运行时数据更新机制（编码前核对 4.8 签名），不改 `TileData`。

### 7.4 z_index 与 CanvasLayer 固定区间

| 显示层 | z_index 区间 | 约定 |
|---|---|---|
| 背景、远景 | -100 ～ -91 | 背景表现节点 |
| 地面瓦片 | -90 ～ -81 | `Ground` TileMapLayer 取 -90 |
| 地面装饰 | -80 ～ -71 | `Decal` TileMapLayer 取 -80 |
| 贴地物件、阴影 | -70 ～ -61 | 扁平道具、影子 |
| 角色（Y 排序） | **0** | 必须为 0，放在 `YSortRoot` 下，同层内按 y 自动排序 |
| 投射物 | 10 ～ 19 | 独立层 |
| 特效、伤害数字 | 20 ～ 29 | 独立层，对象池对象同样 |
| 头顶瓦片 | 30 ～ 39 | `Overhead` TileMapLayer 取 30 |
| 场景内 UI | 40 ～ 49 | 血条、名字条等 |
| 屏幕 UI | CanvasLayer：10 / 20 / 30 / 100 | HUD / 弹窗 / 转场 / 调试 |

- 具体数字只写在 `.tscn` 中；`GameConstants` 里的常量是唯一对照表。
- 代码中不运行时修改 `z_index`。

### 7.5 物理层初始预案

最终编号在玩法确定后定稿，并同时在 `project.godot` 图层命名与 `GameConstants` 中登记：

1. 世界 / 障碍  
2. 玩家  
3. 敌人  
4. NPC  
5. 玩家攻击  
6. 敌人攻击  
7. 可交互  
8. 拾取  
9. 触发区

### 7.6 命名与引用约定

- 文件/目录：`snake_case`；类名：`PascalCase`；信号：`snake_case` 过去式（如 `player_died`）；常量：`UPPER_SNAKE_CASE`。
- 数据实例按 `id` 命名（如 `iron_sword.tres`），`id` 全局唯一。
- 同场景内节点用 `%唯一名`（`unique_name_in_owner`）在 `_ready()` 中缓存引用；不在 `_process` 中反复查找节点。
- 跨场景引用用 `@export` 在检查器拖入，或通过 Resource/id 解析；禁止 `get_parent()`、`get_node("../../")`。
- 输入动作名统一在 `project.godot` 的输入映射中定义，代码只引用 `GameConstants` 中的动作名常量。

## 8. 关键机制

### 8.1 启动与场景流转

1. 主场景 `boot.tscn` 显示启动页；`ConfigDB` 等 Autoload 在引擎启动时已完成初始化。
2. `SceneRouter` 通过加载页进入主菜单。
3. 主菜单按钮只发出意图信号；`GameManager` 决定流程，`SaveManager` 提供或创建存档。
4. `GameManager` 准备好本局数据 → `SceneRouter` 后台加载 `game_main.tscn` → `world_manager` 装配当前房间。
5. 游戏内：输入 → 玩家脚本 → 逻辑系统 → `SignalBus` → HUD/特效/音效各自响应。
6. 暂停/结算：`GameManager` 改变流程阶段并广播 → 对应弹窗自己显示。
7. 存档退出：`SaveManager` 把 `SaveData` 写入 `user://`；`SceneRouter` 切回主菜单。

### 8.2 配置加载

- `ConfigDB` 启动时加载 `data/config/databases/` 下的各类 `*Database` 资源，按 `id` 建立只读索引。
- 逻辑系统只通过 `id` 查询配置，不直接按文件路径加载，便于后续替换与扩展。
- 数据库类脚本统一在 `scripts/data/databases/`；目前接入：`ItemDatabase`、`CropDatabase`、`EnemyDatabase`、`SkillDatabase`、`EffectDatabase`、`DropTableDatabase`、`DialogueDatabase`、`QuestDatabase`、`RoomDatabase`、`AchievementDatabase`。
- 音频曲目表 `data/config/audio/audio_library.tres` 由 `AudioManager` 启动时单独加载（它不属于 ConfigDB 的 id 配置索引）。

### 8.3 存档

- `SaveData` 存版本号、时间、背包、当前选中种子、灵田、任务状态、位置（房间 id + 出生点 id）等；不存节点引用 / 临时节点路径，也暂不存玩家生命等战斗状态。
- `SaveManager` 已实现：自动存档槽（0）+ 3 个手动存档槽（1~3），保存 / 读取 / 最近存档 / 删除 / 合法性检查；存档文件在 `user://saves/slot_<id>.tres`，测试可改 `save_root`。
- `GameManager` 在返回主菜单与退出时自动存档；主菜单「继续游戏」读取最近存档，并恢复时间、背包、灵田与房间。
- 版本升级时在 `SaveManager` 中做迁移。
- 手动存档 / 读档界面已实现：主菜单 `LoadGameButton` 打开 `SaveLoadPanel` 读取手动槽；暂停菜单 `SaveLoadButton` 打开同一面板进行保存 / 读取 / 删除；覆盖保存、游戏内读档、删除都有确认弹窗。存档槽内容变化通过 `SignalBus.save_slots_changed` 驱动界面刷新。
- 云存档上传 / 下载接口已提供（`SaveManager.upload_slot_to_cloud` / `download_slot_from_cloud`）；自动云同步、冲突策略与云同步 UI 留到 Steam 发布阶段再定。

### 8.4 性能措施

- 地形全部用 `TileMapLayer`，地图上不存在逐个地块节点；房间按需加载/卸载。
- 配置启动加载一次；数值只在变化时重算并缓存。
- `ObjectPool` 已用于伤害数字：每个角色的 `DamageAnchor` 下按需创建一个 Node2D 基类的对象池，伤害数字从池中获取、淡出后隐藏归还并复用；锚点 / 角色销毁时池随之释放。
- UI 全部信号驱动；大场景用后台加载 + 进度信号，避免卡主线程。
- 同一场景的节点引用在 `_ready` 中缓存，不在每帧查找。

### 8.5 扩展性措施

- 新内容优先“加数据不加代码”：新物品 = `ItemData` + 加入清单；新敌人 = `EnemyData` + 场景 + AI 组件；新技能 = `SkillData / EffectData`。
- 全新规则才新增 `system / component / base` 子类；需要时在 `SignalBus` 补一条信号，旧模块无需改动。
- 平台能力统一收口到 `scripts/platform/`。

### 8.6 时间与昼夜

- 时间由纯逻辑类 `TimeSystem` 计算；`GameManager` 只在 `PLAYING` 阶段每帧调用 `TimeSystem.advance(delta)`，其他阶段时间自动暂停。
- 当前约定：一日从卯时开始，十二时辰为卯、辰、巳、午、未、申、酉、戌、亥、子、丑、寅；每时辰 60 秒，一日共 720 秒（12 分钟）。
- 昼夜分段：卯 = 黎明；辰～申 = 白昼；酉 = 黄昏；戌～寅 = 夜晚。
- 只在跨过时辰边界（或主动快进）时通过 `SignalBus.time_changed` 广播一次；HUD 时间显示与昼夜光照监听它，不逐帧刷新界面。
- 玩耍与画面表现：
  - 暂停：在 `PLAYING` 阶段按 Esc，`GameManager` 切到 `PAUSED` 并暂停整个场景树；时间因阶段变化自动停止。暂停菜单（`process_mode = WHEN_PAUSED`）负责显示与输入：再次按 Esc 或点击「继续游戏」恢复，点击「返回主菜单」时先解除暂停再切场景。
  - 夜晚视野：`DayNight`（`CanvasModulate`）按阶段设置环境色（白昼原色、黄昏偏暗、夜晚深蓝）；玩家身上的 `NightLight`（`PointLight2D`）在黄昏微亮、夜晚照亮玩家周围有限范围。颜色和能量统一由 `DayNightPalette` 提供。
  - 打坐：洞天内的蒲团是 `InteractableBase`（`Area2D`），左键点击发出 `SignalBus.interact_requested("meditate")`；`GameManager` 收到后读取 `data/tuning/balance_tuning.tres` 的 `meditation_skip_shichen`（默认 6）快进对应时辰数。
- 尚未实现：夜间专属内容（仅在夜晚出现的妖兽 / 灵兽 / 灵植）；后续阶段接入。

### 8.7 灵田、作物与背包

- **配置**：`ConfigDB` 启动时加载 `ItemDatabase` / `CropDatabase`；`ItemData` 用 `category` 区分种子与材料；`CropData` 定义“种子 → 收获物”、生长时辰、返还种子数量、阶段图块。当前 4 种灵材：灵草（2 时辰）、清心草（3 时辰）、金露草（4 时辰）、月华莲（5 时辰）；另有可消耗的「灵肥」物品。
- **背包**：`InventorySystem` 只记录物品 id → 数量与当前选中种子，由 GameManager 持有。每次变化后，GameManager 通过 `SignalBus.inventory_changed(items, selected_seed_id)` 发出只读快照；`InventoryPanel` 监听后重建按钮。界面不每帧查询。
- **灵田**：整片灵田只用一个 `FarmField`（Area2D）接收点击，换算成田块内格子 `cell` 后发 `farm_cell_clicked(field_id, cell)`，不为每个格子创建节点。点击行为由 HUD 的 `FarmCarePanel` 选择模式：常规 = 空地播种 / 成熟收获；浇水 / 施肥 = 只照料已有作物。
- **生长与照料**：`FarmSystem` 为每个格子保存 CropData 引用、播种时辰、当前阶段、是否浇水 / 施肥和额外生长时辰。时间基准是 `TimeSystem.get_total_shichen_count()`（跨日不清零）；每次 `time_changed`（含打坐快进）、浇水 / 施肥后由 GameManager 刷新。实际生长时间 = 已过时辰 + 额外生长时辰；发生阶段变化时通过 `SignalBus.farm_plot_changed` 通知显示层。
- **浇水 / 施肥 / 品质**：每株作物各只能浇水、施肥一次。浇水消耗 0 物品，默认增加 1 个时辰生长进度；施肥消耗 1 个「灵肥」，默认只提升品质（额外生长量可在 `BalanceTuning` 调）。品质由照料标记推导（0 凡品 / 1 良品 / 2 上品，3 极品预留），收获时按 `BalanceTuning.quality_harvest_bonus_per_tier` 每级额外增加产物。照料状态与生长加成随 `farm_plots` 写入存档，旧存档缺少字段时按未照料恢复。
- **照料面板**：HUD 右下角 `FarmCarePanel` 有三个模式按钮（常规 / 浇水 / 施肥 ×灵肥数量）和模式提示 / 最近反馈。GameManager 通过 `farm_care_mode_changed` 广播当前模式，通过 `farm_care_feedback(action, crop_id, quality, ...)` 提供结构化反馈；面板不直接读写农场或背包。
- **作物显示**：房间里的 `Crops`（TileMapLayer）监听 `farm_plot_changed`，用 `CropData.stage_tiles` 在共享 TileSet（source 0）中换图块；`crop_id` 为空时擦除图块；不修改 TileData。占位图块集目前 16 块：地形 4 块 + 四种作物各 3 个生长阶段。
- **新游戏**：清空背包与灵田；初始物品、默认选中种子、初始房间和剧情标记从 `data/templates/new_game_template.tres`（`NewGameTemplate`）读取。当前模板给四种作物种子（灵草 / 清心草各 4，金露草 / 月华莲各 2）与 5 个灵肥。模板缺失时兜底按 ConfigDB 中每种作物发放 `BalanceTuning.starting_seeds_per_crop` 个种子。
- **鼠标层级**：HUD 的信息面板、背包面板与照料面板保留默认鼠标过滤（STOP），会挡住其下方的世界点击；HUD 根节点与布局容器设为 IGNORE，空白处点击仍落到世界。玩家节点设 `input_pickable = false`，避免挡住灵田/蒲团的拾取。
- **尚未实现**：灵兽协助照料、物品级品质进入炼丹 / 出售、更多照料手段与天气；品质目前只影响收获数量。

### 8.8 设置与音频

- 设置数据：`SettingsData`（音量 / 全屏 / 语言 / 输入键位），持久化到 `user://settings.tres`。
- `SettingsManager` Autoload 负责读写、校验并应用窗口设置；界面只发 `setting_change_requested`，它广播 `settings_changed`。
- `AudioManager` Autoload 监听设置，在 Master / Music / SFX 总线上应用 0~1 线性音量；BGM / 音效通过 SignalBus 请求，曲目映射在 `data/config/audio/audio_library.tres`。
- 主菜单、设置、制作名单使用 `bgm_menu`；进入游戏后按当前 `RoomData.bgm_id` 请求房间 BGM；占位音频在 `assets/audio/`。
- 设置界面支持三条音量滑条、全屏开关、语言下拉（简体中文 / English）与「按键设置」按钮。
- 语言：`Localization` Autoload 读取 `localization/translations.json`，以中文源文本为 key 翻译成英文；静态 Label / Button 通过 `node_added` 自动绑定，动态文本由界面脚本监听 `SignalBus.language_changed` 后刷新；日志 / 警告不翻译。
- 按键：`SettingsData.input_bindings` 保存“动作 → 物理键码”；`SettingsManager` 在启动和变更时重建 InputMap（保留方向键等默认副键、去掉重复键）；`KeyBindingsPanel` 支持点击捕获、Esc 取消、冲突提示与恢复默认。可重绑定动作集中在 `GameConstants.REBINDABLE_INPUT_ACTIONS`；攻击仍使用鼠标左键。

### 8.9 对话、NPC、通用 UI 与表现组件

- `GameManager` 持有 `DialogueSystem`，并把它的事件转发到 `SignalBus.dialogue_started / line_changed / finished`；HUD 中的 `DialogueBox` 监听这些信号显示台词。
- NPC 的 `InteractableBase` 使用 `interaction_id = "dialogue:<dialogue_id>"`；`NpcMentor`（大能元神）在 `_ready` 中根据导出的 `dialogue_id` 生成交互 id，因此新增 NPC 只需要场景和对话数据。
- 对话框显示时用全屏 Control 拦截鼠标；点击任意位置或按空格 / 回车会发出 `dialogue_advance_requested`，推进由 GameManager 调用 DialogueSystem 完成。目前对话内容不入存档，也不改变时间规则。
- 通用 UI：`ConfirmDialog`（确定 / 取消）、`ResultPopup`（监听 `result_requested`，可返回主菜单）、`ItemIcon`、`HudSlot`。它们只监听 / 广播信号，布局全部在 `.tscn`，样式沿用 `theme.tres`。
- 表现：`HurtboxComponent` 在命中后通过 `SignalBus.damage_number_requested` 传递角色预置的 `DamageAnchor`；`VfxSpawner` 从该锚点下的 `ObjectPool` 获取 / 归还 `DamageNumber`，数字淡出后隐藏复用。锚点与池随角色一起创建 / 销毁。
- 示例 NPC 已放入洞天前庭；示例战斗已通过传送门接入主流程（见 8.12）。

### 8.10 平台适配与示例成就

- 平台能力只通过 `Platform` 服务和 `PlatformAdapter` 接口访问；启动时优先检测 GodotSteam，成功则使用 `SteamPlatformAdapter`，否则使用 `LocalPlatformAdapter`。
- 成就示例：`first_plant`（首次播种）、`first_harvest`（首次收获）、`first_dialogue`（首次对话）；GameManager 只发送 `achievement_unlock_requested`，由 Platform 解锁并广播 `achievement_unlocked`。
- 本地成就 / 云存档目录会按需创建；测试使用独立目录，不污染 `user://platform`。
- 首版 Steam 成就与云存档仍需：安装 GodotSteam / 配置 Steamworks、在真实环境联调初始化与成就 / 云文件读写、补云同步 UI / 冲突策略。

### 8.11 存档槽、成就与本地化界面

- 存档槽：`SaveSlotRow` 显示“存档槽 N / 空 / 损坏 / 自动存档”状态与摘要（游戏日期、时辰、房间）；`SaveLoadPanel` 在无主菜单模式隐藏保存按钮，并处理覆盖保存、游戏内读取、删除三种确认。`SaveManager` 成功保存 / 删除后会发出 `SignalBus.save_slots_changed`，主菜单「读取存档」按钮据此显示 / 隐藏。
- 成就：`data/config/achievements/*.tres` + `AchievementDatabase` 由 `ConfigDB` 索引；`AchievementToast` 监听 `achievement_unlocked` 并按队列弹出提示，`AchievementListPanel` 从主菜单右上角按钮打开并列出全部成就；标题 / 描述通过 Localization 翻译。
- 本地化：`autoload/Localization.gd` + `localization/translations.json`；`tests/localization_test` 覆盖 zh_CN / en 切换、静态与动态文本、设置界面语言选项，以及新增场景 / 数据 / UI 脚本的翻译键完整性检查。新增界面文本时需要同步补 JSON。
- 按键设置：`KeyBindingsPanel` 作为设置界面的子面板，可捕获新键、检测与其他动作冲突、取消 / 关闭（Esc 二级语义）与恢复默认；最终写入 `SettingsData.input_bindings` 并由 SettingsManager 应用到 InputMap。

### 8.12 示例战斗接入

- 洞天前庭 `PortalToArena` 与测试场地 `PortalToCourtyard` 都是 `RoomPortal`，点击后通过 `room:<room_id>` 交互请求切换房间；两个房间已加入主流程，返回前庭不需要重启或读档。
- 玩家在场景中预置 `AttackHitbox`（`HitboxComponent`）与 `AttackActiveTimer` / `AttackCooldownTimer`；鼠标左键（`attack` 动作）在 `PLAYING` 阶段触发，按 `basic_strike` 技能伤害命中敌人受击框；伤害数字通过原有 `HurtboxComponent → SignalBus → VfxSpawner → ObjectPool` 链路显示。
- 示例敌人灵兔仍使用原有状态机（Idle / Chase / Attack）与伤害系统；生命归零后隐藏并关闭受击检测。玩家生命归零后停止移动 / 攻击并发出 `result_requested`，显示现有结算弹窗。
- 限制：示例战斗没有攻击动画、血条、受击硬直 / 击退、掉落结算或独立战斗 BGM；玩家生命不写入存档。这些属于后续 P1 / P2 内容。

## 9. 现有占位文件迁移

> 本节描述的迁移已在 P0 阶段完成，保留作为记录。

当前工程里的 `.gd / .tscn / .tres` 均为编辑器生成的空模板，按以下方式就地整理：

| 现有 | 处理 |
|---|---|
| `scenes/main.tscn` | 替换为 `scenes/boot/boot.tscn` 作为入口，并更新 `project.godot` 的主场景 |
| `scenes/player/`、`scripts/player/` | 移动到 `scenes/actors/player/`、`scripts/actors/player/` |
| `scripts/prefabs/actor.gd`、`interactable_base.gd` | 移动到 `scripts/base/` |
| `scripts/prefabs/visual_entity.gd` | 保留在 `scripts/prefabs/` |
| `scenes/prefabs/` 中属于 UI 的 3 个空场景 | 移动到 `scenes/ui/` |
| `autoload/SignalBus.gd`、`GameManager.gd`、`SaveManager.gd` | 路径不变，按阶段填入内容并注册 |
| `scripts/data/` 下 3 个空脚本 | 重写为 Resource 类定义 |
| `data/` 下两个空 `.tres` | 删除，按新结构在 `data/config/` 新建 |
| `assets/ui/theme.tres` | 移动到 `assets/themes/theme.tres` |
| `assets/tiles/tileset.tres` | 保留 |

## 10. 开发路线

| 阶段 | 内容 | 状态 |
|---|---|---|
| P0 地基 | 架构文档、目录、Autoload、常量/基类、主题、启动 → 主菜单 → 最小房间的可运行闭环 | 已完成（2026-12-15，见 DEVLOG.md） |
| P1 经营主循环 | 玩家操作、洞天种植/养殖、时间推进、炼丹、出售、HUD、暂停 | 进行中：时间系统、洞天前庭（16×16 图块）、暂停、昼夜视野、打坐快进、灵田种植 + 背包、四种灵材、浇水 / 施肥 / 品质照料已完成；灵兽/炼丹/出售等待做 |
| P2 探索战斗与成长 | 外出历练、战斗/敌人、成长数值、关卡与内容扩展 | 基础进一步：示例敌人与测试场地、玩家普通攻击、敌人 AI / 受击 / 伤害数字、战斗 HUD 缺失；示例战斗已从前庭传送门接入主流程，正式探索/战斗内容未开始 |
| P3 完整流程 | 存档/读档、设置、结算、失败/重开 | 进行中：自动存档/继续游戏、3 个手动槽完整界面（主菜单读取 / 暂停保存读取 / 覆盖与删除确认）、设置（音量 / 全屏 / 语言 / 键位）、通用确认 / 结算弹窗已完成；完整失败重开流程与战斗结果阶段未完成 |
| P4 上架准备 | Steam 接入（成就、云存档）、多语言（简中 + 英文）、导出构建、性能优化、正式素材替换 | 进行中（基础设施）：本地平台适配 + SteamPlatformAdapter（自动检测 / 本地回退 / 成就与云文件读写）、简中 / 英文切换（当前静态与动态 UI）、占位音频、按键重绑定、成就列表与提示已完成；GodotSteam / Steamworks 真机联调、云同步 UI / 冲突策略、导出构建与正式素材未完成 |

## 11. 需求问答专题（已完成）

| 轮次 | 专题 | 状态 |
|---|---|---|
| 1 | 玩法定位：类型、视角、核心循环 | 已完成：俯视角经营/生活模拟为主，探索战斗成长循环并行 |
| 2 | 题材世界观 + 经营主体 | 已完成：国风修仙；大能洞天经营（种植灵材/养殖灵兽/炼丹/出售）+ 外出历练 |
| 3 | 日常操作方式 + 时间推进方式 | 已完成：角色走动亲手操作；仿《饥荒》连续时间，一日十二时辰 = 现实 12 分钟 |
| 4 | 探索/战斗循环 + 与经营的联动 | 已完成：野外大地图（探索/采集/战斗）+ 每日概率刷新秘境入口；实时动作战斗，参考《饥荒》单机强度与逻辑 |
| 5 | 成长与数值系统 | 已完成方向：洞天经营 + 个人修为双线并行；修为由打坐/丹药与历练结合提升 |
| 6 | 洞天生产：灵材种植 + 灵兽养殖 | 已完成方向：灵材半自动生长、照料可选；灵兽产出型 + 功能型（产原料并协助浇水/施肥） |
| 7 | 炼丹 + 出售 / 经济 | 已完成方向：丹方自动炼制（耗时/成功率/品质）；商会批量与拍卖收手续费、关系网订单免手续费 |
| 8 | 昼夜与生存压力 | 已完成：时间连续流逝不强制休息；洞天内休息/打坐可快进 6 个时辰；夜晚视野受阻且有夜间专属生物/灵植；不做饥饿/理智 |
| 9 | 大能元神 + 洞天结构 | 已完成方向：元神为指引者/教学/任务发布；洞天固定地图 + 分区解锁，通过修复元神逐步解锁 |
| 10 | 野外大地图结构 + 内容规模 | 已完成：多个独立区域场景通过出口/传送阵相连；首版精简规模（5–8 灵材、3–5 灵兽、6–10 丹方、3–5 敌人、2–3 洞天分区） |
| 11 | 操作与存档方式 | 已完成：键鼠（WASD + 鼠标点击攻击/交互）；自动存档 + 多个手动存档槽 |
| 12 | 美术/音频资源 + Steam 发行 | 已完成：暂无素材→先用占位图/音效后续替换；Steam 首版=简中+英文、云存档、成就系统 |

## 12. 变更记录

| 日期 | 版本 | 说明 |
|---|---|---|
| 2026-12-15 | v1.0 | 初始架构经项目作者确认并落盘 |
| 2026-12-15 | v1.1 | P0 地基落地：Autoload、启动页/主菜单/加载页/测试房间、玩家移动、主题与中文字体占位、冒烟测试；详见 DEVLOG.md |
| 2026-12-15 | v1.2 | P1 第一步：TimeSystem、时间 HUD、正式 TileMapLayer 洞天前庭（占位图块集）、房间相机与 RemoteTransform2D 跟随、碰撞与时间自动化测试；详见 DEVLOG.md |
| 2026-12-15 | v1.3 | P1 第二步：Esc 暂停菜单与时间冻结、昼夜环境光与玩家夜间光源、点击蒲团打坐快进 6 个时辰、图块尺寸改为 16×16（相机放大 2 倍、玩家缩放/碰撞/速度同步调整）；详见 DEVLOG.md |
| 2026-12-15 | v1.4 | P1 第三步：ConfigDB 接入物品/作物配置、InventorySystem + 背包界面（点击种子切换）、FarmSystem + 灵田播种/按时辰生长/收获、两种灵材与 3 阶段作物图块、真实鼠标拾取与 UI 层级测试；详见 DEVLOG.md |
| 2026-12-15 | v1.5 | 架构补全：公共基类/状态机/组件/纯逻辑系统/数据与数据库/工具/世界管理/目标 UI 场景/特效/NPC/平台适配；接入存档自动保存与继续游戏、设置与占位音频、对话框与示例 NPC、成就与云存档本地回退；详见 DEVLOG.md |
| 2026-12-16 | v1.6 | 内容完善：手动存档 / 读档界面、成就提示与列表、简中 / 英文切换、按键重绑定、伤害数字对象池化、调参 / 新游戏模板资源、示例战斗传送门接入主流程与玩家普通攻击、SteamPlatformAdapter（检测 + 本地回退 + 假后端测试）；详见 DEVLOG.md |
| 2026-12-16 | v1.7 | P1 灵田照料：浇水 / 施肥模式与 HUD 照料面板、作物品质与收获加成、照料状态存档、新灵材金露草 / 月华莲与灵肥、16 块占位图块、新游戏模板更新与配套测试；详见 DEVLOG.md |
