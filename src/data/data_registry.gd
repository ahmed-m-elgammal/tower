class_name DataRegistry
extends RefCounted
## Loads every JSON file under data/ and validates the cross-references.
## Content lives here and nowhere else: no room, price, name or event text in code.

const DATA_FILES: Array[String] = [
    "economy.json",
    "rooms.json",
    "tenant_archetypes.json",
    "names.json",
    "events.json",
    "timeline.json",
    "strings.json",
]

const KNOWN_EFFECT_OPS: Array[String] = [
    "money", "mood", "rent_owed", "condition", "building", "memory",
    "history", "relation", "vacate_chance", "convert_room",
    "let_returning_tenant", "notice",
]

var economy: Dictionary = {}
var rooms: Dictionary = {}
var room_order: Array = []
var archetypes: Dictionary = {}
var archetype_order: Array = []
var names: Dictionary = {}
var events: Dictionary = {}
var event_order: Array = []
var eras: Array = []
var strings: Dictionary = {}


func load_all() -> int:
    var failed := false
    for file_name in DATA_FILES:
        var path := "res://data/" + file_name
        var file := FileAccess.open(path, FileAccess.READ)
        if file == null:
            push_error("THE TOWER: missing data file " + path)
            failed = true
            continue
        var text := file.get_as_text()
        file.close()
        var parsed: Variant = JSON.parse_string(text)
        if parsed == null:
            push_error("THE TOWER: invalid JSON in " + path)
            failed = true
            continue
        _assign(file_name, parsed)
    return FAILED if failed else OK


func _assign(file_name: String, parsed: Variant) -> void:
    match file_name:
        "economy.json":
            economy = parsed
        "rooms.json":
            for entry in parsed:
                rooms[str(entry.get("id", ""))] = entry
                room_order.append(str(entry.get("id", "")))
        "tenant_archetypes.json":
            for entry in parsed:
                archetypes[str(entry.get("id", ""))] = entry
                archetype_order.append(str(entry.get("id", "")))
        "names.json":
            names = parsed
        "events.json":
            for entry in parsed:
                events[str(entry.get("id", ""))] = entry
                event_order.append(str(entry.get("id", "")))
        "timeline.json":
            eras = parsed.get("eras", [])
        "strings.json":
            strings = parsed


func validate() -> Array:
    var problems: Array = []
    for key in ["start_calendar_year", "start_money", "days_per_year", "building", "tenant", "events", "save"]:
        if not economy.has(key):
            problems.append("economy.json is missing '" + key + "'")
    if rooms.is_empty():
        problems.append("rooms.json is empty")
    for room_id in room_order:
        var room: Dictionary = rooms[room_id]
        for key in ["label", "cost", "base_rent", "upkeep", "tags", "let"]:
            if not room.has(key):
                problems.append("room '" + room_id + "' is missing '" + key + "'")
    if archetypes.is_empty():
        problems.append("tenant_archetypes.json is empty")
    for archetype_id in archetype_order:
        var archetype: Dictionary = archetypes[archetype_id]
        for key in ["job", "age_min", "age_max", "income", "tags", "weight"]:
            if not archetype.has(key):
                problems.append("archetype '" + archetype_id + "' is missing '" + key + "'")
    if event_order.is_empty():
        problems.append("events.json is empty")
    for event_id in event_order:
        var event: Dictionary = events[event_id]
        for key in ["title", "body", "weight", "choices"]:
            if not event.has(key):
                problems.append("event '" + event_id + "' is missing '" + key + "'")
        var choices: Array = event.get("choices", [])
        if choices.size() < 2:
            problems.append("event '" + event_id + "' needs at least two choices")
        for choice in choices:
            if not choice.has("label"):
                problems.append("event '" + event_id + "' has a choice without a label")
            for effect in choice.get("effects", []):
                var op := str(effect.get("op", ""))
                if not KNOWN_EFFECT_OPS.has(op):
                    problems.append("event '" + event_id + "' uses unknown effect op '" + op + "'")
                if op == "convert_room" and not rooms.has(str(effect.get("value", ""))):
                    problems.append("event '" + event_id + "' converts to an unknown room")
        var requires: Dictionary = event.get("requires", {})
        for tag in requires.get("room_tags", []):
            if not _tag_exists(str(tag)):
                problems.append("event '" + event_id + "' requires an unknown room tag '" + str(tag) + "'")
    if eras.is_empty():
        problems.append("timeline.json has no eras")
    else:
        var first: Dictionary = eras[0]
        if int(first.get("from_calendar_year", -1)) != int(economy.get("start_calendar_year", 0)):
            problems.append("timeline.json: the first era must start in economy.start_calendar_year")
    for key in ["notices", "archive", "ui"]:
        if not strings.has(key):
            problems.append("strings.json is missing the '" + key + "' block")
    return problems


func _tag_exists(tag: String) -> bool:
    for room_id in room_order:
        if (rooms[room_id].get("tags", []) as Array).has(tag):
            return true
    return false


func room(room_id: String) -> Dictionary:
    return rooms.get(room_id, {})


func archetype(archetype_id: String) -> Dictionary:
    return archetypes.get(archetype_id, {})


func event(event_id: String) -> Dictionary:
    return events.get(event_id, {})


func era_for(calendar_year: int) -> Dictionary:
    var found: Dictionary = {}
    for era in eras:
        if int(era.get("from_calendar_year", 0)) <= calendar_year:
            found = era
    if found.is_empty() and not eras.is_empty():
        found = eras[0]
    return found


func rent_index(calendar_year: int) -> float:
    return float(era_for(calendar_year).get("rent_index", 1.0))


func raw_string(key: String) -> String:
    var node: Variant = strings
    for part in key.split("."):
        if typeof(node) != TYPE_DICTIONARY:
            return ""
        node = (node as Dictionary).get(part, null)
        if node == null:
            return ""
    return str(node)


## Fill {placeholders} in a strings.json entry.
func fmt(key: String, vars: Dictionary = {}) -> String:
    var out := raw_string(key)
    if out == "":
        return key
    for name in vars.keys():
        out = out.replace("{" + str(name) + "}", str(vars[name]))
    return out
