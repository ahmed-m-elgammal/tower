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
    "reputation.json",
    "art.json",
    "atmosphere.json",
    "post.json",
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
var post: Dictionary = {}
var archetype_order: Array = []
var names: Dictionary = {}
var events: Dictionary = {}
var event_order: Array = []
var eras: Array = []
var strings: Dictionary = {}
var reputation: Dictionary = {}
## Presentation data: which painted file a floor wears. Loaded here because the
## UI layer never touches the filesystem itself.
var art: Dictionary = {}
## Light, weather and wear: every number the atmosphere layer draws with.
var atmosphere: Dictionary = {}
var locale: String = "en"
var _strings_english: Dictionary = {}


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
        "post.json":
            post = parsed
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
            _strings_english = parsed
        "atmosphere.json":
            atmosphere = parsed as Dictionary
        "art.json":
            art = parsed as Dictionary
        "reputation.json":
            reputation = parsed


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
    for key in ["start", "let_chance_base", "let_chance_per_point", "deltas"]:
        if not reputation.has(key):
            problems.append("reputation.json is missing '" + key + "'")
    for key in ["notices", "archive", "ui"]:
        if not strings.has(key):
            problems.append("strings.json is missing the '" + key + "' block")
    return problems


func _tag_exists(tag: String) -> bool:
    for room_id in room_order:
        if (rooms[room_id].get("tags", []) as Array).has(tag):
            return true
    return false


## Switch the whole game's language. English is the base; a locale file of the
## same shape overlays it, and entries carry their own short translations.
func set_locale(code: String) -> void:
    locale = code.substr(0, 2).to_lower()
    if locale == "en" or locale == "":
        strings = _strings_english
        return
    var path := "res://data/strings.%s.json" % locale
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        strings = _strings_english
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    strings = _deep_merge(_strings_english, parsed) if typeof(parsed) == TYPE_DICTIONARY else _strings_english


func _deep_merge(base: Dictionary, overlay: Dictionary) -> Dictionary:
    var out := base.duplicate(true)
    for key in overlay.keys():
        if str(key).begins_with("_"):
            continue
        if typeof(overlay[key]) == TYPE_DICTIONARY and typeof(out.get(key, null)) == TYPE_DICTIONARY:
            out[key] = _deep_merge(out[key], overlay[key])
        else:
            out[key] = overlay[key]
    return out


## A field with a locale variant, e.g. label_ar, falling back to the English field.
func localized(entry: Dictionary, key: String) -> String:
    if locale != "en" and entry.has(key + "_" + locale):
        return str(entry[key + "_" + locale])
    return str(entry.get(key, ""))


## A person's name in the player's language. Arabic spellings are authored, one
## per part, and a part with no spelling stays in Latin: a gap is a gap, but an
## invented spelling is an error.
func name_text(full_name: String) -> String:
    if locale == "en" or full_name == "":
        return full_name
    var spellings: Dictionary = names.get("ar", {})
    if spellings.is_empty():
        return full_name
    var keys: Array = spellings.keys()
    keys.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
    # Whole parts, longest first, so 'Abdel Aziz' is never read as 'Abdel' plus
    # a family name that happens to start with Aziz.
    for key in keys:
        var part := str(key)
        if full_name == part:
            return _spelled(spellings, part, full_name)
        if full_name.begins_with(part + " "):
            var rest := full_name.substr(part.length() + 1)
            return _spelled(spellings, part, part) + " " + name_text(rest)
        if full_name.ends_with(" " + part):
            var head := full_name.substr(0, full_name.length() - part.length() - 1)
            return name_text(head) + " " + _spelled(spellings, part, part)
    return full_name


## Older saves already contain filled-in prose. Repair only the exact saved
## household name, leaving the rest of the sentence unchanged.
func localize_saved_name(text: String, full_name: String) -> String:
    return text.replace(full_name, name_text(full_name)) if not full_name.is_empty() else text


## Which figure a household wears. The pool comes from art.json by the gender
## the name carries; the pick comes from the household's own id. Nothing about
## pay, rent or what the person is hiding goes into it, so a silhouette can
## never become the way a player remembers who is worth letting in.
func door_figure_for(tenant_id: String, gender: String = "") -> String:
    var cfg: Dictionary = art.get("door_figures", {})
    var files: Dictionary = cfg.get("files", {})
    var ids: Array = files.keys()
    ids.sort()
    if ids.is_empty():
        return ""
    var cast: Dictionary = cfg.get("cast", {})
    var pool: Array = []
    for candidate in cast.get("female" if gender == "female" else "male", []):
        if ids.has(str(candidate)):
            pool.append(str(candidate))
    if pool.is_empty():
        pool = ids
    return str(pool[absi(tenant_id.hash()) % pool.size()])


## The next figure in the same pool, for the case where two people at the door
## would otherwise be the same silhouette standing twice.
func door_figure_next(figure_id: String, gender: String = "") -> String:
    var pool := door_figure_pool(gender)
    if pool.is_empty():
        return figure_id
    var at := pool.find(figure_id)
    return str(pool[(at + 1) % pool.size()])


## The figure a household wears, taken from what was written down when they
## were rolled. A household saved before the cast existed has no figure yet, so
## it falls back to the derived one rather than going blank.
func figure_of(tenant_id: String, gender: String, saved: String) -> String:
    return saved if saved != "" else door_figure_for(tenant_id, gender)


func door_figure_pool(gender: String = "") -> Array:
    var cfg: Dictionary = art.get("door_figures", {})
    var files: Dictionary = cfg.get("files", {})
    var ids: Array = files.keys()
    ids.sort()
    var pool: Array = []
    for candidate in (cfg.get("cast", {}) as Dictionary).get("female" if gender == "female" else "male", []):
        if ids.has(str(candidate)):
            pool.append(str(candidate))
    return pool if not pool.is_empty() else ids


func _spelled(spellings: Dictionary, key: String, fallback: String) -> String:
    var value := str(spellings.get(key, ""))
    return value if value != "" else fallback


func room(room_id: String) -> Dictionary:
    var base: Dictionary = rooms.get(room_id, {})
    if base.is_empty() or locale == "en":
        return base
    var copy := base.duplicate()
    copy["label"] = localized(base, "label")
    copy["short"] = localized(base, "short")
    return copy


func archetype(archetype_id: String) -> Dictionary:
    var base: Dictionary = archetypes.get(archetype_id, {})
    if base.is_empty() or locale == "en":
        return base
    var copy := base.duplicate()
    copy["job"] = localized(base, "job")
    return copy


func event(event_id: String) -> Dictionary:
    return events.get(event_id, {})


func era_for(calendar_year: int) -> Dictionary:
    var found: Dictionary = {}
    for era in eras:
        if int(era.get("from_calendar_year", 0)) <= calendar_year:
            found = era
    if found.is_empty() and not eras.is_empty():
        found = eras[0]
    if found.is_empty() or locale == "en":
        return found
    var copy := found.duplicate()
    copy["label"] = localized(found, "label")
    copy["note"] = localized(found, "note")
    return copy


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
    if typeof(node) == TYPE_DICTIONARY or typeof(node) == TYPE_ARRAY:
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
