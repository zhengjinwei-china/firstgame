extends Node

## Session state between level select and battle (not a roguelike run).

var current_level_id: int = 1
var current_chapter_id: int = 1
var hull_hp: int = 10
var pending_message: String = ""
var sandbox_mode: bool = false
var nightmare_mode: bool = false
