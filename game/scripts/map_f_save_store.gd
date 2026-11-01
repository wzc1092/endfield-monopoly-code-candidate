class_name MapFSaveStore
extends RefCounted

const DEFAULT_PATH := "user://map_f_match_save.json"
const LEGACY_BASELINE_ID := "MAP-F-V3-COMPLETE-BOARD"
const LEGACY_CONTRACT_ID := "MAP-F-V3-REBUILD01-DENSITY"
const LEGACY_LAYOUT_VERSION := "3.3.0+rebuild01-density"
const LEGACY_SAVE_SCHEMA := "map-f-match-save/4"

## The v3 filename is owned by the v3 layout. A future map must select a new
## filename before saving, even if it reuses the same controller and store.
static func is_legacy_path_payload(payload: Dictionary) -> bool:
	return str(payload.get("schema", "")) == LEGACY_SAVE_SCHEMA \
		and str(payload.get("map_baseline_id", "")) == LEGACY_BASELINE_ID \
		and str(payload.get("map_layout_contract_id", "")) == LEGACY_CONTRACT_ID \
		and str(payload.get("map_layout_version", "")) == LEGACY_LAYOUT_VERSION

static func write_atomic(payload: Dictionary, target_path := DEFAULT_PATH) -> Error:
	if payload.is_empty():
		return ERR_INVALID_DATA
	if target_path == DEFAULT_PATH and not is_legacy_path_payload(payload):
		return ERR_INVALID_DATA
	var temporary_path := target_path + ".tmp"
	if FileAccess.file_exists(temporary_path):
		var remove_error := DirAccess.remove_absolute(temporary_path)
		if remove_error != OK:
			return remove_error
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	# Presentation metadata stays outside Match state and the saved rules.
	var written_payload: Dictionary = payload.duplicate(true)
	written_payload["presentation_saved_at"] = Time.get_datetime_string_from_system(false, true)
	file.store_string(JSON.stringify(written_payload))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temporary_path)
		return write_error
	var rename_error := DirAccess.rename_absolute(temporary_path, target_path)
	if rename_error != OK:
		DirAccess.remove_absolute(temporary_path)
	return rename_error

static func read_payload(target_path := DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(target_path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(target_path)) != OK:
		return {}
	var raw: Variant = parser.data
	return Dictionary(raw) if raw is Dictionary else {}
