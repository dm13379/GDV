extends RefCounted

static func install() -> void:
	for catalog: Translation in [
		preload("res://translations/en.po"),
		preload("res://translations/zh.po"),
		preload("res://translations/de.po"),
		preload("res://translations/fr.po"),
		preload("res://translations/ru.po"),
	]:
		TranslationServer.add_translation(catalog)
