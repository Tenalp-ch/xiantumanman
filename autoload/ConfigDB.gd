extends Node
## 配置数据库（Autoload：ConfigDB）。
##
## 启动时加载 data/config/databases 下各类 *Database 资源，按 id 建立只读索引。
## 这是公开的只读查询服务：其他系统可以按 id 查配置，但不能通过这里修改配置。
##
## 新增配置时：新建对应的 .tres，并加入对应的 Database 清单；否则游戏里查不到。
## 加载时会检查重复 id、缺失的引用（如敌人引用了不存在的掉落表）并给出警告。
##
## 当前已接入：物品、作物、敌人、技能、效果、掉落表、对话、任务、房间、成就。
## 后续新增数据库（例如灵兽、丹方）时，照着下面“加载 → 建索引 → 查引用”的写法补充即可。

const ITEM_DATABASE_PATH: String = "res://data/config/databases/item_database.tres"
const CROP_DATABASE_PATH: String = "res://data/config/databases/crop_database.tres"
const ENEMY_DATABASE_PATH: String = "res://data/config/databases/enemy_database.tres"
const SKILL_DATABASE_PATH: String = "res://data/config/databases/skill_database.tres"
const EFFECT_DATABASE_PATH: String = "res://data/config/databases/effect_database.tres"
const DROP_TABLE_DATABASE_PATH: String = "res://data/config/databases/drop_table_database.tres"
const DIALOGUE_DATABASE_PATH: String = "res://data/config/databases/dialogue_database.tres"
const QUEST_DATABASE_PATH: String = "res://data/config/databases/quest_database.tres"
const ROOM_DATABASE_PATH: String = "res://data/config/databases/room_database.tres"
const ACHIEVEMENT_DATABASE_PATH: String = "res://data/config/databases/achievement_database.tres"

## 物品 id -> ItemData
var _items: Dictionary = {}
## 作物 id -> CropData
var _crops: Dictionary = {}
## 种子物品 id -> CropData（播种时用选中的种子查作物）
var _crop_by_seed: Dictionary = {}
## 敌人 id -> EnemyData
var _enemies: Dictionary = {}
## 技能 id -> SkillData
var _skills: Dictionary = {}
## 效果 id -> EffectData
var _effects: Dictionary = {}
## 掉落表 id -> DropTable
var _drop_tables: Dictionary = {}
## 对话 id -> DialogueData
var _dialogues: Dictionary = {}
## 任务 id -> QuestData
var _quests: Dictionary = {}
## 房间 id -> RoomData
var _rooms: Dictionary = {}
## 成就 id -> AchievementData
var _achievements: Dictionary = {}
## 按 Database 中的声明顺序保存的成就列表（成就列表界面用）。
var _achievement_list: Array[AchievementData] = []

func _ready() -> void:
	_load_item_database()
	_load_crop_database()
	_load_enemy_database()
	_load_skill_database()
	_load_effect_database()
	_load_drop_table_database()
	_load_dialogue_database()
	_load_quest_database()
	_load_room_database()
	_load_achievement_database()
	_validate_references()

# ============================================================
# 加载各数据库
# ============================================================

func _load_item_database() -> void:
	var database: ItemDatabase = load(ITEM_DATABASE_PATH) as ItemDatabase
	if database == null:
		push_error("ConfigDB：无法加载物品数据库：%s" % ITEM_DATABASE_PATH)
		return
	_index_entries(database.items, _items, "物品")

func _load_crop_database() -> void:
	var database: CropDatabase = load(CROP_DATABASE_PATH) as CropDatabase
	if database == null:
		push_error("ConfigDB：无法加载作物数据库：%s" % CROP_DATABASE_PATH)
		return
	_index_entries(database.crops, _crops, "作物")
	# 建立“种子 → 作物”索引，供播种时快速查询。
	for crop_id in _crops.keys():
		var crop: CropData = _crops[crop_id] as CropData
		if crop == null or crop.seed_item_id == &"":
			continue
		if _crop_by_seed.has(crop.seed_item_id):
			push_warning("ConfigDB：种子物品被多个作物共用：%s" % crop.seed_item_id)
		else:
			_crop_by_seed[crop.seed_item_id] = crop

func _load_enemy_database() -> void:
	var database: EnemyDatabase = load(ENEMY_DATABASE_PATH) as EnemyDatabase
	if database == null:
		push_error("ConfigDB：无法加载敌人数据库：%s" % ENEMY_DATABASE_PATH)
		return
	_index_entries(database.enemies, _enemies, "敌人")

