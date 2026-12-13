class_name LicenseData
extends Resource

@export var id: String = ""
@export var display_name_ru: String = ""
@export var display_name_en: String = ""
@export_multiline var description_ru: String = ""
@export_multiline var description_en: String = ""
@export var price: int = 0
@export var required_level: int = 1
@export var required_reputation: int = 0
@export var component_types: Array[int] = []

func display_name(locale: String) -> String:
	return display_name_en if locale == "en" else display_name_ru

func description(locale: String) -> String:
	return description_en if locale == "en" else description_ru
