class_name UIStrings
extends RefCounted
## Every player-facing line the UI shows comes from data: strings.json for
## English, strings.ar.json for Arabic, both keyed the same way. The fallbacks
## below only keep a screen from going blank while a key is still on its way
## into data; missing_keys() lists any that are still being used.

const FALLBACK := {
    "ui.hud.per_day": "{amount} a day",
    "ui.row.empty": "Empty floor",
    "ui.row.empty_hint": "Tap a room below, then this floor",
    "ui.row.per_year": "a year",
    "ui.row.problem": "Problem",
    "ui.row.to_let": "To let",
    "ui.row.owes": "owes {amount}",
    "ui.row.room_empty": "Nobody lives here yet",
    "ui.tray.rent_in": "Rent in {amount}",
    "ui.tray.upkeep": "Upkeep {amount}",
    "ui.tray.today": "Today {amount}",
    "ui.tray.pick_floor": "Now tap an empty floor",
    "ui.room.rents": "rents {amount}",
    "ui.room.no_tenant": "no tenant",
    "ui.card.paid_up": "Rent paid up",
    "ui.card.floor_line": "{job} · {age} · floor {floor}",
    "ui.card.pinned": "Pinned to the door",
    "ui.event.later": "Later",
    "ui.event.counter": "Problem {index} of {count}",
    "ui.event.no_money": "You cannot cover that today",
    "ui.archive": "Archive",
    "ui.archive.title": "The archive",
    "ui.archive.count": "{here} here · {gone} gone",
    "ui.archive.rule": "Name · years · what became of them",
    "ui.game_over.title": "The building is lost",
}

## Filled only by the screenshot harness (or a future locale switch) with the
## Arabic mirror, so the same code path renders both languages.
static var overrides: Dictionary = {}


static func text(registry: DataRegistry, key: String, vars: Dictionary = {}) -> String:
    var raw := _lookup(registry, key)
    if raw == "":
        raw = str(FALLBACK.get(key, ""))
    if raw == "":
        return key
    return _fill(raw, vars)


## A string from data, never a block: a key that now holds a block resolves to
## the block's own "title" sentence instead of printing a dictionary, and a
## block key asked for while data still holds a flat sentence falls back to it.
static func _lookup(registry: DataRegistry, key: String) -> String:
    var direct := _walk(registry, key)
    if direct != "":
        return direct
    if key.ends_with(".title"):
        return _walk(registry, key.substr(0, key.length() - 6))
    return ""


static func _walk(registry: DataRegistry, key: String) -> String:
    if overrides.has(key):
        return str(overrides[key])
    if registry == null:
        return ""
    var node: Variant = registry.strings
    for part in key.split("."):
        if typeof(node) != TYPE_DICTIONARY:
            return ""
        node = (node as Dictionary).get(part, null)
        if node == null:
            return ""
    if typeof(node) == TYPE_STRING:
        return str(node)
    if typeof(node) == TYPE_DICTIONARY:
        var title: Variant = (node as Dictionary).get("title", null)
        if typeof(title) == TYPE_STRING:
            return str(title)
    return ""


static func _fill(raw: String, vars: Dictionary) -> String:
    var out := raw
    for name in vars.keys():
        out = out.replace("{" + str(name) + "}", str(vars[name]))
    return out


## Data that carries its own Arabic field: rooms, jobs, era labels and notes.
static func field(source: Dictionary, base: String) -> String:
    if UIDir.is_rtl():
        var translated := str(source.get(base + "_ar", ""))
        if translated != "":
            return translated
    return str(source.get(base, ""))


## A tenant's job, in the language the layout is in.
static func job(registry: DataRegistry, archetype_id: String, fallback: String) -> String:
    if registry == null:
        return fallback
    var archetype := registry.archetype(archetype_id)
    if archetype.is_empty():
        return fallback
    return field(archetype, "job")


## The currency mark follows the layout: E£ in English, ج.م in Arabic, as
## data/content-notes.md asks the calling code to render it.
static func currency(registry: DataRegistry) -> String:
    if registry == null:
        return ""
    if UIDir.is_rtl():
        var meta: Variant = registry.strings.get("_meta", null)
        if typeof(meta) == TYPE_DICTIONARY:
            var translated := str((meta as Dictionary).get("currency_ar", ""))
            if translated != "":
                return translated
        return UIDir.ARABIC_CURRENCY
    return str(registry.economy.get("currency", ""))


## Keys this UI asks for that data does not carry yet.
static func missing_keys(registry: DataRegistry) -> Array:
    var out: Array = []
    for key in FALLBACK.keys():
        if _lookup(registry, str(key)) == "":
            out.append(str(key))
    return out


## Flatten a strings file (or one of its blocks) into overrides, so the Arabic
## mirror can be swapped in without touching a screen.
static func apply_overrides(source: Dictionary, prefix: String = "") -> void:
    for key in source.keys():
        if str(key) == "_meta":
            continue
        var value: Variant = source[key]
        if typeof(value) == TYPE_DICTIONARY:
            apply_overrides(value, prefix + str(key) + ".")
        else:
            overrides[prefix + str(key)] = str(value)
