class_name BuildTray
extends PanelContainer
## The thumb arc: today's ledger line, the four rooms, and the one button that
## ends the day. Nothing in here is ever more than one tap from the bottom.

signal room_chosen(room_id: String)
signal end_day_pressed
signal raise_floor_pressed

var _rent_label: Label
var _upkeep_label: Label
var _net_label: Label
var _buttons: Dictionary = {}
var _rooms_box: HBoxContainer
var _end_day: Button
var _hint: Label
var _raise: Button


func _ready() -> void:
    custom_minimum_size = Vector2(0, 400)
    add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 28, Color(UITheme.INK, 0.12), 2))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    add_child(column)

    var ledger_row := HBoxContainer.new()
    ledger_row.add_theme_constant_override("separation", 26)
    _rent_label = UITheme.label("", 20, UITheme.OK)
    _upkeep_label = UITheme.label("", 20, UITheme.ALERT)
    _net_label = UITheme.label("", 20, UITheme.INK, UITheme.bold())
    _hint = UITheme.label("", 18, UITheme.INK_SOFT)
    _hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _raise = Button.new()
    _raise.text = ""
    _raise.custom_minimum_size = Vector2(260, 58)
    _raise.add_theme_font_size_override("font_size", 20)
    _raise.pressed.connect(func() -> void: raise_floor_pressed.emit())
    ledger_row.add_child(_rent_label)
    ledger_row.add_child(_upkeep_label)
    ledger_row.add_child(_net_label)
    ledger_row.add_child(_hint)
    ledger_row.add_child(_raise)
    column.add_child(ledger_row)

    var rooms := HBoxContainer.new()
    rooms.add_theme_constant_override("separation", 14)
    _rooms_box = rooms
    column.add_child(rooms)

    _end_day = Button.new()
    _end_day.text = "CLOSE THE DAY"
    _end_day.custom_minimum_size = Vector2(0, 104)
    _end_day.add_theme_font_size_override("font_size", 30)
    _end_day.add_theme_stylebox_override("normal", UITheme.box(UITheme.INK, 22))
    _end_day.add_theme_stylebox_override("hover", UITheme.box(UITheme.TEAL, 22))
    _end_day.add_theme_stylebox_override("pressed", UITheme.box(UITheme.TEAL.darkened(0.2), 22))
    _end_day.add_theme_color_override("font_color", UITheme.CREAM)
    _end_day.add_theme_color_override("font_hover_color", UITheme.CREAM)
    _end_day.pressed.connect(func() -> void: end_day_pressed.emit())
    column.add_child(_end_day)


func build_rooms(registry: DataRegistry) -> void:
    for room_id in registry.room_order:
        var button := RoomButton.new()
        _rooms_box.add_child(button)
        button.setup(registry.room(room_id), str(registry.economy.get("currency", "")))
        button.chosen.connect(func(picked: String) -> void: room_chosen.emit(picked))
        _buttons[room_id] = button


func refresh(state: StateStore, registry: DataRegistry, selected_room: String) -> void:
    var currency := str(registry.economy.get("currency", ""))
    var rent := 0
    var upkeep := 0
    if not state.ledger.is_empty():
        var last: Dictionary = state.ledger[state.ledger.size() - 1]
        rent = int(last.get("rent", 0))
        upkeep = int(last.get("upkeep", 0))
    else:
        var days := maxi(1, int(registry.economy.get("days_per_year", 12)))
        upkeep = int(registry.economy.get("upkeep_per_floor_per_day", 0)) * state.building.floors.size()
        for floor in state.building.floors:
            if floor.is_let():
                rent += int(round(float(floor.rent) / float(days)))
            if floor.is_built():
                upkeep += int(registry.room(floor.room_id).get("upkeep", 0))
    _rent_label.text = "RENT IN %s%d" % [currency, rent]
    _upkeep_label.text = "UPKEEP %s%d" % [currency, upkeep]
    var net := rent - upkeep
    _net_label.text = "TODAY %+d" % net
    _net_label.add_theme_color_override("font_color", UITheme.OK if net >= 0 else UITheme.ALERT)
    _hint.text = registry.fmt("ui.pick_floor") if selected_room != "" else ""
    for room_id in _buttons.keys():
        var button: RoomButton = _buttons[room_id]
        button.restyle(room_id == selected_room)
        var room := registry.room(str(room_id))
        var affordable := state.money >= int(room.get("cost", 0))
        button.modulate = Color(1, 1, 1, 1) if affordable else Color(1, 1, 1, 0.45)
    var building_cfg: Dictionary = registry.economy.get("building", {})
    var at_max := state.building.floors.size() >= int(building_cfg.get("max_floors", 13))
    _raise.visible = not at_max
    if not at_max:
        _raise.text = registry.fmt("ui.raise_floor", {"amount": "%s%d" % [currency, Game.sim.floor_cost()]})
        _raise.disabled = state.money < Game.sim.floor_cost()
    _end_day.disabled = state.game_over
