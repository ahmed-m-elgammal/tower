class_name UITests
extends RefCounted
## Rule tests for the presentation layer. They prove the promises the UI makes
## to the rest of the game, not that a particular pixel is the right colour.
##   run(report) calls report.call(test_name, passed, message)


func run(report: Callable) -> void:
    _direction(report)
    _money(report)
    _light(report)
    _arabic_face(report)
    _strings(report)
    _arabic_mirror(report)
    _never_mutates(report)


func _direction(report: Callable) -> void:
    UIDir.set_language("en")
    report.call("ui: reading direction", not UIDir.is_rtl() and UIDir.align_start() == HORIZONTAL_ALIGNMENT_LEFT,
        "English lays out left to right")
    UIDir.set_language("ar")
    report.call("ui: reading direction", UIDir.is_rtl(), "Arabic is right to left")
    report.call("ui: reading direction", UIDir.align_start() == HORIZONTAL_ALIGNMENT_RIGHT,
        "Arabic starts its lines on the right")
    report.call("ui: reading direction", UIDir.align_end() == HORIZONTAL_ALIGNMENT_LEFT,
        "Arabic ends its lines on the left")
    report.call("ui: reading direction", UIDir.text_direction() == Control.TEXT_DIRECTION_RTL,
        "Arabic text is shaped right to left")
    UIDir.set_language("en")


func _money(report: Callable) -> void:
    UIDir.set_language("en")
    report.call("ui: money", UIDir.money("E£", 2940) == "E£ 2,940", "money reads E£ 2,940: %s" % UIDir.money("E£", 2940))
    report.call("ui: money", UIDir.money("E£", 0) == "E£ 0", "zero is a real figure")
    var registry := DataRegistry.new()
    registry.load_all()
    var figures: Dictionary = registry.art["door_figures"]
    var adjusted: Dictionary = figures.get("feet", {}).get("04", {})
    report.call("ui: figure anchors", figures["foot"]["x"] == 32.0 and adjusted.get("frame_x", []) == [28.5, 28.5, 28.5, 27.5],
        "figure 04 has authored per-frame anchors and does not change the rest of the cast")
    UIDir.set_language("ar")
    report.call("ui: money", UIDir.signed_money(UIDir.ARABIC_CURRENCY, 2400) == "\u2066+2,400\u2069 " + UIDir.ARABIC_CURRENCY,
        "Arabic floor price isolates the plus with the digits")
    UIDir.set_language("en")
    report.call("ui: money", UIDir.signed_money("E£", 80) == "E£ +80", "a gain keeps its sign")
    report.call("ui: money", UIDir.signed_money("E£", -120) == "E£ -120", "a loss keeps its sign")
    UIDir.set_language("ar")
    var arabic := UIDir.money("E£", 2940)
    report.call("ui: money", arabic.contains("2,940"), "the digits survive the Arabic layout: %s" % arabic)
    report.call("ui: money", arabic.contains(UIDir.isolate("2,940")), "the digits are isolated from bidi reordering")
    UIDir.set_language("en")
    report.call("ui: money", UIDir.number(-1500) == "-1,500", "negatives group the same way")
    report.call("ui: money", UIDir.number(1000000) == "1,000,000", "millions group correctly")


func _light(report: Callable) -> void:
    var morning := UILight.for_day(1972, 1, 12)
    var evening := UILight.for_day(1972, 12, 12)
    report.call("ui: light", morning.sky_bottom != evening.sky_bottom, "the sky changes as the year closes")
    report.call("ui: light", morning.phase < evening.phase, "the light moves forward through the year")
    var old := UILight.for_day(1972, 6, 12)
    var modern := UILight.for_day(2002, 6, 12)
    report.call("ui: light", old.wall != modern.wall or old.window_glow != modern.window_glow,
        "1972 and 2002 are lit differently")
    var lit := morning.pane(false)
    var dark := morning.pane(true)
    report.call("ui: light", lit != dark, "a lit window is not an unlit one")
    report.call("ui: light", lit.get_luminance() > dark.get_luminance(), "a lit window is brighter than a dark one")


func _arabic_face(report: Callable) -> void:
    var face := UITheme.arabic()
    report.call("ui: Arabic face", face != null, "an Arabic face is available")
    if face != null:
        report.call("ui: Arabic face", face.has_char(0x0645), "the Arabic face can draw an Arabic letter")


func _strings(report: Callable) -> void:
    var registry := DataRegistry.new()
    registry.load_all()
    var blank: Array = []
    for key in UIStrings.FALLBACK.keys():
        if UIStrings.text(registry, str(key), {}).strip_edges() == "":
            blank.append(key)
    report.call("ui: strings", blank.is_empty(), "no label is ever blank: %s" % str(blank))
    var missing := UIStrings.missing_keys(registry)
    if not missing.is_empty():
        print("  note: %d UI keys still on the dev fallback: %s" % [missing.size(), str(missing)])
    var title := UIStrings.text(registry, "ui.game_over.title")
    report.call("ui: strings", not title.begins_with("{") and title != "",
        "the game-over title is a sentence, not a dictionary: %s" % title)
    for key in ["ui.archive", "ui.archive.title", "ui.game_over.title"]:
        var line := UIStrings.text(registry, str(key))
        report.call("ui: strings", not line.begins_with("{"), "%s never prints a block: %s" % [key, line])


