class_name RoomButton
extends PanelContainer
## One room in the build tray: a swatch of its colour, what it is, what it
## costs, what it earns. Tap to pick it up, then tap an empty floor.

signal chosen(room_id: String)

var room_id: String = ""
var selected: bool = false

var _swatch: ColorRect
var _title: Label
var _cost: Label
var _note: Label


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(0, 158)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 2)
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.layout_direction = UIDir.layout()
    add_child(column)
    _swatch = ColorRect.new()
    _swatch.custom_minimum_size = Vector2(0, 12)
    _swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(_swatch)
    _title = UITheme.label("", 21, UITheme.INK, UITheme.bold_for_script())
    _cost = UITheme.number_label("", 30)
    _note = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    column.add_child(_title)
    column.add_child(_cost)
    column.add_child(_note)


func setup(room: Dictionary, currency: String) -> void:
    room_id = str(room.get("id", ""))
    _swatch.color = Color(str(room.get("tint", "#d9a66c")))
    _title.text = UIStrings.field(room, "label").to_upper()
    _cost.text = UIDir.money(currency, int(room.get("cost", 0)))
    if bool(room.get("let", false)):
        _note.text = UIStrings.text(Game.registry, "ui.room.rents", {
            "amount": UIDir.money(currency, int(room.get("base_rent", 0))),
        })
    else:
        _note.text = UIStrings.text(Game.registry, "ui.room.no_tenant")
    restyle(false)


func restyle(is_selected: bool) -> void:
    selected = is_selected
    var fill := UITheme.PAPER
    var border := Color(UITheme.INK, 0.12)
    var width := 2
    if is_selected:
        fill = Color(UITheme.GOLD, 0.20)
        border = UITheme.GOLD
        width = 4
    var style := UITheme.box(fill, 16, border, width)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    add_theme_stylebox_override("panel", style)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
            chosen.emit(room_id)
            accept_event()
    elif event is InputEventScreenTouch:
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            chosen.emit(room_id)
            accept_event()
