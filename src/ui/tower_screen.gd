class_name TowerScreen
extends Control
## The one screen. Reads state, emits intents, never mutates the game.
## The tower is the map and the menu: cards open over it, not on top of it.

var hud: HudBar
var tray: BuildTray
var rows: Dictionary = {}
var selected_room: String = ""
var light: UILight = UILight.new()

var _sky: SkyBackdrop
var _building: VBoxContainer
var _rows_box: VBoxContainer
var _roof: RoofStrip
var _street: StreetStrip
var _scroll: ScrollContainer
var _caption: Label
var _overlay: Control
var _dim: ColorRect
var _center: CenterContainer
var _tenant_card: TenantCard
var _event_card: EventCard
var _letter: LetterSheet
var _archive: ArchiveScreen
var _archive_holder: Control
var _toast: Label
var _weather: Weather
var _lobby: LobbyStrip
var _sway_budget: Dictionary = {}
var _fade: ColorRect
var _last_day: int = -1
var _last_year: int = -1
var _raining: bool = false
var _toast_left: float = 0.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layout_direction = UIDir.layout()
    theme = UITheme.build_theme()
    _build()
    Bus.state_changed.connect(_on_state_changed)
    Bus.notice.connect(_show_toast)
    _refresh()


func _build() -> void:
    _sky = SkyBackdrop.new()
    add_child(_sky)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 28)
    margin.add_theme_constant_override("margin_right", 28)
    margin.add_theme_constant_override("margin_top", 26)
    margin.add_theme_constant_override("margin_bottom", 22)
    add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    column.layout_direction = UIDir.layout()
    margin.add_child(column)

    hud = HudBar.new()
    column.add_child(hud)
    hud.archive_pressed.connect(_open_archive)
    hud.problems_pressed.connect(_open_event)

    _scroll = ScrollContainer.new()
    _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    column.add_child(_scroll)

    var inset := MarginContainer.new()
    inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
    inset.add_theme_constant_override("margin_left", 40)
    inset.add_theme_constant_override("margin_right", 40)
    _scroll.add_child(inset)

    _building = VBoxContainer.new()
    _building.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _building.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _building.alignment = BoxContainer.ALIGNMENT_END
    _building.add_theme_constant_override("separation", 0)
    inset.add_child(_building)

    _caption = UITheme.label("", UITheme.T_SMALL, UITheme.INK)
    _caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _caption.add_theme_stylebox_override("normal", UITheme.strip(Color(UITheme.PAPER, 0.88), 14))
    _building.add_child(_caption)

    _roof = RoofStrip.new()
    _building.add_child(_roof)

    _rows_box = VBoxContainer.new()
    _rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _rows_box.add_theme_constant_override("separation", 0)
    _rows_box.layout_direction = UIDir.layout()
    _building.add_child(_rows_box)

    _street = StreetStrip.new()
    _building.add_child(_street)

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
    _dim.color = Color(UITheme.INK, 0.42)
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

    _letter = LetterSheet.new()
    _letter.visible = false
    _letter.answered.connect(_on_letter_answered)
    _letter.closed.connect(_close_cards)
    _center.add_child(_letter)

    _archive_holder = Control.new()
    _archive_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _archive_holder.visible = false
    _overlay.add_child(_archive_holder)
    _archive = ArchiveScreen.new()
    _archive.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _archive.closed.connect(_close_archive)
    _archive_holder.add_child(_archive)

    _toast = UITheme.label("", UITheme.T_SMALL, UITheme.CREAM)
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _toast.add_theme_stylebox_override("normal", UITheme.box(UITheme.INK, 18))
    _toast.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    _toast.offset_left = 60
    _toast.offset_right = -60
    _toast.offset_top = -236
    _toast.offset_bottom = -156
    _toast.visible = false
    _overlay.add_child(_toast)

    _weather = Weather.new()
    _weather.visible = false
    add_child(_weather)

    # The tint that marks a day closing or a year turning. Above everything, and
    # transparent until it plays, so nothing sits between the player and a tap.
    _fade = ColorRect.new()
    _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fade.color = Color(1, 1, 1, 0)
    _fade.modulate.a = 0.0
    add_child(_fade)


