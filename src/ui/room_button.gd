class_name RoomButton
extends PanelContainer
## One room in the build tray: what it is, what it costs. Tap to pick it up,
## then tap an empty floor.

signal chosen(room_id: String)

var room_id: String = ""
var selected: bool = false

var _title: Label
var _cost: Label
var _note: Label


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(0, 150)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(column)
    _title = UITheme.label("", 24, UITheme.INK, UITheme.bold())
    _cost = UITheme.display_label("", 30)
    _note = UITheme.label("", 16, UITheme.INK_SOFT)
    column.add_child(_title)
    column.add_child(_cost)
    column.add_child(_note)


func setup(room: Dictionary, currency: String) -> void:
    room_id = str(room.get("id", ""))
    _title.text = str(room.get("label", "")).to_upper()
    _cost.text = "%s%d" % [currency, int(room.get("cost", 0))]
    if bool(room.get("let", false)):
        _note.text = "rents %s%d" % [currency, int(room.get("base_rent", 0))]
    else:
        _note.text = "no tenant"
    restyle(false)


func restyle(is_selected: bool) -> void:
    selected = is_selected
    var fill := UITheme.PANEL
    var border := Color(UITheme.INK, 0.12)
    var width := 2
    if is_selected:
        fill = Color(UITheme.GOLD, 0.18)
        border = UITheme.GOLD
        width = 4
    add_theme_stylebox_override("panel", UITheme.box(fill, 18, border, width))


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
            chosen.emit(room_id)
            accept_event()
