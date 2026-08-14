class_name UiFontUtil
extends RefCounted

## 静态 UI 取字体：不依赖 Autoload 全局名（导出/静态分析更稳）

const FONT_PATH := "res://assets/fonts/NotoSansSC-Regular.otf"

static var _cached: Font


static func get_font() -> Font:
	if _cached != null:
		return _cached
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var fs: Node = (loop as SceneTree).root.get_node_or_null("FontSetup")
		if fs != null:
			var f: Variant = fs.get("ui_font")
			if f is Font:
				_cached = f
				return _cached
	if ResourceLoader.exists(FONT_PATH):
		var res := load(FONT_PATH)
		if res is Font:
			_cached = res
			return _cached
	return ThemeDB.fallback_font
