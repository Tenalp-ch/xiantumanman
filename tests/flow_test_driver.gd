extends Node
## 端到端冒烟测试驱动器（仅开发自检使用）。
##
## 测试链路：
## 启动页 → 主菜单 → 开始新游戏 → 游戏主场景
## → 时间 HUD / 黎明光照 / 16×16 图块 / 相机 / 碰撞检查
## → 玩家移动与相机跟随
## → 点击蒲团打坐（快进 6 个时辰，进入黄昏）
## → 加速时间到夜晚（检查夜晚环境光与玩家光源）
## → Esc 暂停（检查时间冻结）→ Esc 恢复
## → 再次暂停并点击「继续游戏」→ 再次暂停并点击「返回主菜单」
## → 回到主菜单。
##
## 运行方式（开发自检）：
##   godot --headless --path . res://tests/flow_test.tscn
##
## 说明：
## - 测试里用 Engine.time_scale 加速时间是为了不真的干等几分钟，不影响正式游戏逻辑；
## - 用 Input.parse_input_event 模拟真实的 Esc 按键，用按钮的 pressed 信号模拟点击。

const TIMEOUT_SECONDS: float = 10.0
const PLATFORM_TEST_STORAGE: String = "user://test_platform_flow"
const SETTINGS_TEST_PATH: String = "user://test_settings_flow.tres"

var _failed_signals: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SignalBus.scene_load_failed.connect(_on_scene_load_failed)
	_run_test.call_deferred()

func _on_scene_load_failed(scene_path: String) -> void:
	_failed_signals += 1
	push_error("FlowTest：收到场景加载失败信号：%s" % scene_path)

