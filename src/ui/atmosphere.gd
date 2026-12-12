class_name Atmosphere
extends RefCounted
## What the light does, from data. Every value here comes out of
## data/atmosphere.json, which was measured from the title art, so the game's
## evening matches the picture the whole project is aimed at.
##
## Nothing in this file draws. It answers questions; the UI asks them.

const SEASONS := ["spring", "summer", "autumn", "winter"]

const DAY := "day"
const EVENING := "evening"
const NIGHT := "night"


static func data() -> Dictionary:
    if Game.registry == null:
        return {}
    return Game.registry.atmosphere


## A feature can be switched off in data without touching code, which is how a
## slow phone or a capture run can be kept calm.
static func enabled(feature: String) -> bool:
    var features: Dictionary = data().get("features", {})
    return bool(features.get(feature, false))


## The hanging things that move, and how far. The UI owns the animation; this
## owns the numbers, so the cap and the degrees are tunable without code.
static func sway() -> Dictionary:
    return data().get("sway", {})


## The hour curve is keyed on the light model's own phase, so glow and sky can
## never disagree about what time it is.
static func phase_name(phase: float) -> String:
    var curve: Array = data().get("glow", {}).get("hour_curve", [])
    if curve.is_empty():
        return DAY
    var picked := DAY
    for row in curve:
        var stop: Array = row
        if phase >= float(stop[0]) / 24.0:
            picked = str(stop[1])
    return picked


static func glow(phase: float) -> Dictionary:
    var table: Dictionary = data().get("glow", {})
    var entry: Dictionary = table.get(phase_name(phase), {})
    return {
        "color": Color(str(entry.get("color", "#fff4dc"))),
        "strength": float(entry.get("strength", 0.0)),
    }


## Season runs on the clock's own day count, so it moves with play rather than
## with the wall clock.
static func season(day: int, days_per_year: int) -> Dictionary:
    var table: Dictionary = data().get("seasons", {})
    if table.is_empty() or days_per_year <= 0:
        return {"name": "", "warmth": 0.0, "haze": 0.0}
    # Fixed order, not alphabetical: autumn would otherwise open the year.
    var names: Array = []
    for name in SEASONS:
        if table.has(name):
            names.append(name)
    var index := int(floor(float(day - 1) / float(days_per_year) * float(names.size()))) % names.size()
    var name := str(names[maxi(index, 0)])
    var entry: Dictionary = table[name]
    return {"name": name, "warmth": float(entry.get("warmth", 0.0)), "haze": float(entry.get("haze", 0.0))}


## The two overlays that mark time passing, as colours and durations.
static func transitions() -> Dictionary:
    return data().get("transitions", {})


## Whether it rains today. Seeded off the year and the day, so a save reloaded
## sees the same weather and the run stays deterministic.
static func raining(year: int, day: int) -> bool:
    var rain: Dictionary = data().get("rain", {})
    var chance := float(rain.get("chance_per_day", 0.0))
    if chance <= 0.0:
        return false
    var rng := RandomNumberGenerator.new()
    rng.seed = year * 131 + day * 17
    return rng.randf() < chance


## Wear is a function of how far the building has travelled from its first year,
## not of which art file is loaded.
static func wear(first_year: int, calendar_year: int, last_year: int) -> Dictionary:
    var table: Dictionary = data().get("weathering", {})
    var span := maxi(1, last_year - first_year)
    var t := clampf(float(calendar_year - first_year) / float(span), 0.0, 1.0)
    return {
        "amount": t,
        "density": t * float(table.get("max_density", 0.35)),
        "tint": Color(str(table.get("tint", "#6b5f53"))),
    }
