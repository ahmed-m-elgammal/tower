class_name FloorRow
extends Control
## One floor of the tower: the room, the person, and one number. The room is
## drawn by RoomInterior; the words sit on paper strips low in the row, so the
## window and the balcony above them stay visible.

signal tapped(floor_number: int)

var floor_number: int = 0

var _interior: RoomInterior
var _plate: Label
var _name: Label
var _job: Label
var _rent: Label
var _rent_caption: Label
var _alert: Label


func _ready() -> void:
    custom_minimum_size = Vector2(0, 156)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mouse_filter = Control.MOUSE_FILTER_STOP
    clip_contents = true
    _build()


func _build() -> void:
    _interior = RoomInterior.new()
    add_child(_interior)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_top", 54)
    margin.add_theme_constant_override("margin_bottom", 8)
    add_child(margin)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.layout_direction = UIDir.layout()
    margin.add_child(row)

    _plate = UITheme.number_label("0", 32, UITheme.INK)
    _plate.custom_minimum_size = Vector2(54, 0)
    _plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _plate.add_theme_stylebox_override("normal", UITheme.strip(UITheme.PAPER, 12))
    row.add_child(_plate)

    var middle := VBoxContainer.new()
    middle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    middle.add_theme_constant_override("separation", 0)
    middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    middle.layout_direction = UIDir.layout()
    _name = UITheme.label("", UITheme.T_NAME, UITheme.INK, UITheme.bold_for_script())
    _name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _name.add_theme_stylebox_override("normal", UITheme.strip(UITheme.PAPER, 12))
    _job = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    _job.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _job.add_theme_stylebox_override("normal", UITheme.strip(UITheme.PAPER, 10))
    middle.add_child(_name)
    middle.add_child(_job)
    row.add_child(middle)

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(spacer)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_SHRINK_END
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    right.add_theme_constant_override("separation", 0)
    right.mouse_filter = Control.MOUSE_FILTER_IGNORE
    right.layout_direction = UIDir.layout()
    var price_panel := PanelContainer.new()
    price_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
    price_panel.add_theme_stylebox_override("panel", UITheme.strip(UITheme.PAPER, 12))
    var price_row := HBoxContainer.new()
    price_row.add_theme_constant_override("separation", 8)
    price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    price_row.layout_direction = UIDir.layout()
    _rent = UITheme.number_label("", 34, UITheme.INK)
    _rent_caption = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    _rent_caption.size_flags_vertical = Control.SIZE_SHRINK_END
    price_row.add_child(_rent)
    price_row.add_child(_rent_caption)
    price_panel.add_child(price_row)
    _alert = UITheme.chip("", 15, UITheme.CREAM, UITheme.ALERT, 10)
    _alert.size_flags_horizontal = Control.SIZE_SHRINK_END
    right.add_child(price_panel)
    right.add_child(_alert)
    row.add_child(right)


func refresh(floor: Floor, tenant: Tenant, registry: DataRegistry, has_event: bool, selected: bool, light: UILight) -> void:
    floor_number = floor.number
    _plate.text = str(floor.number)

    var room := registry.room(floor.room_id)
    var built := not room.is_empty()
    var tint := Color(str(room.get("tint", "#d9a66c"))) if built else UITheme.CLAY
    _interior.setup(light, tint, floor.room_id if built else "", tenant != null, floor.number, has_event, selected)

    if not built:
        _name.text = UIStrings.text(registry, "ui.row.empty").to_upper()
        _name.add_theme_color_override("font_color", UITheme.INK_SOFT)
        _job.text = UIStrings.text(registry, "ui.row.empty_hint")
        _job.add_theme_color_override("font_color", UITheme.INK_SOFT)
        _rent.text = "—"
        _rent.add_theme_color_override("font_color", Color(UITheme.INK, 0.35))
        _rent_caption.text = ""
        _alert.visible = false
        return

    _rent.text = UIDir.money(str(registry.economy.get("currency", "")), floor.rent)
    _rent.add_theme_color_override("font_color", UITheme.INK)
    # The figure is already on the row; the caption is only its unit.
    _rent_caption.text = " ".join(UIStrings.text(registry, "ui.row.per_year", {"amount": ""}).split(" "))
    _alert.text = UIStrings.text(registry, "ui.row.problem").to_upper()
    _alert.visible = has_event

    if tenant != null:
        _name.text = tenant.name
        _name.add_theme_color_override("font_color", UITheme.INK)
        var archetype: Dictionary = registry.archetypes.get(tenant.archetype_id, {})
        var job := registry.localized(archetype, "job") if not archetype.is_empty() else tenant.job
        _job.text = "%s · %d" % [job, tenant.age]
        if tenant.rent_owed > 0:
            _job.text += "  ·  " + UIStrings.text(registry, "ui.row.owes", {
                "amount": UIDir.money(str(registry.economy.get("currency", "")), tenant.rent_owed),
            })
            _job.add_theme_color_override("font_color", UITheme.ALERT)
        else:
            _job.add_theme_color_override("font_color", UITheme.INK_SOFT)
    else:
        _name.text = str(room.get("label", "")).to_upper()
        _name.add_theme_color_override("font_color", UITheme.INK_SOFT)
        _job.text = UIStrings.text(registry, "ui.row.to_let")
        _job.add_theme_color_override("font_color", UITheme.INK_SOFT)


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        var mouse := event as InputEventMouseButton
        if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
            tapped.emit(floor_number)
            accept_event()
    elif event is InputEventScreenTouch:
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            tapped.emit(floor_number)
            accept_event()
