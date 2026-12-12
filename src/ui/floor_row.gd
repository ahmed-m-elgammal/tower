class_name FloorRow
extends PanelContainer
## One floor of the tower: the floor number, the room, the person, and one
## number. That is the whole row, on purpose.

signal tapped(floor_number: int)

var floor_number: int = 0

var _number: Label
var _name: Label
var _job: Label
var _rent: Label
var _rent_caption: Label
var _alert: Label
var _windows: WindowStrip
var _selected: bool = false


func _ready() -> void:
    custom_minimum_size = Vector2(0, 150)
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build()


func _build() -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 22)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(row)

    _number = UITheme.display_label("0", 46)
    _number.custom_minimum_size = Vector2(66, 0)
    _number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(_number)

    _windows = WindowStrip.new()
    row.add_child(_windows)

    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    middle.add_theme_constant_override("separation", 2)
    middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _name = UITheme.label("", 30, UITheme.INK, UITheme.bold())
    _job = UITheme.label("", 20, UITheme.INK_SOFT)
    middle.add_child(_name)
    middle.add_child(_job)
    row.add_child(middle)

    var right := VBoxContainer.new()
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    right.add_theme_constant_override("separation", 0)
    right.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _rent = UITheme.display_label("", 40)
    _rent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _rent_caption = UITheme.label("", 18, UITheme.INK_SOFT)
    _rent_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _alert = UITheme.label("PROBLEM", 16, UITheme.ALERT, UITheme.bold())
    _alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    right.add_child(_rent)
    right.add_child(_rent_caption)
    right.add_child(_alert)
    row.add_child(right)


func refresh(floor: Floor, tenant: Tenant, registry: DataRegistry, has_event: bool, selected: bool) -> void:
    floor_number = floor.number
    _selected = selected
    _number.text = str(floor.number)

    var room := registry.room(floor.room_id)
    var built := not room.is_empty()
    var tint := UITheme.CREAM_DEEP
    if built:
        tint = Color(str(room.get("tint", "#d9a66c")))
    var fill := tint.lerp(UITheme.CREAM, 0.45)
    if not built:
        fill = Color("#ece0c9")
    var border := Color(UITheme.INK, 0.10)
    var border_width := 2
    if has_event:
        border = UITheme.ALERT
        border_width = 3
    if selected:
        border = UITheme.GOLD
        border_width = 5
    add_theme_stylebox_override("panel", UITheme.box(fill, 20, border, border_width))

    _windows.tint = Color(UITheme.CREAM, 0.85)
    _windows.lit = tenant != null
    _windows.queue_redraw()

    if not built:
        _name.text = "EMPTY FLOOR"
        _name.add_theme_color_override("font_color", UITheme.INK_SOFT)
        _job.text = "Tap a room below, then this floor"
        _rent.text = "—"
        _rent.add_theme_color_override("font_color", Color(UITheme.INK, 0.35))
        _rent_caption.text = ""
        _alert.visible = false
        return

    _rent.text = "%s %s" % [registry.economy.get("currency", ""), _thousands(floor.rent)]
    _rent.add_theme_color_override("font_color", UITheme.INK)
    _rent_caption.text = "a year"
    _alert.visible = has_event

    if tenant != null:
        _name.text = tenant.name
        _name.add_theme_color_override("font_color", UITheme.INK)
        _job.text = "%s · %d" % [tenant.job, tenant.age]
        if tenant.rent_owed > 0:
            _job.text += " · owes %s%d" % [registry.economy.get("currency", ""), tenant.rent_owed]
            _job.add_theme_color_override("font_color", UITheme.ALERT)
        else:
            _job.add_theme_color_override("font_color", UITheme.INK_SOFT)
    else:
        _name.text = str(room.get("label", "")).to_upper()
        _name.add_theme_color_override("font_color", UITheme.INK_SOFT)
        _job.text = "To let"
        _job.add_theme_color_override("font_color", UITheme.INK_SOFT)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
            tapped.emit(floor_number)
            accept_event()


func _thousands(value: int) -> String:
    var text := str(absi(value))
    var out := ""
    var count := 0
    for index in range(text.length() - 1, -1, -1):
        out = text[index] + out
        count += 1
        if count % 3 == 0 and index > 0:
            out = "," + out
    return out
