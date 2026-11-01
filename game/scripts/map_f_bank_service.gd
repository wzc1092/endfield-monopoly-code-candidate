class_name MapFBankService
extends RefCounted

## Bank-only transaction. It never pays rent, lends money, trades stocks or
## makes an automatic withdrawal. Amounts and interest timing are MAP-RULE-01
## project mapping.

var _rules: Dictionary = {}
var _used_request_ids: Dictionary = {}
var _last_error := ""

func _init(rules) -> void:
	if rules != null and rules.is_valid(): _rules = rules.get_rules()
func get_last_error() -> String: return _last_error
func new_visit() -> Dictionary: return {"deposit_operations":0, "withdraw_operations":0}

func transact(request_id: String, player: Dictionary, visit: Dictionary, action: String, amount: int) -> Dictionary:
	if request_id.is_empty() or _used_request_ids.has(request_id): return _reject("MAP_F_BANK_REQUEST_REUSED_OR_EMPTY")
	if not _valid_player(player) or not _valid_visit(visit) or amount <= 0: return _reject("MAP_F_BANK_INPUT_INVALID")
	var config: Dictionary = Dictionary(_rules.get("bank_service", {}))
	var next_player := player.duplicate(true); var next_visit := visit.duplicate(true)
	if action == "DEPOSIT":
		if int(visit["deposit_operations"]) >= int(config["max_deposit_operations_per_landing"]) or int(player["cash"]) < amount: return _reject("MAP_F_BANK_DEPOSIT_NOT_ALLOWED")
		next_player["cash"] = int(player["cash"]) - amount; next_player["deposit"] = int(player["deposit"]) + amount; next_visit["deposit_operations"] = int(visit["deposit_operations"]) + 1
	elif action == "WITHDRAW":
		if int(visit["withdraw_operations"]) >= int(config["max_withdraw_operations_per_landing"]) or int(player["deposit"]) < amount: return _reject("MAP_F_BANK_WITHDRAW_NOT_ALLOWED")
		next_player["cash"] = int(player["cash"]) + amount; next_player["deposit"] = int(player["deposit"]) - amount; next_visit["withdraw_operations"] = int(visit["withdraw_operations"]) + 1
	else: return _reject("MAP_F_BANK_ACTION_INVALID")
	_used_request_ids[request_id] = true; _last_error = ""
	return {"outcome":"COMMITTED", "player":next_player, "visit":next_visit}

## Applies interest only after a completed eligible day. Per-player caller owns
## scheduling, so no hidden clock is introduced here.
func apply_interest(player: Dictionary, completed_days: int) -> Dictionary:
	if not _valid_player(player) or completed_days <= 0: return _reject("MAP_F_BANK_INTEREST_INPUT_INVALID")
	var config: Dictionary = Dictionary(_rules.get("bank_service", {}))
	if completed_days % int(config["interest_every_completed_days"]) != 0: return {"outcome":"NO_INTEREST", "player":player.duplicate(true), "interest":0}
	var interest := int((int(player["deposit"]) * int(config["interest_percent"])) / 100)
	var next := player.duplicate(true); next["deposit"] = int(next["deposit"]) + interest; _last_error = ""
	return {"outcome":"INTEREST_APPLIED", "player":next, "interest":interest}

func _valid_player(player: Dictionary) -> bool:
	return not _rules.is_empty() and player.get("cash", null) is int and player.get("deposit", null) is int and int(player["cash"]) >= 0 and int(player["deposit"]) >= 0
func _valid_visit(visit: Dictionary) -> bool:
	return visit.get("deposit_operations", null) is int and visit.get("withdraw_operations", null) is int and int(visit["deposit_operations"]) >= 0 and int(visit["withdraw_operations"]) >= 0
func _reject(error: String) -> Dictionary: _last_error = error; return {"outcome":"REJECTED", "error":error}