func _run_test() -> void:
	await get_tree().process_frame
	print("FLOW_TEST: 开始")
	# 使用独立的测试存档目录，避免污染真实存档；并在开始前清空旧测试存档。
	SaveManager.save_root = "user://test_saves_flow"
	SaveManager.delete_all_slots()
	# 使用独立的本地平台存储，避免把测试中解锁的成就写进真实成就文件。
	Platform.use_local_storage(PLATFORM_TEST_STORAGE)
	_remove_test_platform_file()
	# 隔离设置文件，保证测试默认在简体中文界面下运行；不影响真实设置。
	SettingsManager.settings_path = SETTINGS_TEST_PATH
	_remove_test_settings_file()
	SettingsManager.load_settings()

	# 1. 启动页 → 主菜单（直接切到启动页，让 GameManager 保持 BOOT 阶段）
	var err: Error = get_tree().change_scene_to_file(GameConstants.SCENE_BOOT)
	if err != OK:
		_fail("无法打开启动页，错误码：%d" % err)
		return
	if not await _wait_for_scene(GameConstants.SCENE_MAIN_MENU):
		_fail("启动页未能在限定时间内进入主菜单")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("进入主菜单后，流程阶段没有切换到 MENU")
		return
	await get_tree().process_frame
	print("FLOW_TEST: 启动页 → 主菜单 OK")

	# 1.5 主菜单页面导航：设置 → 返回；制作名单 → 返回。
	var settings_button := get_tree().current_scene.get_node_or_null("Center/MenuPanel/MenuBox/SettingsButton") as Button
	if settings_button == null:
		_fail("主菜单中找不到「设置」按钮")
		return
	settings_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_SETTINGS):
		_fail("点击设置后未进入设置界面")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("设置界面阶段不是 MENU")
		return
	await get_tree().process_frame
	var settings_back := get_tree().current_scene.get_node_or_null("Center/Panel/Box/BackButton") as Button
	if settings_back == null:
		_fail("设置界面中找不到「返回主菜单」按钮")
		return
	settings_back.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_MAIN_MENU):
		_fail("设置界面返回主菜单失败")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("从设置返回后，流程阶段不是 MENU")
		return
	var credits_button := get_tree().current_scene.get_node_or_null("Center/MenuPanel/MenuBox/CreditsButton") as Button
	if credits_button == null:
		_fail("主菜单中找不到「制作名单」按钮")
		return
	credits_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_CREDITS):
		_fail("点击制作名单后未进入制作名单界面")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("制作名单界面阶段不是 MENU")
		return
	await get_tree().process_frame
	var credits_back := get_tree().current_scene.get_node_or_null("Center/Panel/Box/BackButton") as Button
	if credits_back == null:
		_fail("制作名单中找不到「返回主菜单」按钮")
		return
	credits_back.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_MAIN_MENU):
		_fail("制作名单返回主菜单失败")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("从制作名单返回后，流程阶段不是 MENU")
		return
	await get_tree().process_frame
	print("FLOW_TEST: 设置与制作名单页面导航 OK")

	# 2. 主菜单点击「开始新游戏」
	var new_game_button := get_tree().current_scene.get_node_or_null("Center/MenuPanel/MenuBox/NewGameButton") as Button
	if new_game_button == null:
		_fail("主菜单中找不到“开始新游戏”按钮")
		return
	new_game_button.pressed.emit()

	if not await _wait_for_scene(GameConstants.SCENE_GAME_MAIN):
		_fail("点击开始新游戏后未能进入游戏主场景")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.PLAYING):
		_fail("进入游戏主场景后，流程阶段没有切换到 PLAYING")
		return
	await get_tree().process_frame
	print("FLOW_TEST: 主菜单 → 游戏主场景 OK")

	# 3. 基础检查：时间 HUD、房间相机、暂停菜单、昼夜光照、玩家、光源、图块尺寸
	var current_scene: Node = get_tree().current_scene
	var time_label := current_scene.get_node_or_null("HUDLayer/HUD/TopBarMargin/TopBar/TimePanel/TimeLabel") as Label
	if time_label == null:
		_fail("HUD 中找不到时间标签")
		return
	if time_label.text != "第 1 日 · 卯时 · 黎明":
		_fail("HUD 初始时间不正确：%s" % time_label.text)
		return

	var room_camera := current_scene.get_node_or_null("World/Room/Camera2D") as Camera2D
	if room_camera == null or not room_camera.is_current():
		_fail("房间相机没有生效")
		return

	var pause_menu := current_scene.get_node_or_null("PopupLayer/PauseMenu") as Control
	if pause_menu == null:
		_fail("游戏主场景中找不到暂停菜单")
		return
	if pause_menu.visible:
		_fail("暂停菜单在未暂停时不应显示")
		return

	var day_night := current_scene.get_node_or_null("World/Room/DayNight") as CanvasModulate
	if day_night == null:
		_fail("房间中找不到昼夜环境光节点 DayNight")
		return
	if not day_night.color.is_equal_approx(DayNightPalette.get_ambient_color(GameEnums.DayPhase.DAWN)):
		_fail("初始环境光应为黎明颜色，实际=%s" % str(day_night.color))
		return

	var player := current_scene.get_node_or_null("World/Room/YSortRoot/Player") as CharacterBody2D
	if player == null:
		_fail("游戏主场景中找不到玩家节点")
		return
	var night_light := player.get_node_or_null("NightLight") as PointLight2D
	if night_light == null:
		_fail("玩家节点下找不到 NightLight 光源")
		return
	if not is_equal_approx(night_light.energy, DayNightPalette.get_night_light_energy(GameEnums.DayPhase.DAWN)):
		_fail("黎明时玩家光源能量不正确：%.2f" % night_light.energy)
		return

	var ground := current_scene.get_node_or_null("World/Room/Ground") as TileMapLayer
	if ground == null or ground.tile_set == null:
		_fail("房间中找不到地面 TileMapLayer 或 TileSet")
		return
	if ground.tile_set.tile_size != Vector2i(16, 16):
		_fail("图块尺寸应为 16×16，实际=%s" % str(ground.tile_set.tile_size))
		return

	print("FLOW_TEST: 时间 HUD、黎明光照、16×16 图块、相机与暂停菜单 OK")

	# 4. 加载页应已销毁
	await get_tree().process_frame
	await get_tree().process_frame
	if get_node_or_null("/root/SceneRouter").get_child_count() != 0:
		_fail("加载页在切换完成后仍然存在")
		return

	# 5. 验证 TileMapLayer 的碰撞对齐（16px 图块）：
	#    (24,24) 是左上角 2 格厚岩壁中 (1,1) 格中心，应当有碰撞；
	#    (56,56) 是草地格 (3,3) 中心，应当没有碰撞。
	await get_tree().physics_frame
	var space_state := player.get_world_2d().direct_space_state
	var point_query := PhysicsPointQueryParameters2D.new()
	point_query.collision_mask = 1
	point_query.position = Vector2(24, 24)
	var wall_hits: Array = space_state.intersect_point(point_query)
	if wall_hits.is_empty():
		_fail("岩壁图块内部没有碰撞（TileSet 碰撞可能偏移或缺失）")
		return
	point_query.position = Vector2(56, 56)
	var open_hits: Array = space_state.intersect_point(point_query)
	if not open_hits.is_empty():
		_fail("草地格中心不应有碰撞")
		return
	print("FLOW_TEST: 岩壁碰撞 OK")

	# 6. 模拟按住“向右”一小段时间：玩家移动，相机跟随
	var start_x: float = player.global_position.x
	Input.action_press(GameConstants.ACTION_MOVE_RIGHT)
	await get_tree().create_timer(0.35).timeout
	Input.action_release(GameConstants.ACTION_MOVE_RIGHT)
	if player.global_position.x <= start_x + 10.0:
		_fail("玩家没有按输入方向移动（start_x=%.1f, now_x=%.1f）" % [start_x, player.global_position.x])
		return
	print("FLOW_TEST: 玩家移动 OK（x: %.1f → %.1f）" % [start_x, player.global_position.x])
	await get_tree().physics_frame
	if room_camera.global_position.distance_to(player.global_position) > 5.0:
		_fail("房间相机没有跟随玩家（相机=%s，玩家=%s）" % [str(room_camera.global_position), str(player.global_position)])
		return
	print("FLOW_TEST: 相机跟随 OK")

	# 7. 灵田与背包最小闭环：在背包里切换种子 → 在灵田播种 → 打坐催熟 → 收获入包
	var crops: Array[CropData] = ConfigDB.get_all_crops()
	if crops.size() < 2:
		_fail("ConfigDB 中至少需要 2 个作物配置，实际=%d" % crops.size())
		return
	var target_crop: CropData = crops[1]
	var target_seed_data: ItemData = ConfigDB.get_item(target_crop.seed_item_id)
	if target_seed_data == null:
		_fail("找不到目标种子的 ItemData 配置")
		return

	var inventory_panel := current_scene.get_node_or_null("HUDLayer/HUD/InventoryPanel") as Control
	if inventory_panel == null:
		_fail("HUD 中找不到背包面板 InventoryPanel")
		return
	await get_tree().process_frame

	var seed_button := _find_inventory_button(inventory_panel, target_seed_data.display_name)
	if seed_button == null:
		_fail("背包面板中找不到种子按钮：%s" % target_seed_data.display_name)
		return
	# 用真实鼠标点击背包里的种子按钮，验证 HUD 的鼠标过滤层级不会挡住背包界面。
	var seed_button_center: Vector2 = seed_button.get_global_rect().get_center()
	await _push_mouse_click(seed_button_center)
	await get_tree().process_frame
	if _find_inventory_button(inventory_panel, "▶ " + target_seed_data.display_name) == null:
		_fail("点击种子按钮后没有切换当前选中的种子")
		return

	var farm_field := current_scene.get_node_or_null("World/Room/FarmField") as FarmField
	var crops_layer := current_scene.get_node_or_null("World/Room/Crops") as TileMapLayer
	if farm_field == null or crops_layer == null:
		_fail("房间中找不到 FarmField 或 Crops 图层")
		return
	var origin_cell: Vector2i = crops_layer.get("origin_cell")
	var farm_cell := Vector2i(5, 5)
	var crop_layer_cell := origin_cell + farm_cell
	var tile_size: int = int(farm_field.tile_size)

	_click_farm_cell(farm_field, farm_cell, tile_size)
	await get_tree().process_frame
	if not _expect_crop_tile(crops_layer, crop_layer_cell, target_crop.stage_tiles[0]):
		return
	var seed_button_after_plant := _find_inventory_button(inventory_panel, target_seed_data.display_name)
	if seed_button_after_plant == null or not seed_button_after_plant.text.contains("×3"):
		_fail("播种后种子数量应从 4 变成 3")
		return
	print("FLOW_TEST: 选择种子、播种与背包扣减 OK")

	# 8. 点击打坐蒲团：从卯时快进 6 个时辰 → 第 1 日酉时（黄昏）
	var meditation_spot := current_scene.get_node_or_null("World/Room/MeditationSpot") as Area2D
	if meditation_spot == null:
		_fail("房间中找不到打坐蒲团 MeditationSpot")
		return
	var click_event := InputEventMouseButton.new()
	click_event.button_index = MOUSE_BUTTON_LEFT
	click_event.pressed = true
	meditation_spot.input_event.emit(get_viewport(), click_event, 0)
	if time_label.text != "第 1 日 · 酉时 · 黄昏":
		_fail("点击蒲团后时间应为「第 1 日 · 酉时 · 黄昏」，实际：%s" % time_label.text)
		return
	if not day_night.color.is_equal_approx(DayNightPalette.get_ambient_color(GameEnums.DayPhase.DUSK)):
		_fail("打坐后环境光没有切换到黄昏颜色")
		return
	if not is_equal_approx(night_light.energy, DayNightPalette.get_night_light_energy(GameEnums.DayPhase.DUSK)):
		_fail("打坐后玩家光源能量没有切换到黄昏数值")
		return
	print("FLOW_TEST: 打坐快进 6 个时辰与黄昏光照 OK")

	# 8.1 打坐快进后，刚种下的清心草（3 个时辰成熟）应已成熟；点击同一格收获
	if not _expect_crop_tile(crops_layer, crop_layer_cell, target_crop.stage_tiles[target_crop.stage_tiles.size() - 1]):
		return
	_click_farm_cell(farm_field, farm_cell, tile_size)
	await get_tree().process_frame
	if crops_layer.get_cell_source_id(crop_layer_cell) != -1:
		_fail("收获后作物图块没有被清除")
		return
	var harvest_data: ItemData = ConfigDB.get_item(target_crop.harvest_item_id)
	if harvest_data == null:
		_fail("找不到收获物的 ItemData 配置")
		return
	# 注意：清心草种子按钮的文字包含“清心草”，所以用“名称 + 空格 + ×”来精确找收获物那一行。
	var harvest_button := _find_inventory_button(inventory_panel, harvest_data.display_name + " ×")
	if harvest_button == null or not harvest_button.text.contains("×%d" % target_crop.harvest_count):
		_fail("收获后背包中应出现 %s ×%d" % [harvest_data.display_name, target_crop.harvest_count])
		return
	var seed_button_after_harvest := _find_inventory_button(inventory_panel, target_seed_data.display_name)
	if seed_button_after_harvest == null or not seed_button_after_harvest.text.contains("×4"):
		_fail("收获后应返还 1 个种子，数量回到 4")
		return
	print("FLOW_TEST: 打坐催熟、收获与背包入账 OK")

	# 8.1.1 模拟一次地面拾取（事件总线 → GameManager → 背包），确认拾取入包链路可用。
	SignalBus.item_pickup_requested.emit(&"spirit_grass", 1)
	await get_tree().process_frame
	var picked_herb_button := _find_inventory_button(inventory_panel, "灵草 ×")
	if picked_herb_button == null or not picked_herb_button.text.contains("×1"):
		_fail("模拟拾取灵草后背包应出现「灵草 ×1」")
		return
	print("FLOW_TEST: 地面拾取入包 OK")

	# 8.1.2 灵田照料：在 HUD 右下角切换到浇水 / 施肥模式，点击新作物验证照料链路。
	var farm_care_panel := current_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel"
	) as FarmCarePanel
	var care_feedback := current_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel/VBox/FeedbackLabel"
	) as Label
	var mode_normal := current_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel/VBox/ModeRow/ModeNormal"
	) as Button
	var mode_water := current_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel/VBox/ModeRow/ModeWater"
	) as Button
	var mode_fertilize := current_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel/VBox/ModeRow/ModeFertilize"
	) as Button
	if farm_care_panel == null or care_feedback == null or mode_normal == null \
			or mode_water == null or mode_fertilize == null:
		_fail("HUD 中找不到灵田照料面板或其按钮 / 反馈标签")
		return
	var care_cell := Vector2i(8, 5)
	_click_farm_cell(farm_field, care_cell, tile_size)
	await get_tree().process_frame
	mode_water.pressed.emit()
	await get_tree().process_frame
	if not mode_water.text.contains("▶ 浇水"):
		_fail("点击浇水模式后按钮未显示选中")
		return
	_click_farm_cell(farm_field, care_cell, tile_size)
	await get_tree().process_frame
	if not care_feedback.text.contains("已浇水") or not care_feedback.text.contains("清心草"):
		_fail("浇水后照料面板没有显示预期反馈，实际：%s" % care_feedback.text)
		return
	mode_fertilize.pressed.emit()
	await get_tree().process_frame
	_click_farm_cell(farm_field, care_cell, tile_size)
	await get_tree().process_frame
	if not care_feedback.text.contains("已施肥") or not care_feedback.text.contains("上品"):
		_fail("施肥后照料面板没有显示预期反馈，实际：%s" % care_feedback.text)
		return
	if not mode_fertilize.text.contains("×4"):
		_fail("施肥后灵肥数量应从 5 减到 4，实际按钮：%s" % mode_fertilize.text)
		return
	mode_normal.pressed.emit()
	await get_tree().process_frame
	if not mode_normal.text.contains("▶ 常规"):
		_fail("切回常规模式失败")
		return
	print("FLOW_TEST: 灵田照料模式、浇水与施肥 OK")

	# 8.2 用真实鼠标输入（Viewport.push_input）点击灵田里另一个格子，验证「鼠标拾取 → FarmField → 播种」整条链路。
	var real_click_cell := Vector2i(15, 10)
	var real_click_tile_cell := origin_cell + real_click_cell
	var real_click_screen := _farm_cell_viewport_position(farm_field, real_click_cell, tile_size)
	await _push_mouse_click(real_click_screen)
	await get_tree().process_frame
	if not _expect_crop_tile(crops_layer, real_click_tile_cell, target_crop.stage_tiles[0]):
		return
	print("FLOW_TEST: 真实鼠标点击灵田 OK（屏幕坐标 %s）" % str(real_click_screen))

	# 9. 加速时间到夜晚（仅测试用）；检查夜晚环境光和玩家光源
	Engine.time_scale = 120.0
	var night_deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < night_deadline and not time_label.text.contains("夜晚"):
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if not time_label.text.contains("夜晚"):
		_fail("时间没有推进到夜晚，当前：%s" % time_label.text)
		return
	if not day_night.color.is_equal_approx(DayNightPalette.get_ambient_color(GameEnums.DayPhase.NIGHT)):
		_fail("夜晚环境光颜色不正确")
		return
	if not is_equal_approx(night_light.energy, DayNightPalette.get_night_light_energy(GameEnums.DayPhase.NIGHT)):
		_fail("夜晚玩家光源能量不正确")
		return
	print("FLOW_TEST: 夜晚光照与玩家光源 OK（%s）" % time_label.text)

	# 9. 按 Esc 暂停：流程阶段、场景树暂停、暂停菜单显示，且时间冻结
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	if not get_tree().paused:
		_fail("按 Esc 后场景树没有暂停")
		return
	if GameManager.get_phase() != GameEnums.GamePhase.PAUSED:
		_fail("按 Esc 后流程阶段不是 PAUSED")
		return
	if not pause_menu.visible:
		_fail("按 Esc 后暂停菜单没有显示")
		return
	var paused_label: String = time_label.text
	Engine.time_scale = 120.0
	await get_tree().create_timer(0.6, true, false, true).timeout
	Engine.time_scale = 1.0
	if time_label.text != paused_label:
		_fail("暂停期间时间仍在流逝（%s → %s）" % [paused_label, time_label.text])
		return
	print("FLOW_TEST: Esc 暂停与时间冻结 OK")

	# 10. 暂停时再按 Esc：恢复游戏
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().paused:
		_fail("暂停时再按 Esc 没有恢复")
		return
	if GameManager.get_phase() != GameEnums.GamePhase.PLAYING:
		_fail("Esc 恢复后流程阶段不是 PLAYING")
		return
	if pause_menu.visible:
		_fail("恢复后暂停菜单仍然显示")
		return
	print("FLOW_TEST: Esc 恢复 OK")

	# 11. 再次暂停，点击「继续游戏」按钮
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	if not get_tree().paused or not pause_menu.visible:
		_fail("第二次暂停失败")
		return
	var resume_button := pause_menu.get_node_or_null("Center/Panel/Box/ResumeButton") as Button
	if resume_button == null:
		_fail("暂停菜单中找不到「继续游戏」按钮")
		return
	resume_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().paused or GameManager.get_phase() != GameEnums.GamePhase.PLAYING:
		_fail("点击「继续游戏」没有恢复")
		return
	print("FLOW_TEST: 继续游戏按钮 OK")

	# 12. 再次暂停，点击「返回主菜单」：应先解除暂停，再回到主菜单
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	await get_tree().process_frame
	if not get_tree().paused or not pause_menu.visible:
		_fail("第三次暂停失败")
		return
	var return_button := pause_menu.get_node_or_null("Center/Panel/Box/ReturnToMenuButton") as Button
	if return_button == null:
		_fail("暂停菜单中找不到「返回主菜单」按钮")
		return
	var time_before_return: String = time_label.text
	return_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_MAIN_MENU):
		_fail("暂停菜单返回主菜单失败")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("返回主菜单后，流程阶段没有切换到 MENU")
		return
	if get_tree().paused:
		_fail("回到主菜单后场景树仍处于暂停")
		return
	print("FLOW_TEST: 暂停菜单返回主菜单 OK")

	# 13. 返回主菜单时应已自动存档；主菜单显示「继续游戏」，点击后恢复时间与背包 / 灵田。
	if not SaveManager.has_any_save():
		_fail("返回主菜单后应已生成自动存档")
		return
	var continue_button := get_tree().current_scene.get_node_or_null("Center/MenuPanel/MenuBox/ContinueButton") as Button
	if continue_button == null:
		_fail("主菜单中找不到「继续游戏」按钮")
		return
	if not continue_button.visible:
		_fail("存在存档时主菜单的「继续游戏」按钮应当可见")
		return
	# 把时间缩放设为 0，确保读档后检查时间文字时不会因为等待帧而跨过时辰边界。
	Engine.time_scale = 0.0
	continue_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_GAME_MAIN):
		_fail("点击继续游戏后未能进入游戏主场景")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.PLAYING):
		_fail("继续游戏后流程阶段没有切换到 PLAYING")
		return
	await get_tree().process_frame

	var restored_scene: Node = get_tree().current_scene
	var restored_time_label := restored_scene.get_node_or_null("HUDLayer/HUD/TopBarMargin/TopBar/TimePanel/TimeLabel") as Label
	if restored_time_label == null:
		_fail("继续游戏后的 HUD 中找不到时间标签")
		return
	if restored_time_label.text != time_before_return:
		_fail("继续游戏后的时间不正确（期望=%s，实际=%s）" % [time_before_return, restored_time_label.text])
		return
	Engine.time_scale = 1.0

	var restored_inventory_panel := restored_scene.get_node_or_null("HUDLayer/HUD/InventoryPanel") as Control
	if restored_inventory_panel == null:
		_fail("继续游戏后的 HUD 中找不到背包面板")
		return
	await get_tree().process_frame
	var restored_picked_herb := _find_inventory_button(restored_inventory_panel, "灵草 ×")
	var restored_harvested_herb := _find_inventory_button(restored_inventory_panel, "清心草 ×")
	if restored_picked_herb == null or not restored_picked_herb.text.contains("×1"):
		_fail("继续游戏后背包中应保留「灵草 ×1」")
		return
	if restored_harvested_herb == null or not restored_harvested_herb.text.contains("×2"):
		_fail("继续游戏后背包中应保留「清心草 ×2」")
		return

	var restored_crops := restored_scene.get_node_or_null("World/Room/Crops") as TileMapLayer
	if restored_crops == null:
		_fail("继续游戏后的房间中找不到作物图层")
		return
	if restored_crops.get_cell_source_id(real_click_tile_cell) == -1:
		_fail("继续游戏后灵田作物图块没有恢复")
		return
	print("FLOW_TEST: 自动存档与继续游戏恢复 OK")

	# 14. NPC 对话：大能元神的交互 id 应来自 dialogue id；对话框显示并按点击推进。
	var npc_interactable := restored_scene.get_node_or_null(
		"World/Room/YSortRoot/NpcMentor/Interactable"
	) as InteractableBase
	if npc_interactable == null:
		_fail("房间中找不到大能元神的交互区")
		return
	if npc_interactable.interaction_id != &"dialogue:mentor_intro":
		_fail("大能元神的 interaction_id 应为 dialogue:mentor_intro，实际=%s" % npc_interactable.interaction_id)
		return
	var dialogue_box := restored_scene.get_node_or_null("HUDLayer/HUD/DialogueBox") as Control
	if dialogue_box == null:
		_fail("HUD 中找不到对话框 DialogueBox")
		return
	var speaker_label := dialogue_box.get_node_or_null("Panel/VBox/SpeakerLabel") as Label
	var line_label := dialogue_box.get_node_or_null("Panel/VBox/LineLabel") as Label
	if speaker_label == null or line_label == null:
		_fail("对话框缺少说话人或台词标签")
		return
	if dialogue_box.visible:
		_fail("对话尚未开始前对话框不应显示")
		return
	npc_interactable.interact()
	await get_tree().process_frame
	if not dialogue_box.visible:
		_fail("点击 NPC 后对话框没有显示")
		return
	if speaker_label.text != "大能元神":
		_fail("对话框说话人应为大能元神，实际=%s" % speaker_label.text)
		return
	if line_label.text != "……":
		_fail("对话第一句不正确：%s" % line_label.text)
		return
	await _push_mouse_click(get_viewport().get_visible_rect().get_center())
	if line_label.text != "小友，你既得此洞天，便是有缘。":
		_fail("第一下点击后对话没有推进到第二句，实际=%s" % line_label.text)
		return
	await _push_mouse_click(get_viewport().get_visible_rect().get_center())
	if line_label.text != "洞天荒废已久，先从这前庭的灵田开始吧。":
		_fail("第二下点击后对话没有推进到第三句，实际=%s" % line_label.text)
		return
	await _push_mouse_click(get_viewport().get_visible_rect().get_center())
	await get_tree().process_frame
	if dialogue_box.visible:
		_fail("最后一句点击后对话框应隐藏")
		return
	print("FLOW_TEST: NPC 对话与对话框 OK")

	# 15. 成就：播种 / 收获 / 对话应触发本地平台成就（使用独立测试存储）。
	if not Platform.is_achievement_unlocked(GameConstants.ACHIEVEMENT_FIRST_PLANT):
		_fail("第一次播种后应解锁 first_plant 成就")
		return
	if not Platform.is_achievement_unlocked(GameConstants.ACHIEVEMENT_FIRST_HARVEST):
		_fail("第一次收获后应解锁 first_harvest 成就")
		return
	if not Platform.is_achievement_unlocked(GameConstants.ACHIEVEMENT_FIRST_DIALOGUE):
		_fail("第一次对话后应解锁 first_dialogue 成就")
		return
	print("FLOW_TEST: 成就解锁 OK")

	# 16. 暂停菜单手动存档：打开「存档 / 读档」，把当前进度保存到手动槽 1。
	Engine.time_scale = 1.0
	SignalBus.pause_requested.emit()
	if not await _wait_for_phase(GameEnums.GamePhase.PAUSED):
		_fail("打开暂停菜单失败（准备手动存档）")
		return
	await get_tree().process_frame
	var manual_pause_menu := restored_scene.get_node_or_null("PopupLayer/PauseMenu") as Control
	if manual_pause_menu == null or not manual_pause_menu.visible:
		_fail("暂停后找不到可见的暂停菜单")
		return
	var manual_time_label := restored_scene.get_node_or_null("HUDLayer/HUD/TopBarMargin/TopBar/TimePanel/TimeLabel") as Label
	if manual_time_label == null:
		_fail("手动存档前面板中找不到时间标签")
		return
	var manual_save_time_text: String = manual_time_label.text
	var pause_save_panel_button := manual_pause_menu.get_node_or_null("Center/Panel/Box/SaveLoadButton") as Button
	if pause_save_panel_button == null:
		_fail("暂停菜单中找不到「存档 / 读档」按钮")
		return
	pause_save_panel_button.pressed.emit()
	await get_tree().process_frame
	var save_panel := manual_pause_menu.get_node_or_null("SaveLoadPanel") as SaveLoadPanel
	if save_panel == null or not save_panel.visible:
		_fail("点击「存档 / 读档」后存档面板没有显示")
		return
	var slot1_save_button := save_panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Actions/SaveButton") as Button
	if slot1_save_button == null:
		_fail("存档面板中找不到手动槽 1 的保存按钮")
		return
	slot1_save_button.pressed.emit()
	await get_tree().process_frame
	if not SaveManager.has_slot(1):
		_fail("点击保存后手动存档槽 1 没有生成存档")
		return
	var save_panel_back_button := save_panel.get_node_or_null("Center/Panel/Box/BackButton") as Button
	if save_panel_back_button == null:
		_fail("存档面板中找不到关闭按钮")
		return
	save_panel_back_button.pressed.emit()
	await get_tree().process_frame
	if save_panel.visible:
		_fail("点击关闭后存档面板仍显示")
		return
	var pause_resume_button := manual_pause_menu.get_node_or_null("Center/Panel/Box/ResumeButton") as Button
	if pause_resume_button == null:
		_fail("暂停菜单中找不到继续游戏按钮")
		return
	pause_resume_button.pressed.emit()
	if not await _wait_for_phase(GameEnums.GamePhase.PLAYING):
		_fail("手动存档后无法恢复游戏")
		return
	await get_tree().process_frame
	print("FLOW_TEST: 暂停菜单手动存档 OK")

	# 17. 主菜单手动读档：暂停返回主菜单 → 打开「读取存档」 → 读取手动槽 1。
	SignalBus.pause_requested.emit()
	if not await _wait_for_phase(GameEnums.GamePhase.PAUSED):
		_fail("再次打开暂停菜单失败（准备返回主菜单）")
		return
	await get_tree().process_frame
	var pause_return_menu := restored_scene.get_node_or_null("PopupLayer/PauseMenu") as Control
	if pause_return_menu == null:
		_fail("第二次暂停后找不到暂停菜单")
		return
	var pause_return_button := pause_return_menu.get_node_or_null("Center/Panel/Box/ReturnToMenuButton") as Button
	if pause_return_button == null:
		_fail("暂停菜单中找不到返回主菜单按钮")
		return
	pause_return_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_MAIN_MENU):
		_fail("手动存档后返回主菜单失败")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.MENU):
		_fail("手动存档后返回主菜单阶段不是 MENU")
		return
	await get_tree().process_frame
	var manual_main_menu: Node = get_tree().current_scene
	var load_game_button := manual_main_menu.get_node_or_null("Center/MenuPanel/MenuBox/LoadGameButton") as Button
	if load_game_button == null or not load_game_button.visible:
		_fail("存在手动存档时主菜单应显示「读取存档」按钮")
		return
	# 冻结时间，读档后直接比较 HUD 时间文字，避免等待帧期间跨过时辰边界。
	Engine.time_scale = 0.0
	load_game_button.pressed.emit()
	await get_tree().process_frame
	var main_save_panel := manual_main_menu.get_node_or_null("SaveLoadPanel") as SaveLoadPanel
	if main_save_panel == null or not main_save_panel.visible:
		_fail("主菜单点击「读取存档」后存档面板没有显示")
		return
	var slot1_load_button := main_save_panel.get_node_or_null("Center/Panel/Box/Slots/SlotRow1/RowBox/Actions/LoadButton") as Button
	if slot1_load_button == null:
		_fail("主菜单存档面板中找不到手动槽 1 的读取按钮")
		return
	slot1_load_button.pressed.emit()
	if not await _wait_for_scene(GameConstants.SCENE_GAME_MAIN):
		_fail("主菜单读取手动槽 1 后没有进入游戏主场景")
		return
	if not await _wait_for_phase(GameEnums.GamePhase.PLAYING):
		_fail("主菜单读取手动槽 1 后阶段不是 PLAYING")
		return
	await get_tree().process_frame
	var reloaded_scene: Node = get_tree().current_scene
	var reloaded_time_label := reloaded_scene.get_node_or_null("HUDLayer/HUD/TopBarMargin/TopBar/TimePanel/TimeLabel") as Label
	if reloaded_time_label == null:
		_fail("手动读档后的 HUD 中找不到时间标签")
		return
	if reloaded_time_label.text != manual_save_time_text:
		_fail("主菜单手动读档后的时间不正确（期望=%s，实际=%s）" % [
			manual_save_time_text, reloaded_time_label.text,
		])
		return
	Engine.time_scale = 1.0
	var reloaded_inventory_panel := reloaded_scene.get_node_or_null("HUDLayer/HUD/InventoryPanel") as Control
	if reloaded_inventory_panel == null:
		_fail("手动读档后的 HUD 中找不到背包面板")
		return
	await get_tree().process_frame
	var reloaded_herb := _find_inventory_button(reloaded_inventory_panel, "清心草 ×")
	if reloaded_herb == null or not reloaded_herb.text.contains("×2"):
		_fail("手动读档后背包中应保留「清心草 ×2」")
		return
	print("FLOW_TEST: 主菜单手动读档 OK")

	# 18. 示例战斗入口：从洞天前庭传送到测试场地，确认示例敌人可达，再传送回洞天。
	var portal_to_arena := reloaded_scene.get_node_or_null(
		"World/Room/YSortRoot/PortalToArena"
	) as RoomPortal
	if portal_to_arena == null:
		_fail("洞天前庭中找不到通往试炼场的传送门")
		return
	if portal_to_arena.interaction_id != &"room:test_arena":
		_fail("前庭传送门的 interaction_id 应为 room:test_arena，实际=%s" % portal_to_arena.interaction_id)
		return
	portal_to_arena.interact()
	if not await _wait_for_room(&"test_arena"):
		_fail("通过传送门未能进入测试场地")
		return
	await get_tree().process_frame
	var arena_scene: Node = get_tree().current_scene
	var arena_rabbit := arena_scene.get_node_or_null(
		"World/Room/YSortRoot/SpiritRabbit"
	) as SpiritRabbitEnemy
	if arena_rabbit == null:
		_fail("测试场地中找不到示例敌人 SpiritRabbit")
		return
	var portal_to_courtyard := arena_scene.get_node_or_null(
		"World/Room/YSortRoot/PortalToCourtyard"
	) as RoomPortal
	if portal_to_courtyard == null:
		_fail("测试场地中找不到返回洞天的传送门")
		return
	portal_to_courtyard.interact()
	if not await _wait_for_room(&"courtyard"):
		_fail("测试场地的传送门未能返回洞天前庭")
		return
	await get_tree().process_frame
	print("FLOW_TEST: 示例战斗场地可达 OK")

	# 19. 照料品质与存档恢复：之前浇水 + 施肥的清心草应在上品时收获 4 份（基础 2 份 + 品质 2 份）。
	# 在测试末尾加速时间到它成熟；这段状态来自手动读档，也顺带验证照料字段随存档恢复。
	var final_room_scene: Node = get_tree().current_scene
	var final_farm_field := final_room_scene.get_node_or_null("World/Room/FarmField") as FarmField
	var final_crops_layer := final_room_scene.get_node_or_null("World/Room/Crops") as TileMapLayer
	var final_inventory_panel := final_room_scene.get_node_or_null(
		"HUDLayer/HUD/InventoryPanel"
	) as Control
	var final_care_feedback := final_room_scene.get_node_or_null(
		"HUDLayer/HUD/FarmCarePanel/VBox/FeedbackLabel"
	) as Label
	if final_farm_field == null or final_crops_layer == null \
			or final_inventory_panel == null or final_care_feedback == null:
		_fail("末尾照料收获验证所需的场景节点不完整")
		return
	var final_origin_cell: Vector2i = final_crops_layer.get("origin_cell")
	var final_tile_size: int = int(final_farm_field.tile_size)
	var final_care_tile_cell: Vector2i = final_origin_cell + care_cell
	var mature_tile: Vector2i = target_crop.stage_tiles[target_crop.stage_tiles.size() - 1]
	if final_crops_layer.get_cell_source_id(final_care_tile_cell) == -1:
		_fail("照顾过的清心草在手动读档后没有恢复")
		return
	Engine.time_scale = 120.0
	var care_mature_deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < care_mature_deadline \
			and final_crops_layer.get_cell_atlas_coords(final_care_tile_cell) != mature_tile:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if final_crops_layer.get_cell_atlas_coords(final_care_tile_cell) != mature_tile:
		_fail("等待被照料的清心草成熟超时")
		return
	var care_before_harvest := _find_inventory_button(final_inventory_panel, "清心草 ×")
	if care_before_harvest == null or not care_before_harvest.text.contains("×2"):
		_fail("照料品质收获前背包中的清心草数量应为 ×2")
		return
	_click_farm_cell(final_farm_field, care_cell, final_tile_size)
	await get_tree().process_frame
	var care_after_harvest := _find_inventory_button(final_inventory_panel, "清心草 ×")
	if care_after_harvest == null or not care_after_harvest.text.contains("×6"):
		_fail("上品清心草应收获 4 份（背包由 ×2 变为 ×6），实际按钮：%s" % (
			care_after_harvest.text if care_after_harvest != null else "缺失"))
		return
	if not final_care_feedback.text.contains("上品") or not final_care_feedback.text.contains("×4"):
		_fail("品质收获反馈不正确：%s" % final_care_feedback.text)
		return
	print("FLOW_TEST: 照料品质收获与存档恢复 OK")

	# 停止测试期间播放的背景音乐 / 音效，并给音频服务器一点时间释放播放对象。
	AudioManager.stop_all()
	await get_tree().create_timer(0.2).timeout
	# 让场景树定时器 / 延迟释放对象在本帧结束前完成回收，避免测试进程退出时残留。
	await get_tree().process_frame
	await get_tree().process_frame
	SaveManager.delete_all_slots()
	_remove_test_platform_file()
	_remove_test_settings_file()
	# 清理存档会触发界面刷新信号；多等两帧，让刷新产生的临时对象全部释放后再退出。
	await get_tree().process_frame
	await get_tree().process_frame
	print("FLOW_TEST_OK")
	get_tree().quit(0)

