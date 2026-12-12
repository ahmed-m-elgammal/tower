class_name TowerScreen
extends Control
## The one screen. Reads state, emits intents, never mutates the game.
## The tower is the map and the menu: cards open over it, not on top of it.

var hud: HudBar
var tray: BuildTray
var rows: Dictionary = {}
var selected_room: String = ""

var _rows_box: VBoxContainer
var _overlay: Control
var _dim: ColorRect
var _center: CenterContainer
var _tenant_card: TenantCard
var _event_card: EventCard
var _archive: ArchiveScreen
var _archive_holder: Control
var _caption: Label
var _era_note: Label
var _toast: Label
var _toast_left: float = 0.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    theme = UITheme.build_theme()
    _build()
    Bus.state_changed.connect(_on_state_changed)
    Bus.notice.connect(_show_toast)
    _refresh()


func _build() -> void:
    var background := ColorRect.new()
    background.color = UITheme.CREAM
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right"]:
        margin.add_theme_constant_override("margin_" + side, 40)
    margin.add_theme_constant_override("margin_top", 32)
    margin.add_theme_constant_override("margin_bottom", 32)
    add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 18)
    margin.add_child(column)

    hud = HudBar.new()
    column.add_child(hud)
    hud.archive_pressed.connect(_open_archive)
    hud.problems_pressed.connect(_open_event)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    column.add_child(scroll)

    _rows_box = VBoxContainer.new()
    _rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _rows_box.alignment = BoxContainer.ALIGNMENT_END
    _rows_box.add_theme_constant_override("separation", 12)
    scroll.add_child(_rows_box)
    _era_note = UITheme.label("", 20, UITheme.INK_SOFT)
    _era_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _rows_box.add_child(_era_note)
    _caption = UITheme.label("", 20, UITheme.INK_SOFT, UITheme.bold())
    _rows_box.add_child(_caption)

    tray = BuildTray.new()
    column.add_child(tray)
    tray.build_rooms(Game.registry)
    tray.room_chosen.connect(_on_room_chosen)
    tray.end_day_pressed.connect(_on_end_day)
    tray.raise_floor_pressed.connect(_on_raise_floor)

    _overlay = Control.new()
    _overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_overlay)

    _dim = ColorRect.new()
    _dim.color = Color(UITheme.INK, 0.45)
    _dim.mouse_filter = Control.MOUSE_FILTER_STOP
    _dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _dim.visible = false
    _dim.gui_input.connect(_on_dim_input)
    _overlay.add_child(_dim)

    _center = CenterContainer.new()
    _center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _overlay.add_child(_center)

    _tenant_card = TenantCard.new()
    _tenant_card.visible = false
    _tenant_card.closed.connect(_close_cards)
    _center.add_child(_tenant_card)

    _event_card = EventCard.new()
    _event_card.visible = false
    _event_card.dismissed.connect(_close_cards)
    _center.add_child(_event_card)

    _archive_holder = Control.new()
    _archive_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _archive_holder.visible = false
    _overlay.add_child(_archive_holder)
    _archive = ArchiveScreen.new()
    _archive.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _archive.closed.connect(_close_archive)
    _archive_holder.add_child(_archive)

    _toast = UITheme.label("", 24, UITheme.CREAM)
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _toast.add_theme_stylebox_override("normal", UITheme.box(UITheme.INK, 18))
    _toast.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    _toast.offset_left = 60
    _toast.offset_right = -60
    _toast.offset_top = -230
    _toast.offset_bottom = -150
    _toast.visible = false
    _overlay.add_child(_toast)


func _process(delta: float) -> void:
    if _toast_left > 0.0:
        _toast_left -= delta
        if _toast_left <= 0.0:
            _toast.visible = false


func _on_state_changed(_reason: StringName) -> void:
    _refresh()


func _refresh() -> void:
    var state := Game.state
    if state == null:
        return
    var registry := Game.registry
    hud.refresh(state, registry, state.active_events.size())
    _era_note.text = str(registry.era_for(state.calendar_year()).get("note", ""))
    _caption.text = registry.fmt("ui.building_line", {
        "name": str(state.building.name).to_upper(),
        "let": state.building.let_floors().size(),
        "floors": state.building.floors.size(),
    })
    _sync_rows(state, registry)
    tray.refresh(state, registry, selected_room)
    if _tenant_card.visible and state.active_tenants().is_empty():
        _close_cards()
    if state.game_over:
        _show_game_over(state)


