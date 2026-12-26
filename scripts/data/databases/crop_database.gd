class_name CropDatabase
extends Resource
## 作物总表：把 data/config/crops/ 下的作物资源汇总成一份清单，供 ConfigDB 启动时加载。

@export var crops: Array[CropData] = []