## The Arabic file mirrors the English chrome key for key, and the same labels
## come out of UIStrings in Arabic when the layout is right to left.
func _arabic_mirror(report: Callable) -> void:
    var english: Variant = _load_json("res://data/strings.json")
    var arabic: Variant = _load_json("res://data/strings.ar.json")
    report.call("ui: Arabic mirror", typeof(english) == TYPE_DICTIONARY and typeof(arabic) == TYPE_DICTIONARY,
        "both strings files parse")
    if typeof(english) != TYPE_DICTIONARY or typeof(arabic) != TYPE_DICTIONARY:
        return
    var en := _flatten(english, "")
    var ar := _flatten(arabic, "")
    var uncovered: Array = []
    var reordered: Array = []
    for key in en.keys():
        if not ar.has(key):
            uncovered.append(key)
        elif _placeholders(str(en[key])) != _placeholders(str(ar[key])):
            reordered.append(key)
    report.call("ui: Arabic mirror", uncovered.is_empty(), "every English key has an Arabic one: %s" % str(uncovered))
    report.call("ui: Arabic mirror", reordered.is_empty(), "placeholders match across languages: %s" % str(reordered))

    var registry := DataRegistry.new()
    registry.load_all()
    UIDir.set_language("ar")
    UIStrings.apply_overrides(arabic)
    var arabic_label := UIStrings.text(registry, "ui.problems", {"count": 2})
    var arabic_game_over := UIStrings.text(registry, "ui.game_over.title")
    var arabic_currency := UIStrings.currency(registry)
    var arabic_room := UIStrings.field(registry.room("studio"), "label")
    report.call("ui: Arabic mirror", arabic_label != "2 problems" and arabic_label != "",
        "a label comes out Arabic through UIStrings: %s" % arabic_label)
    report.call("ui: Arabic mirror", arabic_game_over != "The building is lost",
        "the game-over title comes out Arabic: %s" % arabic_game_over)
    report.call("ui: Arabic mirror", arabic_currency != "E£", "the pound mark follows the layout: %s" % arabic_currency)
    report.call("ui: Arabic mirror", arabic_room != "Studio", "room names come from the Arabic field: %s" % arabic_room)
    UIStrings.overrides = {}
    UIDir.set_language("en")


func _load_json(path: String) -> Variant:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return null
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    return parsed


func _flatten(source: Dictionary, prefix: String) -> Dictionary:
    var out: Dictionary = {}
    for key in source.keys():
        if str(key) == "_meta":
            continue
        var value: Variant = source[key]
        if typeof(value) == TYPE_DICTIONARY:
            out.merge(_flatten(value, prefix + str(key) + "."))
        else:
            out[prefix + str(key)] = str(value)
    return out


func _placeholders(text: String) -> String:
    var found: Array = []
    var index := 0
    while true:
        var open := text.find("{", index)
        if open < 0:
            break
        var close := text.find("}", open)
        if close < 0:
            break
        found.append(text.substr(open + 1, close - open - 1))
        index = close + 1
    found.sort()
    return ",".join(found)


## The UI reads state and emits intents. It never writes the game, never rolls
## dice, and never touches a save file.
func _never_mutates(report: Callable) -> void:
    var forbidden := [
        "state.money =", "state.money -=", "state.money +=", ".money -=", ".money +=",
        "Time.get_", "FileAccess", "user://",
    ]
    var global_dice := ["randi(", "randf(", "randi_range(", "randf_range("]
    var offenders: Array = []
    var dir := DirAccess.open("res://src/ui")
    if dir == null:
        report.call("ui: never mutates", false, "src/ui could not be read")
        return
    dir.list_dir_begin()
    var file_name := dir.get_next()
    while file_name != "":
        if file_name.ends_with(".gd"):
            var text := FileAccess.get_file_as_string("res://src/ui/" + file_name)
            for needle in forbidden:
                if text.contains(str(needle)):
                    offenders.append("%s:%s" % [file_name, needle])
            for needle in global_dice:
                if _calls_global(text, str(needle)):
                    offenders.append("%s:%s" % [file_name, needle])
        file_name = dir.get_next()
    dir.list_dir_end()
    report.call("ui: never mutates", offenders.is_empty(),
        "no state writes, global dice or file access in src/ui: %s" % str(offenders))


## True when the call is the global one, not a method on a seeded generator.
func _calls_global(text: String, needle: String) -> bool:
    var from := 0
    while true:
        var at := text.find(needle, from)
        if at < 0:
            return false
        var before := text.substr(maxi(0, at - 1), 1)
        if before != ".":
            return true
        from = at + needle.length()
    return false
