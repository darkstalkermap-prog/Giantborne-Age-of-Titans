class_name TestFixtures
extends RefCounted
## Temporary data changes for one test (plan §2.13). record_override() patches a record (deep
## merge) and restore_all() - run by the ResetHooks after every test - puts every patched
## record back, so tests never leak tuning into each other.
##
## Through GameData.override_record / restore_record (they also refresh the cached ActionDef/StatusDef and the
## type index).

## [id, previous]; restored newest first.
static var _saved: Array = []


static func record_override(id: String, patch: Dictionary) -> void:
	_saved.append([id, GameData.override_record(id, patch)])


## Undo every override, newest first. Returns how many records were restored.
static func restore_all() -> int:
	var restored := _saved.size()
	while not _saved.is_empty():
		var entry: Array = _saved.pop_back()
		GameData.restore_record(str(entry[0]), entry[1])
	return restored


static func pending_count() -> int:
	return _saved.size()


## Merges `patch` into `base` in place: nested dictionaries merge, everything else replaces.
static func deep_merge(base: Dictionary, patch: Dictionary) -> void:
	for key: Variant in patch:
		var value: Variant = patch[key]
		if typeof(value) == TYPE_DICTIONARY and typeof(base.get(key)) == TYPE_DICTIONARY:
			deep_merge(base[key], value)
		elif typeof(value) == TYPE_DICTIONARY or typeof(value) == TYPE_ARRAY:
			base[key] = value.duplicate(true)
		else:
			base[key] = value
