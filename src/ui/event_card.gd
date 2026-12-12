class_name EventCard
extends PanelContainer
## A problem on the building, with two real choices. Costs are visible before
## the tap, because the decision is the game.

signal dismissed

var _title: Label
var _body: Label
var _choices: VBoxContainer
var _instance: Dictionary = {}


func _ready() -> void:
    custom_minimum_size = Vector2(900, 0)
    add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 30, UITheme.ALERT, 3))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    add_child(column)

    _title = UITheme.display_label("", 38, UITheme.INK)
    _title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _body = UITheme.label("", 26, UITheme.INK)
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_title)
    column.add_child(_body)

    _choices = VBoxContainer.new()
    _choices.add_theme_constant_override("separation", 10)
    column.add_child(_choices)

    var later := Button.new()
    later.text = "Later"
    later.flat = true
    later.add_theme_font_size_override("font_size", 22)
    later.add_theme_color_override("font_color", UITheme.INK_SOFT)
    later.pressed.connect(func() -> void: dismissed.emit())
    column.add_child(later)


func open(instance: Dictionary, registry: DataRegistry) -> void:
    _instance = instance
    _title.text = str(instance.get("title", ""))
    _body.text = str(instance.get("body", ""))
    for child in _choices.get_children():
        child.queue_free()
    var currency := str(registry.economy.get("currency", ""))
    var options: Array = instance.get("options", [])
    for index in range(options.size()):
        var option: Dictionary = options[index]
        var cost := int(option.get("cost", 0))
        var button := Button.new()
        var label := str(option.get("label", ""))
        if cost > 0:
            label = "%s   ·   %s%d" % [label, currency, cost]
        button.text = label
        button.custom_minimum_size = Vector2(0, 96)
        button.add_theme_font_size_override("font_size", 26)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        var choice_index := index
        button.pressed.connect(func() -> void: _choose(choice_index))
        _choices.add_child(button)


func _choose(index: int) -> void:
    Bus.emit_intent(&"resolve_event", {
        "event_id": str(_instance.get("id", "")),
        "choice_index": index,
    })
