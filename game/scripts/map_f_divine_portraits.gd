extends RefCounted

const ROLES := {"WEALTH":"财神", "POVERTY":"穷神", "FORTUNE":"福神", "DECLINE":"衰神", "ANGEL":"天使", "DEMON":"恶魔", "LAND":"土地公", "CONFUSION":"糊涂神", "MARTIAL":"武神", "FEROCITY":"凶神"}
const CARD_TITLES := {"WEALTH":"财神爷", "POVERTY":"穷神", "FORTUNE":"福神", "DECLINE":"衰神", "ANGEL":"天使", "DEMON":"恶魔", "LAND":"土地公", "CONFUSION":"糊涂神", "MARTIAL":"武神", "FEROCITY":"凶神"}
const NAMES := {"WEALTH":"秋栗", "POVERTY":"安塔尔", "FORTUNE":"大潘", "DECLINE":"伊冯", "ANGEL":"艾尔黛拉", "DEMON":"莱万汀", "LAND":"汤汤", "CONFUSION":"萤石", "MARTIAL":"弭弗", "FEROCITY":"洛茜"}
static var _textures: Dictionary = {}
static var _standees: Dictionary = {}
static var _deity_textures: Dictionary = {}

static func deity_portrait(profile: String) -> Texture2D:
	if _deity_textures.has(profile): return _deity_textures[profile]
	if not ROLES.has(profile): return null
	var path := "res://assets/ui/divine_deity_portraits/%s-v1.png" % profile
	var texture: Texture2D
	if ResourceLoader.exists(path): texture = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var bitmap := Image.load_from_file(path)
		if bitmap != null and not bitmap.is_empty(): texture = ImageTexture.create_from_image(bitmap)
	if texture == null: texture = portrait(profile)
	if texture != null: _deity_textures[profile] = texture
	return texture

static func standee(profile: String) -> Texture2D:
	if _standees.has(profile): return _standees[profile]
	# Only individually reviewed, reference-driven Blender samples enter the
	# road and central reveal. Head-attached cards always keep deity portraits.
	var versions := {"FORTUNE":"v2", "WEALTH":"v1", "FEROCITY":"v1", "LAND":"v1", "MARTIAL":"v1", "ANGEL":"v1", "DEMON":"v1", "POVERTY":"v1", "DECLINE":"v1", "CONFUSION":"v1"}
	var path := "res://assets/ui/divine_standees/%s-%s.png" % [profile, versions[profile]] if versions.has(profile) else ""
	if path.is_empty(): return null
	var texture: Texture2D
	if ResourceLoader.exists(path): texture = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var bitmap := Image.load_from_file(path)
		if bitmap != null and not bitmap.is_empty(): texture = ImageTexture.create_from_image(bitmap)
	if texture != null: _standees[profile] = texture
	return texture

static func portrait(profile: String) -> Texture2D:
	if _textures.has(profile): return _textures[profile]
	if not ROLES.has(profile): return null
	var path := "res://assets/ui/divine_portraits/%s-%s.png" % [profile, "v2" if profile == "WEALTH" else "v1"]
	# Works both after editor import and in isolated source validation, while
	# never consulting an external reference image or account-specific cache.
	var texture: Texture2D
	if ResourceLoader.exists(path): texture = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var bitmap := Image.load_from_file(path)
		if bitmap != null and not bitmap.is_empty(): texture = ImageTexture.create_from_image(bitmap)
	if texture != null: _textures[profile] = texture
	return texture

static func role(profile: String) -> String: return str(ROLES.get(profile, "来访"))
static func card_title(profile: String) -> String: return str(CARD_TITLES.get(profile, "来访"))
static func display_name(profile: String) -> String: return str(NAMES.get(profile, "来访干员"))
static func countdown(remaining: int) -> String:
	return "本次结束后离场" if remaining <= 0 else "剩余 %d 次移动机会" % remaining
