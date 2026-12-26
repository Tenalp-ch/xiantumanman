class_name FarmCarePanel
extends PanelContainer
## 灵田照料面板（HUD 右下角）。
##
## 只负责两件事：
## 1. 让玩家在“常规 / 浇水 / 施肥”三种灵田操作模式之间切换；
## 2. 显示 GameManager 发来的最近一次灵田反馈（播种 / 生长中 / 浇水 / 施肥 / 收获）。
##
## 它不直接改作物数据：切换模式只发 SignalBus.farm_care_mode_requested，
## 点击灵田仍由 FarmField → SignalBus.farm_cell_clicked → GameManager 处理。
## 布局全部在 farm_care_panel.tscn 中，本脚本只更新文字，不写位置 / 尺寸。

@onready var _normal_button: Button = %ModeNormal
@onready var _water_button: Button = %ModeWater
@onready var _fertilize_button: Button = %ModeFertilize
@onready var _mode_hint_label: Label = %ModeHintLabel
@onready var _feedback_label: Label = %FeedbackLabel

## 当前选中的照料模式（GameEnums.FarmCareMode）。
var _mode: int = GameEnums.FarmCareMode.NORMAL
## 背包里灵肥的数量；用于在“施肥”按钮上显示 ×N。
var _fertilizer_count: int = 0
## 最近一次反馈快照（由 farm_care_feedback 提供）。
var _feedback: Dictionary = {}
var _has_feedback: bool = false

func _ready() -> void:
	SignalBus.farm_care_mode_changed.connect(_on_mode_changed)
	SignalBus.farm_care_feedback.connect(_on_feedback)
	SignalBus.inventory_changed.connect(_on_inventory_changed)
	SignalBus.language_changed.connect(_on_language_changed)
	_normal_button.pressed.connect(_on_mode_button_pressed.bind(GameEnums.FarmCareMode.NORMAL))
	_water_button.pressed.connect(_on_mode_button_pressed.bind(GameEnums.FarmCareMode.WATER))
	_fertilize_button.pressed.connect(
		_on_mode_button_pressed.bind(GameEnums.FarmCareMode.FERTILIZE)
	)
	_refresh_all()

func _on_mode_changed(mode: int) -> void:
	_mode = clampi(mode, GameEnums.FarmCareMode.NORMAL, GameEnums.FarmCareMode.FERTILIZE)
	_refresh_mode_buttons()
	_refresh_mode_hint()

func _on_feedback(info: Dictionary) -> void:
	_feedback = info.duplicate(true)
	_has_feedback = true
	_refresh_feedback()

func _on_inventory_changed(items: Array, _selected_seed_id: StringName) -> void:
	_fertilizer_count = 0
	for entry in items:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var entry_data: Dictionary = entry
		if StringName(entry_data.get("id", &"")) == GameConstants.ITEM_SPIRIT_FERTILIZER:
			_fertilizer_count = int(entry_data.get("count", 0))
			break
	_refresh_mode_buttons()

func _on_language_changed(_language: String) -> void:
	_refresh_all()

func _on_mode_button_pressed(mode: int) -> void:
	SignalBus.farm_care_mode_requested.emit(mode)

func _refresh_all() -> void:
	_refresh_mode_buttons()
	_refresh_mode_hint()
	_refresh_feedback()

func _refresh_mode_buttons() -> void:
	_normal_button.text = _make_mode_text(GameEnums.FarmCareMode.NORMAL, Localization.t("常规"))
	_water_button.text = _make_mode_text(GameEnums.FarmCareMode.WATER, Localization.t("浇水"))
	var fertilize_text: String = "%s ×%d" % [Localization.t("施肥"), _fertilizer_count]
	_fertilize_button.text = _make_mode_text(GameEnums.FarmCareMode.FERTILIZE, fertilize_text)

## 当前模式前加 "▶ " 作为选中标记；模式切换后由 GameManager 广播回来再刷新。
func _make_mode_text(mode: int, label: String) -> String:
	if _mode == mode:
		return "▶ " + label
	return label

func _refresh_mode_hint() -> void:
	match _mode:
		GameEnums.FarmCareMode.WATER:
			_mode_hint_label.text = Localization.t("点击灵田：浇水（每株一次）")
		GameEnums.FarmCareMode.FERTILIZE:
			_mode_hint_label.text = Localization.t("点击灵田：施肥（消耗灵肥）")
		_:
			_mode_hint_label.text = Localization.t("点击灵田：播种 / 收获")

func _refresh_feedback() -> void:
	_feedback_label.text = _build_feedback_text()

## 把 GameManager 的反馈快照翻译成一句界面提示。
## 这里始终使用“动作 id + 作物 / 品质 id”，因此语言切换后可以完整重建。
func _build_feedback_text() -> String:
	if not _has_feedback:
		return Localization.t("点击灵田开始照料。")
	var action: StringName = StringName(_feedback.get("action", &""))
	var crop_id: StringName = StringName(_feedback.get("crop_id", &""))
	var crop_name: String = _get_crop_name(crop_id)
	var quality: int = int(_feedback.get("quality", 0))
	var quality_name: String = Localization.t(GameConstants.get_crop_quality_name(quality))
	var amount: int = int(_feedback.get("amount", 0))
	match action:
		GameConstants.FARM_FEEDBACK_PLANTED:
			return Localization.t("已播种：%s") % crop_name
		GameConstants.FARM_FEEDBACK_GROWING:
			return Localization.t("生长中：%s · %s") % [crop_name, quality_name]
		GameConstants.FARM_FEEDBACK_HARVESTED:
			return Localization.t("收获：%s ×%d · %s") % [crop_name, amount, quality_name]
		GameConstants.FARM_FEEDBACK_WATERED:
			return Localization.t("已浇水：%s · %s") % [crop_name, quality_name]
		GameConstants.FARM_FEEDBACK_WATER_ALREADY:
			return Localization.t("这块灵田已经浇过水了。")
		GameConstants.FARM_FEEDBACK_FERTILIZED:
			return Localization.t("已施肥：%s · %s") % [crop_name, quality_name]
		GameConstants.FARM_FEEDBACK_FERTILIZE_ALREADY:
			return Localization.t("这块灵田已经施过肥了。")
		GameConstants.FARM_FEEDBACK_NO_FERTILIZER:
			return Localization.t("灵肥不足。")
		GameConstants.FARM_FEEDBACK_CARE_EMPTY:
			return Localization.t("这里没有可照料的作物。")
		GameConstants.FARM_FEEDBACK_NO_SEED:
			return Localization.t("没有可播种的种子。")
		_:
			return Localization.t("点击灵田开始照料。")

func _get_crop_name(crop_id: StringName) -> String:
	if crop_id == &"":
		return ""
	var crop: CropData = ConfigDB.get_crop(crop_id)
	if crop == null:
		return String(crop_id)
	return Localization.t(crop.display_name)
