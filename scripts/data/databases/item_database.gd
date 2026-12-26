class_name ItemDatabase
extends Resource
## 物品总表：把 data/config/items/ 下的物品资源汇总成一份清单，供 ConfigDB 启动时加载。
## 新增物品时，除了新建 ItemData 资源，还需要把它加入这份清单。

@export var items: Array[ItemData] = []