func _process(delta: float) -> void:
    if _toast_left > 0.0:
        _toast_left -= delta
        if _toast_left <= 0.0:
            _toast.visible = false


func _on_state_changed(_reason: StringName) -> void:
    var day := Game.state.clock.day if Game.state != null else -1
    var year := Game.state.clock.year if Game.state != null else -1
    _refresh()
    if _last_day >= 0:
        if year > _last_year:
            _play_transition("year")
        elif day != _last_day:
            _play_transition("day")
    _last_day = day
    _last_year = year


## The two marks of time passing: the day closes in the street's shadow, a year
## turns in the sun's colour. Both come out of data, so the mood is tunable.
func _play_transition(kind: String) -> void:
    if _fade == null or not Atmosphere.enabled("transitions"):
        return
    var spec: Dictionary = Atmosphere.transitions().get(kind, {})
    if spec.is_empty():
        return
    # Clipped to the building: the interface changing colour reads as a state
    # change rather than as weather, so the HUD keeps its own colours.
    if _rows_box != null:
        var rect := _rows_box.get_global_rect()
        _fade.position = rect.position
        _fade.size = rect.size
    _fade.color = Color(str(spec.get("color", "#443643")))
    var peak := float(spec.get("peak", 0.3))
    var seconds := maxf(0.12, float(spec.get("seconds", 0.6)))
    _fade.modulate.a = 0.0
    var tween := create_tween()
    tween.tween_property(_fade, "modulate:a", peak, seconds * 0.35)
    tween.tween_property(_fade, "modulate:a", 0.0, seconds * 0.65)


## The screenshot harness needs to see a transition and to force rain.
func debug_play_transition(kind: String) -> void:
    _play_transition(kind)


func debug_set_raining(on: bool) -> void:
    _raining = on
    _sync_weather()


## Dust and rain sit exactly over the floors, so they never drift onto the tray.
func _sync_weather() -> void:
    if _weather == null or _rows_box == null:
        return
    var rect := _rows_box.get_global_rect()
    _weather.position = rect.position
    _weather.size = rect.size
    var dust := Atmosphere.enabled("dust")
    var rain := Atmosphere.enabled("rain") and _raining
    _weather.visible = dust or rain
    _weather.configure(dust, rain)


## Used by the screenshot harness after it forces a state.
func refresh_now() -> void:
    _refresh()


func _refresh() -> void:
    var state := Game.state
    if state == null:
        return
    var registry := Game.registry
    light = UILight.for_day(state.calendar_year(), state.clock.day, state.clock.days_per_year)
    if Atmosphere.enabled("season_light"):
        var season := Atmosphere.season(state.clock.day, state.clock.days_per_year)
        light.apply_season(float(season.get("warmth", 0.0)), float(season.get("haze", 0.0)),
            str(season.get("name", "")))
    _sky.set_light(light, state.calendar_year())
    _sky.set_backdrop(ArtLibrary.backdrop_texture(registry, state.calendar_year()))
    hud.refresh(state, registry, state.active_events.size())
    var era := registry.era_for(state.calendar_year())
    # In Arabic a Latin street name scrambles the line's direction, so the line
    # carries the count only.
    _caption.text = "%s  ·  %s" % [UIStrings.field(era, "note"), UIStrings.text(registry, "ui.building_line", {
        "name": "" if UIDir.is_rtl() else str(state.building.name).to_upper(),
        "let": state.building.let_floors().size(),
        # Floor zero is the lobby, so it is not one of the building's lettings.
        "floors": state.building.floors.size() - 1,
    })]
    _roof.set_texture(ArtLibrary.roof_texture())
    _street.set_texture(ArtLibrary.street_texture())
    if _street.texture != null:
        _street.custom_minimum_size = Vector2(0, 210.0 * 944.0 / 1080.0)
    _roof.setup(light, state.calendar_year())
    _street.setup(light, state.calendar_year())
    _raining = Atmosphere.raining(state.clock.year, state.clock.day)
    _sync_weather()
    _sync_horizon.call_deferred()
    _sync_rows(state, registry)
    tray.refresh(state, registry, selected_room)
    if _tenant_card.visible and state.active_tenants().is_empty():
        _close_cards()
    if state.game_over:
        _show_game_over(state)


