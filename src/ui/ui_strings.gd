class_name UIStrings
extends RefCounted
## Every player-facing line the UI shows comes from data/strings.json.
## The fallbacks exist only so a screen is never blank while data/ catches up:
## each one is a key the content pass still has to carry (see missing_keys()).

const FALLBACK := {
    "ui.hud.per_day": "{amount} a day",
    "ui.hud.year": "{year}",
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
    "ui.archive.title": "The archive",
    "ui.archive.count": "{here} here · {gone} gone",
    "ui.archive.rule": "Name · years · what became of them",
    "ui.game_over.again": "Start again",
}

## Dev-only overrides, used by the right-to-left proof capture. Never filled in
## a shipped build: content comes from data/strings.json.
static var overrides: Dictionary = {}


static func text(registry: DataRegistry, key: String, vars: Dictionary = {}) -> String:
    var out := registry.fmt(key, vars)
    if out == key or out == "":
        out = str(FALLBACK.get(key, key))
        for name in vars.keys():
            out = out.replace("{" + str(name) + "}", str(vars[name]))
    if overrides.has(key):
        out = str(overrides[key])
        for name in vars.keys():
            out = out.replace("{" + str(name) + "}", str(vars[name]))
    return out


## Keys this UI asks for that data/strings.json does not carry yet.
static func missing_keys(registry: DataRegistry) -> Array:
    var out: Array = []
    for key in FALLBACK.keys():
        if registry.raw_string(str(key)) == "":
            out.append(str(key))
    return out
