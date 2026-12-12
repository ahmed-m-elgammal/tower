class_name HudBar
extends HBoxContainer
## Year, money, and the two things the player can always reach: today's ledger
## line and the archive. One resource, one row.

signal archive_pressed
signal problems_pressed

var year_label: Label
var day_label: Label
var money_label: Label
var era_label: Label
var ledger_label: Label
var problems_button: Button


func _ready() -> void:
    custom_minimum_size = Vector2(0, 190)
    add_theme_constant_override("separation", 20)
    _build()


func _build() -> void:
    var left := VBoxContainer.new()
    left.add_theme_constant_override("separation", 2)
    left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    year_label = UITheme.display_label("1972", 64)
    day_label = UITheme.label("DAY 1 OF 12", 20, UITheme.INK_SOFT)
    era_label = UITheme.label("", 20, UITheme.INK_SOFT)
    left.add_child(year_label)
    left.add_child(day_label)
    left.add_child(era_label)
    add_child(left)

    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    middle.add_theme_constant_override("separation", 6)
    problems_button = Button.new()
    problems_button.text = ""
    problems_button.custom_minimum_size = Vector2(300, 64)
    problems_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    problems_button.add_theme_font_size_override("font_size", 22)
    problems_button.add_theme_stylebox_override("normal", UITheme.box(UITheme.ALERT, 16))
    problems_button.add_theme_stylebox_override("hover", UITheme.box(UITheme.ALERT.lightened(0.12), 16))
    problems_button.add_theme_stylebox_override("pressed", UITheme.box(UITheme.ALERT.darkened(0.2), 16))
    problems_button.add_theme_color_override("font_color", UITheme.CREAM)
    problems_button.add_theme_color_override("font_hover_color", UITheme.CREAM)
    problems_button.visible = false
    problems_button.pressed.connect(func() -> void: problems_pressed.emit())
    middle.add_child(problems_button)
    add_child(middle)

    var right := VBoxContainer.new()
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    right.add_theme_constant_override("separation", 2)
    money_label = UITheme.display_label("E£ 0", 56, UITheme.INK)
    money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    ledger_label = UITheme.label("", 20, UITheme.INK_SOFT)
    ledger_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var archive := Button.new()
    archive.text = "ARCHIVE"
    archive.custom_minimum_size = Vector2(0, 56)
    archive.add_theme_font_size_override("font_size", 20)
    archive.pressed.connect(func() -> void: archive_pressed.emit())
    right.add_child(money_label)
    right.add_child(ledger_label)
    right.add_child(archive)
    add_child(right)


func refresh(state: StateStore, registry: DataRegistry, live_events: int) -> void:
    year_label.text = str(state.calendar_year())
    day_label.text = registry.fmt("ui.day", {
        "day": state.clock.day, "days": state.clock.days_per_year,
    }).to_upper()
    era_label.text = str(registry.era_for(state.calendar_year()).get("label", ""))
    money_label.text = "%s %s" % [registry.economy.get("currency", ""), _thousands(state.money)]
    var last_net := 0
    if not state.ledger.is_empty():
        last_net = int((state.ledger[state.ledger.size() - 1] as Dictionary).get("net", 0))
    ledger_label.text = "%+d a day" % last_net
    ledger_label.add_theme_color_override("font_color", UITheme.OK if last_net >= 0 else UITheme.ALERT)
    problems_button.visible = live_events > 0
    if live_events > 0:
        problems_button.text = registry.fmt("ui.problems", {"count": live_events})


func _thousands(value: int) -> String:
    var text := str(absi(value))
    var out := ""
    var count := 0
    for index in range(text.length() - 1, -1, -1):
        out = text[index] + out
        count += 1
        if count % 3 == 0 and index > 0:
            out = "," + out
    return ("-" if value < 0 else "") + out