func _sync_rows(state: StateStore, registry: DataRegistry) -> void:
    var floors: Array = state.building.floors.duplicate()
    floors.reverse()
    if rows.size() != floors.size():
        for child in _rows_box.get_children():
            if child is FloorRow or child is RoofStrip:
                child.queue_free()
        rows.clear()
        _rows_box.add_child(RoofStrip.new())
        for floor in floors:
            var row := FloorRow.new()
            _rows_box.add_child(row)
            row.tapped.connect(_on_floor_tapped)
            rows[floor.number] = row
    for floor in floors:
        var row: FloorRow = rows.get(floor.number, null)
        if row == null:
            continue
        row.refresh(
            floor,
            state.tenant(floor.tenant_id),
            registry,
            _event_on_floor(state, floor.number),
            selected_room != "" and not floor.is_built()
        )


func _event_on_floor(state: StateStore, number: int) -> bool:
    for instance in state.active_events:
        if int(instance.get("floor", -1)) == number:
            return true
    return false


func _on_room_chosen(room_id: String) -> void:
    selected_room = "" if selected_room == room_id else room_id
    tray.refresh(Game.state, Game.registry, selected_room)
    _sync_rows(Game.state, Game.registry)


func _on_floor_tapped(number: int) -> void:
    var state := Game.state
    var floor := state.floor(number)
    if floor == null:
        return
    if selected_room != "" and not floor.is_built():
        Bus.emit_intent(&"build_room", {"floor": number, "room_id": selected_room})
        selected_room = ""
        _refresh()
        return
    if floor.is_let():
        _open_tenant(floor)


func _open_tenant(floor: Floor) -> void:
    var tenant := Game.state.tenant(floor.tenant_id)
    if tenant == null:
        return
    _tenant_card.open(tenant, floor, Game.registry, Game.state.calendar_year())
    _event_card.visible = false
    _tenant_card.visible = true
    _dim.visible = true


func _open_event() -> void:
    var state := Game.state
    if state.active_events.is_empty():
        return
    _event_card.open(state.active_events[0], Game.registry)
    _tenant_card.visible = false
    _event_card.visible = true
    _dim.visible = true


func _open_archive() -> void:
    _archive.refresh(Game.state, Game.registry)
    _archive_holder.visible = true
    _tenant_card.visible = false
    _event_card.visible = false
    _dim.visible = false


func _close_archive() -> void:
    _archive_holder.visible = false


func _close_cards() -> void:
    _tenant_card.visible = false
    _event_card.visible = false
    _dim.visible = false


func _on_dim_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
        _close_cards()


func _on_end_day() -> void:
    selected_room = ""
    Bus.emit_intent(&"end_day", {})
    _refresh()
    if not Game.state.active_events.is_empty() and not Game.state.game_over:
        _open_event()


func _on_raise_floor() -> void:
    Bus.emit_intent(&"add_floor", {})
    _refresh()


func _show_toast(text: String) -> void:
    if text.strip_edges() == "":
        return
    _toast.text = text
    _toast.visible = true
    _toast_left = 3.0


func _show_game_over(state: StateStore) -> void:
    if _center.get_node_or_null("GameOver") != null:
        return
    var panel := PanelContainer.new()
    panel.name = "GameOver"
    panel.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 28, UITheme.ALERT, 4))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 16)
    var title := UITheme.display_label(Game.registry.fmt("ui.game_over"), 44, UITheme.ALERT)
    var reason := UITheme.label(state.game_over_reason, 26, UITheme.INK)
    reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var again := Button.new()
    again.text = Game.registry.fmt("ui.new_game")
    again.custom_minimum_size = Vector2(0, 96)
    again.pressed.connect(func() -> void: Bus.emit_intent(&"new_game", {}))
    column.add_child(title)
    column.add_child(reason)
    column.add_child(again)
    panel.add_child(column)
    _center.add_child(panel)
    _dim.visible = true


# --- debug hooks used by the screenshot harness -------------------------------

func debug_open_card() -> void:
    for floor in Game.state.building.floors:
        if floor.is_let():
            _open_tenant(floor)
            return


func debug_open_event() -> void:
    _open_event()


func debug_open_archive() -> void:
    _open_archive()