## 清理本地回退平台的测试成就文件（只删测试文件，不碰真实成就）。
func _remove_test_platform_file() -> void:
	var achievements_path: String = PLATFORM_TEST_STORAGE.path_join("achievements.json")
	if FileAccess.file_exists(achievements_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(achievements_path))

## 清理流程测试的临时设置文件（语言默认中文、音量使用默认值）。
func _remove_test_settings_file() -> void:
	if FileAccess.file_exists(SETTINGS_TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_TEST_PATH))

## 发送一次真实的 Esc 按键（按下 + 抬起），走完整的输入处理流程。
func _tap_key(keycode: int) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = keycode
	press.keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = keycode
	release.keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)

## 在背包面板里按名字找一个按钮（用于模拟点击种子）。
func _find_inventory_button(inventory_panel: Control, needle: String) -> Button:
	var list_box := inventory_panel.get_node_or_null("VBox/ItemScroll/ItemListBox") as VBoxContainer
	if list_box == null:
		return null
	for child in list_box.get_children():
		var button := child as Button
		if button != null and button.text.contains(needle):
			return button
	return null

## 模拟鼠标左键点击灵田里的某个格子（把格子中心换算成视口坐标后发给 FarmField）。
func _click_farm_cell(farm_field: FarmField, cell: Vector2i, tile_size: int) -> void:
	var viewport_position: Vector2 = _farm_cell_viewport_position(farm_field, cell, tile_size)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = viewport_position
	click.global_position = viewport_position
	farm_field.input_event.emit(get_viewport(), click, 0)

