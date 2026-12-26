class_name TimeSystem
extends RefCounted
## 十二时辰时间系统（纯逻辑类，不依赖场景节点，也不直接引用 Autoload）。
##
## 核心规则（见 docs/DESIGN.md）：
## - 一个游戏日 = 十二时辰 = 现实时间 720 秒（12 分钟），每个时辰 = 现实 60 秒。
## - 时间连续流动；由 GameManager 在 PLAYING 阶段每帧调用 advance(delta) 推进。
##   加载、菜单、暂停等阶段不会调用 advance，所以时间会自然停住。
## - 为了让“一日”从清晨开始，本系统把卯时作为一日的第一个时辰，
##   顺序为：卯、辰、巳、午、未、申、酉、戌、亥、子、丑、寅。
## - 昼夜分段：卯=黎明；辰~申=白昼；酉=黄昏；戌~寅=夜晚。
## - 本类只负责计算并发信号；GameManager 会把它转发到 SignalBus，供 HUD / 表现层监听。

## 每当日期或时辰发生变化时发出。
## day：第几游戏日（从 1 开始）；shichen_index：0~11；day_phase：昼夜阶段。
signal time_changed(day: int, shichen_index: int, day_phase: GameEnums.DayPhase)

## 每个时辰对应的现实秒数。
const SECONDS_PER_SHICHEN: float = 60.0
## 一天包含的时辰数量。
const SHICHEN_PER_DAY: int = 12
## 一天对应的现实总秒数（12 分钟）。
const SECONDS_PER_DAY: float = SECONDS_PER_SHICHEN * float(SHICHEN_PER_DAY)
## 新游戏开始的日期。
const START_DAY: int = 1
## 新游戏开始的时辰序号（0 = 卯时，清晨）。
const START_SHICHEN_INDEX: int = 0

## 一天从卯时开始的十二时辰名称（下标 0~11）。
const SHICHEN_NAMES: Array[String] = [
	"卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥", "子", "丑", "寅",
]

## 当前游戏日（从 1 开始）。
var _day: int = START_DAY
## 当前这一天已经流逝的现实秒数（0.0 ~ 720.0）。
var _time_in_day: float = 0.0
## 上一次已知的时辰序号；用来判断是否跨过了时辰边界。
var _last_shichen_index: int = START_SHICHEN_INDEX

## 新游戏开始：重置到第 1 日卯时。
## 不在这里主动发信号；GameManager 会在游戏场景加载完成后广播初始时间。
func start_new_game() -> void:
	_day = START_DAY
	_time_in_day = 0.0
	_last_shichen_index = START_SHICHEN_INDEX

## 推进时间。delta 为现实秒数（通常来自 GameManager._process）。
## 每跨过一个时辰边界就发出一次 time_changed；跨过一天时日期会同时加一。
func advance(delta: float) -> void:
	if delta <= 0.0:
		return

	_time_in_day += delta
	# 用循环处理一帧内跨过整天的情况（例如未来实现“打坐快进”时）。
	while _time_in_day >= SECONDS_PER_DAY:
		_time_in_day -= SECONDS_PER_DAY
		_day += 1

	var current_shichen_index: int = get_shichen_index()
	if current_shichen_index != _last_shichen_index:
		_last_shichen_index = current_shichen_index
		time_changed.emit(_day, current_shichen_index, get_day_phase())

## 快进若干个时辰（例如在洞天内打坐 6 个时辰）。
## 会正确处理跨日；结束后广播一次 time_changed，让 HUD 与昼夜光照同步刷新。
func skip_shichen(count: int) -> void:
	if count <= 0:
		return

	_time_in_day += float(count) * SECONDS_PER_SHICHEN
	while _time_in_day >= SECONDS_PER_DAY:
		_time_in_day -= SECONDS_PER_DAY
		_day += 1

	_last_shichen_index = get_shichen_index()
	time_changed.emit(_day, _last_shichen_index, get_day_phase())

## 当前是第几游戏日。
func get_day() -> int:
	return _day

