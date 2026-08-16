extends Control

## 菜单底图上的淡青色网格，贴近示意图的舰体面板感

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 0
	var grid := TextureRect.new()
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.texture = GameArt.tex("res://assets/ui/overlays/grid_cyan.png")
	grid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grid.stretch_mode = TextureRect.STRETCH_TILE
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