## 计算灵田某个格子中心在屏幕上的位置（用于真实鼠标点击测试）。
func _farm_cell_viewport_position(farm_field: FarmField, cell: Vector2i, tile_size: int) -> Vector2:
	var half: float = float(tile_size) * 0.5
	var local_center := Vector2(
		float(cell.x) * float(tile_size) + half,
		float(cell.y) * float(tile_size) + half
	)
	return farm_field.get_global_transform_with_canvas() * local_center

## 用真实的视口输入管线点击一次鼠标左键（移动 → 按下 → 抬起）。
## 与直接发 input_event 不同，这会走 GUI 拦截、物理拾取等完整流程。
func _push_mouse_click(viewport_position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = viewport_position
	motion.global_position = viewport_position
	get_viewport().push_input(motion, true)
	await get_tree().physics_frame

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = viewport_position
	press.global_position = viewport_position
	get_viewport().push_input(press, true)
	await get_tree().physics_frame

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = viewport_position
	release.global_position = viewport_position
	get_viewport().push_input(release, true)
	await get_tree().physics_frame

## 检查作物图层某个格子当前显示的是不是期望的阶段图块。
func _expect_crop_tile(layer: TileMapLayer, cell: Vector2i, expected_atlas: Vector2i) -> bool:
	var source_id: int = layer.get_cell_source_id(cell)
	if source_id != 0:
		_fail("作物图块缺失：cell=%s" % str(cell))
		return false
	var atlas_coords: Vector2i = layer.get_cell_atlas_coords(cell)
	if atlas_coords != expected_atlas:
		_fail("作物图块阶段不正确：cell=%s，期望=%s，实际=%s" % [str(cell), str(expected_atlas), str(atlas_coords)])
		return false
	return true

func _wait_for_scene(scene_path: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _failed_signals > 0:
			return false
		var current_scene: Node = get_tree().current_scene
		if current_scene != null and current_scene.scene_file_path == scene_path:
			return true
		await get_tree().process_frame
	return false

## 等待当前房间的 room_id 变为指定值（用于房间传送验证）。
func _wait_for_room(room_id: StringName) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _failed_signals > 0:
			return false
		var current_scene: Node = get_tree().current_scene
		if current_scene != null:
			var room: Node = current_scene.get_node_or_null("World/Room")
			if room != null and room.has_method("get_room_id") and room.call("get_room_id") == room_id:
				return true
		await get_tree().process_frame
	return false

func _wait_for_phase(expected: GameEnums.GamePhase) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _failed_signals > 0:
			return false
		if GameManager.get_phase() == expected:
			return true
		await get_tree().process_frame
	return false

func _fail(message: String) -> void:
	push_error("FLOW_TEST_FAILED: " + message)
	get_tree().quit(1)