## 当前时辰序号（0 = 卯时 ... 11 = 寅时）。
func get_shichen_index() -> int:
	return mini(int(_time_in_day / SECONDS_PER_SHICHEN), SHICHEN_PER_DAY - 1)

## 当前这一天的流逝时间（秒）。
func get_time_in_day() -> float:
	return _time_in_day

## 从新游戏开始累计的时辰数（跨日继续累加，不清零）。
## 作物生长使用它作为时间基准：播种记下当前值，之后用差值判断生长阶段。
func get_total_shichen_count() -> int:
	return (_day - 1) * SHICHEN_PER_DAY + get_shichen_index()

## 从新游戏开始累计的游戏时间（秒，含跨日）。用于存档。
func get_elapsed_seconds() -> float:
	return float(_day - 1) * SECONDS_PER_DAY + _time_in_day

## 从存档的累计秒数恢复日期 / 时辰。
## 不主动发出 time_changed；GameManager 会在新场景准备好后广播当前时间。
func restore_elapsed_seconds(elapsed_seconds: float) -> void:
	var safe_elapsed: float = maxf(0.0, elapsed_seconds)
	var completed_days: int = int(floor(safe_elapsed / SECONDS_PER_DAY))
	_day = START_DAY + completed_days
	_time_in_day = safe_elapsed - float(completed_days) * SECONDS_PER_DAY
	# 浮点误差兜底：确保一天内的时间不会落在 [720, ...)。
	if _time_in_day >= SECONDS_PER_DAY:
		_time_in_day -= SECONDS_PER_DAY
		_day += 1
	elif _time_in_day < 0.0:
		_time_in_day = 0.0
	_last_shichen_index = get_shichen_index()

## 根据累计秒数纯计算日期 / 时辰（不创建实例；存档摘要等只读场景可直接使用）。
## 返回 {"day": int, "shichen_index": int}。
static func evaluate_elapsed_seconds(elapsed_seconds: float) -> Dictionary:
	var safe_elapsed: float = maxf(0.0, elapsed_seconds)
	var completed_days: int = int(floor(safe_elapsed / SECONDS_PER_DAY))
	var time_in_day: float = safe_elapsed - float(completed_days) * SECONDS_PER_DAY
	if time_in_day >= SECONDS_PER_DAY:
		time_in_day -= SECONDS_PER_DAY
		completed_days += 1
	elif time_in_day < 0.0:
		time_in_day = 0.0
	var shichen_index: int = mini(int(time_in_day / SECONDS_PER_SHICHEN), SHICHEN_PER_DAY - 1)
	return {
		"day": START_DAY + completed_days,
		"shichen_index": shichen_index,
	}

## 当前昼夜阶段。
func get_day_phase() -> GameEnums.DayPhase:
	return get_phase_for_shichen(get_shichen_index())

## 把时辰序号换算成昼夜阶段（纯计算，不依赖实例状态）。
static func get_phase_for_shichen(shichen_index: int) -> GameEnums.DayPhase:
	if shichen_index == 0:
		return GameEnums.DayPhase.DAWN
	if shichen_index >= 7:
		return GameEnums.DayPhase.NIGHT
	if shichen_index == 6:
		return GameEnums.DayPhase.DUSK
	return GameEnums.DayPhase.DAY

## 时辰序号 → 中文名称（不含“时”字，例如 0 → "卯"）。
static func get_shichen_name(shichen_index: int) -> String:
	var safe_index: int = clampi(shichen_index, 0, SHICHEN_NAMES.size() - 1)
	return SHICHEN_NAMES[safe_index]

## 昼夜阶段 → 中文名称，用于界面显示。
static func get_phase_name(day_phase: GameEnums.DayPhase) -> String:
	if day_phase == GameEnums.DayPhase.DAWN:
		return "黎明"
	if day_phase == GameEnums.DayPhase.DUSK:
		return "黄昏"
	if day_phase == GameEnums.DayPhase.NIGHT:
		return "夜晚"
	return "白昼"
