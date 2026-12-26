class_name AchievementDatabase
extends Resource
## 成就配置清单：把所有 AchievementData 汇总为一份列表，供 ConfigDB 加载。
## 新增成就时：新建 data/config/achievements/ 下的资源，并加入这份清单。

@export var achievements: Array[AchievementData] = []
