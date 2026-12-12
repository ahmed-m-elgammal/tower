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
        print("  note: %d UI keys still to land in data/strings.json: %s" % [missing.size(), str(missing)])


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