func _load_skill_database() -> void:
	var database: SkillDatabase = load(SKILL_DATABASE_PATH) as SkillDatabase
	if database == null:
		push_error("ConfigDB：无法加载技能数据库：%s" % SKILL_DATABASE_PATH)
		return
	_index_entries(database.skills, _skills, "技能")

func _load_effect_database() -> void:
	var database: EffectDatabase = load(EFFECT_DATABASE_PATH) as EffectDatabase
	if database == null:
		push_error("ConfigDB：无法加载效果数据库：%s" % EFFECT_DATABASE_PATH)
		return
	_index_entries(database.effects, _effects, "效果")

func _load_drop_table_database() -> void:
	var database: DropTableDatabase = load(DROP_TABLE_DATABASE_PATH) as DropTableDatabase
	if database == null:
		push_error("ConfigDB：无法加载掉落表数据库：%s" % DROP_TABLE_DATABASE_PATH)
		return
	_index_entries(database.drop_tables, _drop_tables, "掉落表")

func _load_dialogue_database() -> void:
	var database: DialogueDatabase = load(DIALOGUE_DATABASE_PATH) as DialogueDatabase
	if database == null:
		push_error("ConfigDB：无法加载对话数据库：%s" % DIALOGUE_DATABASE_PATH)
		return
	_index_entries(database.dialogues, _dialogues, "对话")

func _load_quest_database() -> void:
	var database: QuestDatabase = load(QUEST_DATABASE_PATH) as QuestDatabase
	if database == null:
		push_error("ConfigDB：无法加载任务数据库：%s" % QUEST_DATABASE_PATH)
		return
	_index_entries(database.quests, _quests, "任务")

func _load_room_database() -> void:
	var database: RoomDatabase = load(ROOM_DATABASE_PATH) as RoomDatabase
	if database == null:
		push_error("ConfigDB：无法加载房间数据库：%s" % ROOM_DATABASE_PATH)
		return
	_index_entries(database.rooms, _rooms, "房间")

func _load_achievement_database() -> void:
	var database: AchievementDatabase = load(ACHIEVEMENT_DATABASE_PATH) as AchievementDatabase
	if database == null:
		push_error("ConfigDB：无法加载成就数据库：%s" % ACHIEVEMENT_DATABASE_PATH)
		return
	_index_entries(database.achievements, _achievements, "成就")
	_achievement_list.clear()
	for entry in database.achievements:
		if entry == null or entry.id == &"":
			continue
		# 只加入成功建索引的第一个同 id 资源，保持数据库声明顺序。
		if _achievements.get(entry.id) == entry:
			_achievement_list.append(entry)

## 把一组配置资源按 id 放进字典；空 id / 重复 id 会跳过并给出警告。
func _index_entries(entries: Array, target: Dictionary, kind: String) -> void:
	for entry in entries:
		if entry == null:
			push_warning("ConfigDB：%s清单中有空项，已跳过" % kind)
			continue
		var entry_id: StringName = entry.id
		if entry_id == &"":
			push_warning("ConfigDB：%s缺少 id，已跳过" % kind)
			continue
		if target.has(entry_id):
			push_warning("ConfigDB：%s id 重复：%s" % [kind, entry_id])
			continue
		target[entry_id] = entry

# ============================================================
# 引用完整性检查（只警告，不阻止启动）
# ============================================================

