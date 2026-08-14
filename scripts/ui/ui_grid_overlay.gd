extends Control

## 菜单底图上的淡青色网格，贴近示意图的舰体面板感

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 0


func _draw() -> void:
	var step := 40.0
	var c := Color(0.0, 0.9, 1.0, 0.045)
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), c, 1.0)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), c, 1.0)
		y += step
