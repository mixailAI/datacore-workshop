class_name ClientRankData
extends Resource

@export var id: String = ""
@export var display_name_ru: String = ""
@export var display_name_en: String = ""
@export var min_reputation: int = 0

func display_name(locale: String) -> String:
	return display_name_en if locale == "en" else display_name_ru