func _validate_references() -> void:
	for crop_id in _crops.keys():
		var crop: CropData = _crops[crop_id] as CropData
		if not _items.has(crop.seed_item_id):
			push_warning("ConfigDB：作物 %s 的种子物品 %s 不存在" % [crop.id, crop.seed_item_id])
		if not _items.has(crop.harvest_item_id):
			push_warning("ConfigDB：作物 %s 的收获物品 %s 不存在" % [crop.id, crop.harvest_item_id])
		if crop.stage_tiles.is_empty():
			push_warning("ConfigDB：作物 %s 没有配置生长阶段图块" % crop.id)

	for enemy_id in _enemies.keys():
		var enemy: EnemyData = _enemies[enemy_id] as EnemyData
		if enemy.drop_table_id != &"" and not _drop_tables.has(enemy.drop_table_id):
			push_warning("ConfigDB：敌人 %s 引用了不存在的掉落表 %s" % [enemy.id, enemy.drop_table_id])
		for skill_id in enemy.skill_ids:
			if not _skills.has(skill_id):
				push_warning("ConfigDB：敌人 %s 引用了不存在的技能 %s" % [enemy.id, skill_id])
		if enemy.scene_path != "" and not ResourceLoader.exists(enemy.scene_path, "PackedScene"):
			push_warning("ConfigDB：敌人 %s 的表现场景不存在：%s" % [enemy.id, enemy.scene_path])

	for skill_id in _skills.keys():
		var skill: SkillData = _skills[skill_id] as SkillData
		for effect_id in skill.effect_ids:
			if not _effects.has(effect_id):
				push_warning("ConfigDB：技能 %s 引用了不存在的效果 %s" % [skill.id, effect_id])

	for dialogue_id in _dialogues.keys():
		var dialogue: DialogueData = _dialogues[dialogue_id] as DialogueData
		if dialogue.next_dialogue_id != &"" and not _dialogues.has(dialogue.next_dialogue_id):
			push_warning("ConfigDB：对话 %s 的后续对话 %s 不存在" % [dialogue.id, dialogue.next_dialogue_id])

	for quest_id in _quests.keys():
		var quest: QuestData = _quests[quest_id] as QuestData
		for objective in quest.objectives:
			if objective == null:
				push_warning("ConfigDB：任务 %s 有空的 objective" % quest.id)
				continue
			if objective.objective_type == GameEnums.QuestObjectiveType.COLLECT_ITEM and objective.target_id != &"":
				if not _items.has(objective.target_id):
					push_warning("ConfigDB：任务 %s 的目标物品 %s 不存在" % [quest.id, objective.target_id])
		for reward_item_id in quest.reward_item_ids:
			if not _items.has(reward_item_id):
				push_warning("ConfigDB：任务 %s 的奖励物品 %s 不存在" % [quest.id, reward_item_id])
		if quest.reward_item_ids.size() != quest.reward_counts.size():
			push_warning("ConfigDB：任务 %s 的奖励物品与数量数量不一致" % quest.id)

	for room_id in _rooms.keys():
		var room: RoomData = _rooms[room_id] as RoomData
		if room.scene_path == "" or not ResourceLoader.exists(room.scene_path, "PackedScene"):
			push_warning("ConfigDB：房间 %s 的场景不存在：%s" % [room.id, room.scene_path])

# ============================================================
# 只读查询接口
# ============================================================

## 按 id 查询物品；不存在时返回 null。
func get_item(item_id: StringName) -> ItemData:
	return _items.get(item_id) as ItemData

## 按 id 查询作物；不存在时返回 null。
func get_crop(crop_id: StringName) -> CropData:
	return _crops.get(crop_id) as CropData

## 按种子物品 id 查询对应作物；不是种子时返回 null。
func get_crop_by_seed(seed_item_id: StringName) -> CropData:
	return _crop_by_seed.get(seed_item_id) as CropData

## 所有已配置的作物（用于新游戏发放初始种子等）。
func get_all_crops() -> Array[CropData]:
	var crops: Array[CropData] = []
	for crop_id in _crops.keys():
		var crop: CropData = _crops[crop_id] as CropData
		if crop != null:
			crops.append(crop)
	return crops

## 按 id 查询敌人；不存在时返回 null。
func get_enemy(enemy_id: StringName) -> EnemyData:
	return _enemies.get(enemy_id) as EnemyData

## 按 id 查询技能；不存在时返回 null。
func get_skill(skill_id: StringName) -> SkillData:
	return _skills.get(skill_id) as SkillData

## 按 id 查询效果；不存在时返回 null。
func get_effect(effect_id: StringName) -> EffectData:
	return _effects.get(effect_id) as EffectData

## 按 id 查询掉落表；不存在时返回 null。
func get_drop_table(drop_table_id: StringName) -> DropTable:
	return _drop_tables.get(drop_table_id) as DropTable

## 按 id 查询对话；不存在时返回 null。
func get_dialogue(dialogue_id: StringName) -> DialogueData:
	return _dialogues.get(dialogue_id) as DialogueData

## 按 id 查询任务；不存在时返回 null。
func get_quest(quest_id: StringName) -> QuestData:
	return _quests.get(quest_id) as QuestData

## 按 id 查询房间；不存在时返回 null。
func get_room(room_id: StringName) -> RoomData:
	return _rooms.get(room_id) as RoomData

## 按 id 查询成就；不存在时返回 null。
func get_achievement(achievement_id: StringName) -> AchievementData:
	return _achievements.get(achievement_id) as AchievementData

## 所有已配置成就（按数据库声明顺序，返回副本避免外部修改清单）。
func get_all_achievements() -> Array[AchievementData]:
	var result: Array[AchievementData] = []
	for entry in _achievement_list:
		result.append(entry)
	return result
