class_name HudBar
extends PanelContainer
## Year, money, and the two things the player can always reach: today's ledger
## line and the archive. One resource, one row, on paper over the sky.

signal archive_pressed
signal problems_pressed

var year_label: Label
var day_label: Label
var money_label: Label
var era_label: Label
var ledger_label: Label
var problems_button: Button


func _ready() -> void:
    custom_minimum_size = Vector2(0, 186)
    layout_direction = UIDir.layout()
    add_theme_stylebox_override("panel", UITheme.paper(30, Color(UITheme.PAPER_EDGE, 0.55), true, 24))
    _build()


func _build() -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    row.layout_direction = UIDir.layout()
    add_child(row)

    var left := VBoxContainer.new()
    left.add_theme_constant_override("separation", 0)
    left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    left.layout_direction = UIDir.layout()
    year_label = UITheme.number_label("1972", UITheme.T_YEAR, UITheme.INK)
    day_label = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    era_label = UITheme.label("", UITheme.T_MICRO, UITheme.BRICK, UITheme.bold_for_script())
    left.add_child(year_label)
    left.add_child(day_label)
    left.add_child(era_label)
    row.add_child(left)

    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    middle.add_theme_constant_override("separation", 6)
    middle.layout_direction = UIDir.layout()
    problems_button = Button.new()
    problems_button.text = ""
    problems_button.custom_minimum_size = Vector2(300, 66)
    problems_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    problems_button.add_theme_font_size_override("font_size", 22)
    problems_button.add_theme_font_override("font", UITheme.bold_for_script())
    problems_button.add_theme_stylebox_override("normal", UITheme.box(UITheme.ALERT, 16, UITheme.ALERT.darkened(0.25), 2))
    problems_button.add_theme_stylebox_override("hover", UITheme.box(UITheme.ALERT.lightened(0.12), 16))
    problems_button.add_theme_stylebox_override("pressed", UITheme.box(UITheme.ALERT.darkened(0.2), 16))
    problems_button.add_theme_color_override("font_color", UITheme.CREAM)
    problems_button.add_theme_color_override("font_hover_color", UITheme.CREAM)
    problems_button.visible = false
    problems_button.pressed.connect(func() -> void: problems_pressed.emit())
    middle.add_child(problems_button)
    row.add_child(middle)

    var right := VBoxContainer.new()
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    right.add_theme_constant_override("separation", 0)
    right.layout_direction = UIDir.layout()
    money_label = UITheme.number_label("", UITheme.T_MONEY, UITheme.INK)
    money_label.horizontal_alignment = UIDir.align_end()
    ledger_label = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    ledger_label.horizontal_alignment = UIDir.align_end()
    var archive := Button.new()
    archive.text = UIStrings.text(Game.registry, "ui.archive.title").to_upper() if Game.registry != null else "ARCHIVE"
    archive.custom_minimum_size = Vector2(0, 58)
    archive.add_theme_font_size_override("font_size", 20)
    archive.add_theme_font_override("font", UITheme.bold_for_script())
    archive.pressed.connect(func() -> void: archive_pressed.emit())
    right.add_child(money_label)
    right.add_child(ledger_label)
    right.add_child(archive)
    row.add_child(right)


func refresh(state: StateStore, registry: DataRegistry, live_events: int) -> void:
    year_label.text = str(state.calendar_year())
    day_label.text = UIStrings.text(registry, "ui.day", {
        "day": state.clock.day, "days": state.clock.days_per_year,
    }).to_upper()
    era_label.text = str(registry.era_for(state.calendar_year()).get("label", ""))
    var currency := str(registry.economy.get("currency", ""))
    money_label.text = UIDir.money(currency, state.money)
    var last_net := 0
    if not state.ledger.is_empty():
        last_net = int((state.ledger[state.ledger.size() - 1] as Dictionary).get("net", 0))
    ledger_label.text = UIStrings.text(registry, "ui.hud.per_day", {
        "amount": UIDir.signed_money(currency, last_net),
    })
    ledger_label.add_theme_color_override("font_color", UITheme.OK if last_net >= 0 else UITheme.ALERT)
    problems_button.visible = live_events > 0
    if live_events > 0:
        problems_button.text = UIStrings.text(registry, "ui.problems", {"count": live_events})
