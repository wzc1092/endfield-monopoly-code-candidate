class_name MapFUIIcons
extends RefCounted

static var _textures: Dictionary = {}

## Static semantic-icon lookup. Callers keep labels and live state outside SVGs.
const ICON_PATHS := {
	"divine_favor": "res://assets/ui/endfield/icons/divine_favor.svg", "hibernate": "res://assets/ui/endfield/icons/hibernate.svg", "sleepwalk": "res://assets/ui/endfield/icons/sleepwalk.svg",
	"purchase": "res://assets/ui/endfield/icons/purchase.svg", "swap_house": "res://assets/ui/endfield/icons/swap_house.svg", "convert_large": "res://assets/ui/endfield/icons/convert_large.svg",
	"turtle": "res://assets/ui/endfield/icons/turtle.svg", "reverse": "res://assets/ui/endfield/icons/reverse.svg", "stay": "res://assets/ui/endfield/icons/stay.svg",
	"invite_god": "res://assets/ui/endfield/icons/invite_god.svg", "dismiss_god": "res://assets/ui/endfield/icons/dismiss_god.svg", "recovery": "res://assets/ui/endfield/icons/recovery.svg",
	"remote_die": "res://assets/ui/endfield/icons/remote_die.svg", "super_die": "res://assets/ui/endfield/icons/super_die.svg", "machine_worker": "res://assets/ui/endfield/icons/machine_worker.svg", "free": "res://assets/ui/endfield/icons/free.svg", "price_hike": "res://assets/ui/endfield/icons/price_hike.svg", "portal": "res://assets/ui/endfield/icons/portal.svg",
	"currency": "res://assets/ui/endfield/icons/currency.svg", "cash_balance": "res://assets/ui/endfield/icons/cash_balance.svg", "bank_balance": "res://assets/ui/endfield/icons/bank_balance.svg", "bank_deposit": "res://assets/ui/endfield/icons/bank_deposit.svg", "bank_withdraw": "res://assets/ui/endfield/icons/bank_withdraw.svg",
	"property_ordinary": "res://assets/ui/endfield/icons/property_ordinary.svg", "property_large_2x2": "res://assets/ui/endfield/icons/property_large_2x2.svg", "property_empty_unassigned": "res://assets/ui/endfield/icons/property_empty_unassigned.svg", "property_type": "res://assets/ui/endfield/icons/property_type.svg", "energy_center": "res://assets/ui/endfield/icons/energy_center.svg", "research_institute": "res://assets/ui/endfield/icons/research_institute.svg", "commercial_center": "res://assets/ui/endfield/icons/commercial_center.svg", "park": "res://assets/ui/endfield/icons/park.svg", "property_level": "res://assets/ui/endfield/icons/property_level.svg",
	"ownership_self": "res://assets/ui/endfield/icons/ownership_self.svg", "ownership_other": "res://assets/ui/endfield/icons/ownership_other.svg", "ownership_unowned": "res://assets/ui/endfield/icons/ownership_unowned.svg", "visiting_mark": "res://assets/ui/endfield/icons/visiting_mark.svg", "status_generic": "res://assets/ui/endfield/icons/status_generic.svg", "research_card_claim": "res://assets/ui/endfield/icons/research_card_claim.svg",
	"start": "res://assets/ui/endfield/icons/start.svg", "card_shop": "res://assets/ui/endfield/icons/card_shop.svg", "bank": "res://assets/ui/endfield/icons/bank.svg", "magic_house": "res://assets/ui/endfield/icons/magic_house.svg", "random_event": "res://assets/ui/endfield/icons/random_event.svg",
	"action_confirm": "res://assets/ui/endfield/icons/action_confirm.svg", "action_back": "res://assets/ui/endfield/icons/action_back.svg", "action_replace": "res://assets/ui/endfield/icons/action_replace.svg", "action_abandon": "res://assets/ui/endfield/icons/action_abandon.svg",
	"navigation_settings": "res://assets/ui/endfield/icons/navigation_settings.svg", "navigation_close": "res://assets/ui/endfield/icons/navigation_close.svg", "navigation_expand": "res://assets/ui/endfield/icons/navigation_expand.svg", "navigation_back": "res://assets/ui/endfield/icons/navigation_back.svg",
	"save": "res://assets/ui/endfield/icons/save.svg", "load": "res://assets/ui/endfield/icons/load.svg", "result": "res://assets/ui/endfield/icons/result.svg", "restart": "res://assets/ui/endfield/icons/restart.svg", "hud_phase_die": "res://assets/ui/endfield/icons/hud_phase_die.svg",
}

static func has_icon(id: String) -> bool:
	return ICON_PATHS.has(id)

static func get_icon(id: String) -> Texture2D:
	var icon_path := String(ICON_PATHS.get(id, ""))
	if icon_path.is_empty():
		return null
	# Canvas draw commands retain an RID; keep the Resource alive across frames.
	# Otherwise code-drawn card icons become white squares without another owner.
	if not _textures.has(id):
		if ResourceLoader.exists(icon_path): _textures[id] = load(icon_path) as Texture2D
		else:
			# Fresh source checkouts can show icons before the editor import pass.
			var svg := Image.new()
			if svg.load_svg_from_string(FileAccess.get_file_as_string(icon_path)) != OK: return null
			_textures[id] = ImageTexture.create_from_image(svg)
	return _textures[id] as Texture2D