## The sky's street line follows the roofline, so the neighbours across the
## street stand at the same height as the building.
func _sync_horizon() -> void:
    if _sky == null or _roof == null:
        return
    _sky.set_horizon(_roof.global_position.y - _sky.global_position.y)


## The lobby is where the building's own business is: if anything is wrong, the
## player finds it here first, and otherwise it opens the building's record.
func _on_lobby_tapped() -> void:
    if not Game.state.active_events.is_empty():
        debug_open_event()
        return
    _open_archive()


## Which floor the lift is standing at: the lowest let floor, which is where a
## visitor would get out first. Zero means nobody has called it yet.
func _lift_floor(state: StateStore) -> int:
    for floor in state.building.floors:
        if floor.is_built():
            return floor.number
    return 0


## Which rows may animate. A row whose band has a placement is worth a slot
## before a row that only carries the frond, and the budget is the cap in data:
## each swaying sprite is a draw pass.
func _compute_sway_budget(state: StateStore) -> void:
    _sway_budget.clear()
    if not Atmosphere.enabled("sway"):
        return
    var sway: Dictionary = Atmosphere.sway()
    var budget := int(sway.get("max_rows", 3))
    if budget <= 0:
        return
    var placed: Array = []
    var rest: Array = []
    for floor in state.building.floors:
        if floor.number < 1:
            continue
        var band := ArtLibrary.band_id_for(floor.room_id if floor.is_built() else "empty", floor.number)
        var has_placement := false
        for slot in (sway.get("slots", []) as Array):
            if str((slot as Dictionary).get("band", "")) == band:
                has_placement = true
                break
        if has_placement:
            placed.append(floor.number)
        else:
            rest.append(floor.number)
    for number in placed:
        if _sway_budget.size() >= budget:
            return
        _sway_budget[number] = true
    for number in rest:
        if _sway_budget.size() >= budget:
            return
        _sway_budget[number] = true


func _sync_rows(state: StateStore, registry: DataRegistry) -> void:
    _compute_sway_budget(state)
    var floors: Array = state.building.floors.duplicate()
    floors.reverse()
    if rows.size() != floors.size():
        for child in _rows_box.get_children():
            if child is FloorRow or child is LobbyStrip:
                child.queue_free()
        rows.clear()
        for floor in floors:
            # The ground floor draws as the lobby, not as a tenant's room: no
            # rent line, no card, and a tap that opens the building's own record.
            if floor.number == 0:
                var strip := LobbyStrip.new()
                _rows_box.add_child(strip)
                strip.tapped.connect(_on_lobby_tapped)
                strip.applicant_chosen.connect(_on_applicant_chosen)
                rows[floor.number] = strip
                continue
            var row := FloorRow.new()
            _rows_box.add_child(row)
            row.tapped.connect(_on_floor_tapped)
            row.post_tapped.connect(open_letter)
            rows[floor.number] = row
    for floor in floors:
        if floor.number == 0:
            var strip: LobbyStrip = rows.get(0, null)
            if strip != null:
                var door_floor := _applicant_floor()
                var waiting: Array = []
                var taken := {}
                for person in state.pending.get(door_floor, []) if door_floor > 0 else []:
                    var shown: Dictionary = (person as Dictionary).duplicate()
                    shown["name"] = registry.name_text(str(shown.get("name", "")))
                    var gender := str(shown.get("gender", ""))
                    var figure := registry.figure_of(str(shown.get("id", "")), gender, str(shown.get("figure", "")))
                    # Older saves have no figure written down; two of them at one
                    # door still should not be the same person twice.
                    if str(shown.get("figure", "")) == "" and taken.has(figure):
                        figure = registry.door_figure_next(figure, gender)
                    shown["figure"] = figure
                    taken[str(shown["figure"])] = true
                    waiting.append(shown)
                strip.refresh(light, str(state.building.name), state.building.lift_floor,
                    state.tenants.size(), floor.condition, waiting, door_floor)
            continue
        var row: FloorRow = rows.get(floor.number, null)
        if row == null:
            continue
        row.set_year(state.calendar_year())
        row.set_lift_here(floor.number == state.building.lift_floor)
        row.sway_allowed = _sway_budget.has(floor.number)
        row.refresh(
            floor,
            state.tenant(floor.tenant_id),
            registry,
            _event_on_floor(state, floor.number),
            selected_room != "" and not floor.is_built(),
            light,
            _post_on(floor.number)
        )


