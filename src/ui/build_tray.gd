class_name BuildTray
extends PanelContainer
## The thumb arc: today's ledger line, the four rooms, and the one button that
## closes the day. Nothing in here is more than one tap from the bottom.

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
    custom_minimum_size = Vector2(0, 392)
    layout_direction = UIDir.layout()
    var style := UITheme.paper(30, UITheme.PAPER_EDGE, true, 22)
    style.content_margin_top = 18
    add_theme_stylebox_override("panel", style)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    column.layout_direction = UIDir.layout()
    add_child(column)

    var ledger_row := HBoxContainer.new()
    ledger_row.add_theme_constant_override("separation", 22)
    ledger_row.layout_direction = UIDir.layout()
    _rent_label = UITheme.label("", UITheme.T_MICRO, UITheme.OK, UITheme.bold_for_script())
    _upkeep_label = UITheme.label("", UITheme.T_MICRO, UITheme.ALERT, UITheme.bold_for_script())
    _net_label = UITheme.number_label("", UITheme.T_MICRO, UITheme.INK, false)
    _hint = UITheme.label("", UITheme.T_MICRO, UITheme.BRICK, UITheme.bold_for_script())
    _hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _hint.horizontal_alignment = UIDir.align_end()
    _raise = Button.new()
    _raise.text = ""
    _raise.text_direction = UIDir.text_direction()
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
    rooms.add_theme_constant_override("separation", 12)
    rooms.layout_direction = UIDir.layout()
    _rooms_box = rooms
    column.add_child(rooms)

    _end_day = UITheme.ink_button(100)
    _end_day.text = UIStrings.text(Game.registry, "ui.end_day").to_upper() if Game.registry != null else "CLOSE THE DAY"
    _end_day.pressed.connect(func() -> void: end_day_pressed.emit())
    column.add_child(_end_day)


func build_rooms(registry: DataRegistry) -> void:
    for room_id in registry.room_order:
        # A room that is part of the building rather than something the player
        # builds never appears as a choice. The lift stays buildable.
        if not bool(registry.room(room_id).get("build", true)):
            continue
        var button := RoomButton.new()
        _rooms_box.add_child(button)
        button.setup(registry.room(room_id), UIStrings.currency(registry))
        button.chosen.connect(func(picked: String) -> void: room_chosen.emit(picked))
        _buttons[room_id] = button


func refresh(state: StateStore, registry: DataRegistry, selected_room: String) -> void:
    var currency := UIStrings.currency(registry)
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
    _rent_label.text = UIStrings.text(registry, "ui.tray.rent_in", {"amount": UIDir.money(currency, rent)}).to_upper()
    _upkeep_label.text = UIStrings.text(registry, "ui.tray.upkeep", {"amount": UIDir.money(currency, upkeep)}).to_upper()
    var net := rent - upkeep
    _net_label.text = UIStrings.text(registry, "ui.tray.today", {
        "amount": UIDir.signed_money(currency, net),
    }).to_upper()
    _net_label.add_theme_color_override("font_color", UITheme.OK if net >= 0 else UITheme.ALERT)
    _hint.text = UIStrings.text(registry, "ui.tray.pick_floor") if selected_room != "" else ""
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
        var price := Game.sim.floor_cost()
        var amount := UIDir.signed_money(currency, price) if UIDir.is_rtl() else UIDir.money(currency, price)
        _raise.text = UIStrings.text(registry, "ui.raise_floor", {"amount": amount})
        _raise.disabled = state.money < price
    _end_day.disabled = state.game_over
