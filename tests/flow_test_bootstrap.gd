extends Node
## 冒烟测试入口（仅开发自检使用）。
##
## 把测试驱动器挂到 root 下，使它不会随着当前场景切换而被释放。
## 运行方式：
## godot --headless --path . res://tests/flow_test.tscn

func _ready() -> void:
	var driver := Node.new()
	driver.name = "FlowTestDriver"
	driver.set_script(load("res://tests/flow_test_driver.gd"))
	get_tree().root.add_child.call_deferred(driver)