func _post_on(number: int) -> bool:
    for letter in Game.state.post:
        if int(letter.get("floor", 0)) == number:
            return true
    return false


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


## A letter in a floor's box. It opens on paper over the building, and the
## only ways out are one of the two answers or putting it down.
func open_letter(floor_number: int) -> void:
    var letter: Dictionary = {}
    for candidate in Game.state.post:
        if int(candidate.get("floor", 0)) == floor_number:
            letter = candidate
    if letter.is_empty():
        return
    var kind: Dictionary = Game.sim._post_kind(str(letter.get("kind", "")))
    if kind.is_empty():
        return
    var tenant := Game.state.tenant(str(letter.get("tenant_id", "")))
    var floor := Game.state.floor(floor_number)
    var room := Game.registry.room(floor.room_id) if floor != null else {}
    _letter.open(letter, kind, Game.registry,
        Game.registry.name_text(tenant.name) if tenant != null else "",
        str(room.get("label", "")).to_lower())
    _tenant_card.visible = false
    _event_card.visible = false
    _dim.visible = true


func _on_letter_answered(floor_number: int, answer_id: String) -> void:
    Bus.intent(&"answer_post", {"floor": floor_number, "answer": answer_id})
    _close_cards()


func debug_open_letter() -> void:
    var numbers: Array = []
    for letter in Game.state.post:
        numbers.append(int(letter.get("floor", 0)))
    if not numbers.is_empty():
        open_letter(int(numbers[0]))


func _open_event() -> void:
    var state := Game.state
    if state.active_events.is_empty():
        return
    _event_card.open(state.active_events[0], Game.registry, 0, state.active_events.size())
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
    panel.custom_minimum_size = Vector2(780, 0)
    panel.add_theme_stylebox_override("panel", UITheme.paper(28, Color(UITheme.ALERT, 0.45), true, 30))
    panel.layout_direction = UIDir.layout()
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 16)
    column.layout_direction = UIDir.layout()
    var title := UITheme.display_label(UIStrings.text(Game.registry, "ui.game_over.title"), UITheme.T_TITLE, UITheme.ALERT)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var reason := UITheme.label(state.game_over_reason, UITheme.T_BODY, UITheme.INK)
    reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var again := UITheme.gold_button(96)
    again.text = UIStrings.text(Game.registry, "ui.new_game")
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


## A capture hook for the art review. It does not add tenants or choices.
func debug_show_lobby_cast(ids: PackedStringArray, with_letter: bool = false) -> void:
    var strip: LobbyStrip = rows.get(0, null)
    if strip != null:
        strip.debug_cast = ids
        strip.queue_redraw()
        # Keep the sender label below the sheet when both need to be visible.
        var bar := _scroll.get_v_scroll_bar()
        var scroll_end := maxi(0, int(bar.max_value - bar.page))
        _scroll.set_deferred("scroll_vertical", maxi(0, scroll_end - 66) if with_letter else scroll_end)


## A capture hook: which figures stand at the door, in slot order.
func debug_set_door_figures(ids: Array) -> void:
    var door_floor := _applicant_floor()
    var waiting: Array = Game.state.pending.get(door_floor, [])
    for index in range(mini(ids.size(), waiting.size())):
        (waiting[index] as Dictionary)["figure"] = str(ids[index])
    refresh_now()


## The lowest floor with people waiting at the door. They queue at the street,
## which is why the door shows one floor's applicants at a time.
func _applicant_floor() -> int:
    var numbers: Array = Game.state.pending.keys()
    numbers.sort()
    for number in numbers:
        var waiting: Array = Game.state.pending.get(number, [])
        if not waiting.is_empty():
            return int(number)
    return 0


func _on_applicant_chosen(floor_number: int, index: int) -> void:
    Bus.intent(&"admit_tenant", {"floor": floor_number, "index": index})
