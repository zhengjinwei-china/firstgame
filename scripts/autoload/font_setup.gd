extends Node

## 真机（尤其 iOS）不能依赖 SystemFont 显示中文：PingFang 集合面索引/系统字体
## 在部分系统上会加载失败，表现为乱码或整段文字消失。这里打包 Noto Sans SC。

const FONT_PATH := "res://assets/fonts/NotoSansSC-Regular.otf"

var ui_font: Font


func _ready() -> void:
	ui_font = _load_bundled_font()
	if ui_font == null:
		push_error("FontSetup: failed to load %s" % FONT_PATH)
		return
	ThemeDB.fallback_font = ui_font
	var theme := Theme.new()
	theme.default_font = ui_font
	theme.default_font_size = 16
	for typ in ["Label", "Button", "LineEdit", "TextEdit", "RichTextLabel", "OptionButton", "CheckBox", "ItemList", "Tree", "TabBar", "PopupMenu"]:
		theme.set_font("font", typ, ui_font)
	get_tree().root.theme = theme


func _load_bundled_font() -> Font:
	if ResourceLoader.exists(FONT_PATH):
		var res := load(FONT_PATH)
		if res is Font:
			return res as Font
	# 导入前/异常时：直接从字节加载
	if FileAccess.file_exists(FONT_PATH):
		var bytes := FileAccess.get_file_as_bytes(FONT_PATH)
		if bytes.size() > 0:
			var ff := FontFile.new()
			var err := ff.load_dynamic_font(FONT_PATH)
			if err == OK:
				return ff
			ff = FontFile.new()
			ff.data = bytes
			return ff
	return null
