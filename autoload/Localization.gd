extends Node
## 本地化管理（Autoload：Localization）。
##
## 设计目标：
## - 简体中文是“源文本”：界面和配置里的中文原样就是翻译 key；
## - 英文等语言放在 localization/translations.json 中，按“中文源文本 → 目标语言文本”查找；
## - 界面脚本只调用 `Localization.t("中文源文本")`，配置数据（物品名 / 对话 / 成就等）
##   在显示时同样用 `Localization.t(data.display_name)` 之类的写法；
## - 静态场景文字（Label / Button 的 text）由本服务在节点加入场景树时自动登记源文本，
##   切换语言时再统一刷新；动态文字由对应脚本监听 `SignalBus.language_changed` 重新设置。
##
## 不翻译：控制台里的调试 / 错误提示。它们只给开发者看。

const LANGUAGE_ZH: String = "zh_CN"
const LANGUAGE_EN: String = "en"
const TRANSLATION_PATH: String = "res://localization/translations.json"
## 记录静态控件中文源文本的元数据键。
const SOURCE_META: StringName = &"_l10n_source"

## 语言代码 -> { 中文源文本: 目标文本 }
var _dictionaries: Dictionary = {}
## 所有语言里出现过的源文本集合，用于判断某个静态文字是否需要登记。
var _known_sources: Dictionary = {}
var _language: String = LANGUAGE_ZH

func _ready() -> void:
	_load_translations()
	# SettingsManager 在 Localization 之前初始化；直接读取当前语言。
	_language = SettingsManager.get_settings().language
	SignalBus.settings_changed.connect(_on_settings_changed)
	get_tree().node_added.connect(_on_node_added)

## 当前语言代码："zh_CN" 或 "en"。
func get_language() -> String:
	return _language

## 把中文源文本翻译成当前语言；当前语言没有对应翻译时原样返回。
func t(source: String) -> String:
	if source == "" or _language == LANGUAGE_ZH:
		return source
	var dictionary: Dictionary = _dictionaries.get(_language, {})
	return String(dictionary.get(source, source))

## 是否存在以这段中文为 key 的翻译（测试与覆盖率检查使用）。
func has_translation(source: String) -> bool:
	return _known_sources.has(source)

func _load_translations() -> void:
	if not FileAccess.file_exists(TRANSLATION_PATH):
		push_warning("Localization：找不到翻译文件：%s" % TRANSLATION_PATH)
		return
	var file: FileAccess = FileAccess.open(TRANSLATION_PATH, FileAccess.READ)
	if file == null:
		push_warning("Localization：无法读取翻译文件：%s" % TRANSLATION_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Localization：翻译文件格式不正确（顶层必须是 JSON 对象）：%s" % TRANSLATION_PATH)
		return
	for language_key in parsed.keys():
		var language: String = String(language_key)
		var table: Variant = parsed[language_key]
		if typeof(table) != TYPE_DICTIONARY:
			push_warning("Localization：语言 %s 的翻译表格式不正确，已跳过。" % language)
			continue
		_dictionaries[language] = table
		for source in table.keys():
			_known_sources[String(source)] = true

func _on_settings_changed(settings: SettingsData) -> void:
	if settings == null:
		return
	var new_language: String = settings.language
	if new_language == _language:
		return
	_language = new_language
	# 先统一刷新静态控件，再广播 language_changed，让动态文字脚本在之后重新套用当前数据。
	_apply_language_to_tree()
	SignalBus.language_changed.emit(_language)

func _apply_language_to_tree() -> void:
	var root: Window = get_tree().root
	if root != null:
		_apply_recursive(root)

func _apply_recursive(node: Node) -> void:
	if node.has_meta(SOURCE_META):
		var source: String = String(node.get_meta(SOURCE_META))
		node.set("text", t(source))
	for child in node.get_children():
		_apply_recursive(child)

## 节点进入场景树时登记静态文字；动态文字由脚本自己刷新，也可以调用 apply_source_text。
func _on_node_added(node: Node) -> void:
	if not (node is Label or node is Button):
		return
	var control: Control = node as Control
	if control.has_meta(SOURCE_META):
		return
	var source: String = String(control.get("text"))
	if source == "" or not _known_sources.has(source):
		return
	control.set_meta(SOURCE_META, source)
	control.set("text", t(source))
