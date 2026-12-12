class_name LetterSheet
extends PanelContainer
## A letter from a household, on paper, with two answers and a way to put it
## down. Closing it answers nothing: the bill for not answering was put on the
## calendar the day the letter arrived, so there is no "ignore" button to press
## and nothing here records a decision the player did not make.

signal answered(floor_number: int, answer_id: String)
signal closed()

var _floor: int = 0
var _title: Label
var _body: Label
var _choices: VBoxContainer


func _ready() -> void:
    custom_minimum_size = Vector2(900, 0)
    add_theme_stylebox_override("panel", UITheme.paper(30, Color(UITheme.INK, 0.22), true, 30))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    column.layout_direction = UIDir.layout()
    add_child(column)

    var top := HBoxContainer.new()
    top.layout_direction = UIDir.layout()
    _title = UITheme.display_label("", 34, UITheme.INK)
    _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(68, 68)
    close.add_theme_font_size_override("font_size", 32)
    close.pressed.connect(func() -> void: closed.emit())
    top.add_child(_title)
    top.add_child(close)
    column.add_child(top)

    _body = UITheme.label("", UITheme.T_BODY, UITheme.INK)
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_body)

    _choices = VBoxContainer.new()
    _choices.add_theme_constant_override("separation", 10)
    column.add_child(_choices)


func open(letter: Dictionary, kind: Dictionary, registry: DataRegistry, tenant_name: String, room_label: String) -> void:
    _floor = int(letter.get("floor", 0))
    _title.text = registry.localized(kind, "label")
    _body.text = registry.localized(kind, "body").replace("{name}", tenant_name).replace("{room}", room_label)
    for child in _choices.get_children():
        child.queue_free()
    var currency := UIStrings.currency(registry)
    for answer in kind.get("answers", []):
        var button := Button.new()
        var cost := int(answer.get("cost", 0))
        button.text = "%s  ·  %s %d" % [registry.localized(answer, "label"), currency, cost]
        button.custom_minimum_size = Vector2(0, 76)
        button.add_theme_font_size_override("font_size", 24)
        var answer_id := str(answer.get("id", ""))
        button.pressed.connect(func() -> void: answered.emit(_floor, answer_id))
        _choices.add_child(button)
    visible = true
