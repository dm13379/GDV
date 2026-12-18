extends RefCounted

const SHEET: Texture2D = preload("res://assets/ui_icons.png")
const REGIONS: Dictionary[String, Rect2] = {
	"activity_airsoft": Rect2(631, 46, 44, 44),
	"activity_bowling": Rect2(266, 466, 43, 43),
	"activity_camping": Rect2(118, 303, 56, 56),
	"activity_gym": Rect2(932, 0, 36, 36),
	"activity_kart_racing": Rect2(584, 47, 45, 45),
	"activity_medieval_fight": Rect2(310, 466, 41, 41),
	"activity_paintball": Rect2(558, 144, 44, 44),
	"activity_rock_climbing": Rect2(631, 0, 45, 45),
	"activity_shooting_range": Rect2(511, 145, 45, 45),
	"activity_skydiving": Rect2(492, 280, 41, 41),
	"employee": Rect2(882, 176, 32, 32),
	"employees": Rect2(541, 236, 41, 41),
	"hud_employee_management": Rect2(114, 469, 44, 37),
	"hud_hire_employees": Rect2(888, 308, 30, 30),
	"role_artist": Rect2(768, 0, 42, 42),
	"role_ceo": Rect2(644, 182, 40, 40),
	"role_designer": Rect2(735, 90, 40, 40),
	"role_jackofalltrades": Rect2(693, 133, 40, 40),
	"role_manager": Rect2(852, 0, 40, 40),
	"role_software_engineer": Rect2(665, 262, 37, 37),
	"role_sound_engineer": Rect2(811, 41, 40, 40),
	"role_writer": Rect2(475, 363, 40, 40),
	"skill_development": Rect2(942, 242, 31, 31),
	"skill_software": Rect2(858, 365, 30, 22),
	"skill_teamwork": Rect2(769, 192, 36, 36),
	"skill_testing": Rect2(624, 266, 39, 39),
}


static func icon(key: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = SHEET
	texture.region = REGIONS[key]
	texture.filter_clip = true
	return texture
