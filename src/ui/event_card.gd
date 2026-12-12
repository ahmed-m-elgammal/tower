class_name EventCard
extends PanelContainer
## A problem on the building, on paper, with two real choices. Costs are on
## screen before the tap, because the decision is the game.

signal dismissed

var _counter: Label
var _title: Label
var _body: Label
var _choices: VBoxContainer
var _instance: Dictionary = {}


func _ready() -> void:
    custom_minimum_size = Vector2(900, 0)
    add_theme_stylebox_override("panel", UITheme.paper(30, Color(UITheme.ALERT, 0.35), true, 30))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    column.layout_direction = UIDir.layout()
    add_child(column)

    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 12)
    top.layout_direction = UIDir.layout()
    _counter = UITheme.chip("", UITheme.T_MICRO, UITheme.CREAM, UITheme.ALERT, 12)
    _counter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(68, 68)
    close.add_theme_font_size_override("font_size", 32)
    close.pressed.connect(func() -> void: dismissed.emit())
    top.add_child(_counter)
    top.add_child(spacer)
    top.add_child(close)
    column.add_child(top)

    _title = UITheme.display_label("", 38, UITheme.INK)
    _title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _title.horizontal_alignment = UIDir.align_start()
    _body = UITheme.label("", UITheme.T_BODY, UITheme.INK)
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _body.horizontal_alignment = UIDir.align_start()
    column.add_child(_title)
    column.add_child(_body)

    _choices = VBoxContainer.new()
    _choices.add_theme_constant_override("separation", 10)
    _choices.layout_direction = UIDir.layout()
    column.add_child(_choices)

    var later := Button.new()
    later.text = UIStrings.text(Game.registry, "ui.event.later")
    later.flat = true
    later.add_theme_font_size_override("font_size", 22)
    later.add_theme_color_override("font_color", UITheme.INK_SOFT)
    later.pressed.connect(func() -> void: dismissed.emit())
    column.add_child(later)


func open(instance: Dictionary, registry: DataRegistry, index: int = 0, count: int = 1) -> void:
    _instance = instance
    _title.text = str(instance.get("title", ""))
    var tenant := Game.state.tenant(str(instance.get("tenant_id", "")))
    var body := str(instance.get("body", ""))
    _body.text = registry.localize_saved_name(body, tenant.name if tenant != null else "")
    _counter.text = UIStrings.text(registry, "ui.event.counter", {"index": index + 1, "count": count}).to_upper()
    _counter.visible = count > 1
    for child in _choices.get_children():
        child.queue_free()
    var currency := UIStrings.currency(registry)
    var money := Game.state.money
    var options: Array = instance.get("options", [])
    for option_index in range(options.size()):
        var option: Dictionary = options[option_index]
        var cost := int(option.get("cost", 0))
        var affordable := cost <= money
        _choices.add_child(_choice_row(option_index, str(option.get("label", "")), cost, currency, affordable))


func _choice_row(index: int, label: String, cost: int, currency: String, affordable: bool) -> PanelContainer:
    var row := PanelContainer.new()
    var style := UITheme.box(UITheme.PAPER, 16, Color(UITheme.INK, 0.14), 2)
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    row.add_theme_stylebox_override("panel", style)
    row.mouse_filter = Control.MOUSE_FILTER_STOP
    row.layout_direction = UIDir.layout()
    var box := HBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.layout_direction = UIDir.layout()
    var text := UITheme.label(label, 27, UITheme.INK, UITheme.bold_for_script())
    text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    text.horizontal_alignment = UIDir.align_start()
    text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(text)
    if cost > 0:
        var price := UITheme.number_label(UIDir.money(currency, cost), 27, UITheme.ALERT if not affordable else UITheme.INK, false)
        price.mouse_filter = Control.MOUSE_FILTER_IGNORE
        box.add_child(price)
    row.add_child(box)
    if not affordable:
        row.modulate = Color(1, 1, 1, 0.55)
    row.gui_input.connect(_on_choice_input.bind(index))
    return row


func _on_choice_input(event: InputEvent, index: int) -> void:
    var pressed := false
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
    elif event is InputEventScreenTouch:
        pressed = (event as InputEventScreenTouch).pressed
    if pressed:
        _choose(index)


func _choose(index: int) -> void:
    Bus.emit_intent(&"resolve_event", {
        "event_id": str(_instance.get("id", "")),
        "choice_index": index,
    })
