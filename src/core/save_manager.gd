class_name SaveManager
extends RefCounted
## Reads and writes the one save file. The only layer allowed to touch user://.

const FORMAT_VERSION := 2


static func has_save(path: String) -> bool:
    return FileAccess.file_exists(path)


static func save_state(state: StateStore, path: String) -> int:
    var payload := {
        "version": FORMAT_VERSION,
        "saved_at": Time.get_unix_time_from_system(),
        "state": state.to_dict(),
    }
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        push_error("THE TOWER: could not write save at " + path)
        return FAILED
    file.store_string(JSON.stringify(payload, "\t"))
    file.close()
    return OK


## Returns {"ok": bool, "state": StateStore, "reason": String}
static func load_state(path: String) -> Dictionary:
    if not has_save(path):
        return {"ok": false, "reason": "no save"}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {"ok": false, "reason": "unreadable"}
    var text := file.get_as_text()
    file.close()
    var parsed: Variant = JSON.parse_string(text)
    if typeof(parsed) != TYPE_DICTIONARY:
        return {"ok": false, "reason": "corrupt"}
    var data: Dictionary = parsed
    if int(data.get("version", 0)) > FORMAT_VERSION:
        return {"ok": false, "reason": "newer save version"}
    return {"ok": true, "state": StateStore.from_dict(data.get("state", {}))}


static func delete_save(path: String) -> void:
    if has_save(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
