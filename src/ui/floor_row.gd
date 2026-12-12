class_name FloorRow
extends Control
## One floor of the tower: the room, the person, and one number. The room is
## drawn by RoomInterior; the words sit on paper strips low in the row, so the
## window and the balcony above them stay visible.

signal tapped(floor_number: int)
## The envelope on this row was tapped: open the letter in the box.
signal post_tapped(floor_number: int)

var floor_number: int = 0
var _post: PostMarker

## Everything the atmosphere pass draws sits here, in one node, so a floor row
## stays one draw pass per effect rather than a pile of children.
class Overlay:
    extends Control

    var glow_rects: Array = []
    var glow_color: Color = Color("#fff4dc")
    var glow_strength: float = 0.0
    var wear_density: float = 0.0
    var wear_tint: Color = Color("#6b5f53")
    var seed_value: int = 7

    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    func _draw() -> void:
        if wear_density > 0.0:
            draw_rect(Rect2(Vector2.ZERO, size), Color(wear_tint, wear_density * 0.30), true)
            var rng := RandomNumberGenerator.new()
            rng.seed = seed_value
            for index in range(int(wear_density * 90.0)):
                var spot := Vector2(rng.randf() * size.x, rng.randf() * size.y)
                var edge := rng.randf_range(2.0, 8.0)
                draw_rect(Rect2(spot, Vector2(edge, edge * 0.6)), Color(wear_tint, wear_density * 0.45), true)
        if glow_strength > 0.0:
            for rect in glow_rects:
                draw_rect(rect, Color(glow_color, glow_strength * 0.5), true)


## The hanging things: one cloth and one frond, each a single sprite turning
## about its top-centre anchor, so a rod can stay still while the cloth moves.
## A row without them has no node running a process, which is most rows.
class Sway:
    extends Control

    var items: Array = []
    var _clock: float = 0.0

    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        set_process(false)

    func clear() -> void:
        for item in items:
            (item["node"] as Node).queue_free()
        items.clear()
        set_process(false)

    func add(texture: Texture2D, at: Vector2, drawn: Vector2, degrees: float, seconds: float,
            phase: float, tint: Color = Color.WHITE, pivot: Vector2 = Vector2(-1, -1),
            frames: Array = [], frame_seconds: float = 0.0, start_cell: int = 0) -> void:
        if texture == null:
            return
        var sprite := TextureRect.new()
        sprite.texture = texture
        sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
        sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        sprite.position = at
        sprite.size = drawn
        # The pivot comes from data: it is where the thing actually hangs from,
        # in the same space as the anchor. Top-centre is only the fallback.
        sprite.pivot_offset = pivot if pivot.x >= 0.0 else Vector2(drawn.x * 0.5, 0.0)
        # The room's light, not the light the sprite was painted under.
        sprite.modulate = tint
        add_child(sprite)
        items.append({
            "node": sprite, "amp": deg_to_rad(degrees),
            "speed": TAU / maxf(0.1, seconds), "phase": phase,
            "frames": frames, "frame_seconds": maxf(0.01, frame_seconds),
            "frame_clock": float(start_cell) * maxf(0.01, frame_seconds),
        })
        set_process(true)

    func _process(delta: float) -> void:
        _clock += delta
        for item in items:
            var sprite: Control = item["node"]
            sprite.rotation = sin(_clock * float(item["speed"]) + float(item["phase"])) * float(item["amp"])
            var frames: Array = item["frames"]
            if frames.size() > 1:
                # Ping-pong, so the cloth returns the way it went.
                item["frame_clock"] = float(item["frame_clock"]) + delta
                var step := int(floor(float(item["frame_clock"]) / float(item["frame_seconds"])))
                var span := frames.size() * 2 - 2
                var at := step % span
                var index := at if at < frames.size() else span - at
                sprite.texture = frames[clampi(index, 0, frames.size() - 1)]


var _overlay: Overlay
var _sway: Sway
var _interior: RoomInterior
var _sky: TextureRect
var _band: TextureRect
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
    _sky = TextureRect.new()
    _sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _sky.stretch_mode = TextureRect.STRETCH_SCALE
    _sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _sky.visible = false
    add_child(_sky)

    _band = TextureRect.new()
    _band.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _band.stretch_mode = TextureRect.STRETCH_SCALE
    _band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _band.visible = false
    _band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_band)

    _sway = Sway.new()
    add_child(_sway)

    _overlay = Overlay.new()
    add_child(_overlay)

    _interior = RoomInterior.new()
    add_child(_interior)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_top", 40 if UIDir.is_rtl() else 54)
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
    _post = PostMarker.new()
    _post.size_flags_horizontal = Control.SIZE_SHRINK_END
    _post.visible = false
    _post.pressed.connect(func() -> void: post_tapped.emit(floor_number))
    right.add_child(_post)
    right.add_child(_alert)
    row.add_child(right)


func refresh(floor: Floor, tenant: Tenant, registry: DataRegistry, has_event: bool, selected: bool, light: UILight,
        has_post: bool = false) -> void:
    floor_number = floor.number
    _plate.text = str(floor.number)
    _apply_art(floor, registry, light)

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

    _rent.text = UIDir.money(UIStrings.currency(registry), floor.rent)
    _rent.add_theme_color_override("font_color", UITheme.INK)
    # The figure is already on the row; the caption is only its unit.
    _rent_caption.text = " ".join(UIStrings.text(registry, "ui.row.per_year", {"amount": ""}).split(" "))
    _alert.text = UIStrings.text(registry, "ui.row.problem").to_upper()
    _alert.visible = has_event
    if _post != null:
        _post.visible = has_post
        _post.queue_redraw()

    if tenant != null:
        _name.text = registry.name_text(tenant.name)
        _name.add_theme_color_override("font_color", UITheme.INK)
        _job.text = "%s · %d" % [UIStrings.job(registry, tenant.archetype_id, tenant.job), tenant.age]
        if tenant.rent_owed > 0:
            _job.text += "  ·  " + UIStrings.text(registry, "ui.row.owes", {
                "amount": UIDir.money(UIStrings.currency(registry), tenant.rent_owed),
            })
            _job.add_theme_color_override("font_color", UITheme.ALERT)
        else:
            _job.add_theme_color_override("font_color", UITheme.INK_SOFT)
    else:
        _name.text = UIStrings.field(room, "label").to_upper()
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


## The hanging overlays. Capped on purpose: every swaying sprite is a draw pass,
## so a tower of forty cloths is a frame-time problem, not a mood. Every third
## floor sways, which is three rows in a nine-floor tower.
func _apply_sway(floor: Floor, light: UILight) -> void:
    _sway.clear()
    # An abandoned room is exactly where a cloth on a rail says the most, so a
    # vacant floor sways too: the gate is the feature switch, not is_built.
    if not Atmosphere.enabled("sway"):
        return
    var sway: Dictionary = Atmosphere.sway()
    # The cap is a budget handed down by the screen, because which rows may
    # animate depends on which of them have a placement at all: a floor with a
    # cloth on its band matters more than every third floor.
    if not sway_allowed:
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = floor.number * 733
    # Which band this row wears, so a placement can belong to one room type.
    var band_id := ArtLibrary.band_id_for(floor.room_id if floor.is_built() else "empty", floor.number)
    for slot in (sway.get("slots", []) as Array):
        var spec: Dictionary = slot
        if not bool(spec.get("on", true)):
            continue
        var wanted := str(spec.get("band", ""))
        if wanted != "" and wanted != band_id:
            continue
        var anchor: Dictionary = spec.get("anchor", {})
        var pivot: Dictionary = spec.get("pivot", {})
        # A slot may give a square size or an explicit box; both are data.
        var raw_size: Variant = spec.get("size", 56)
        var box: Dictionary = raw_size if raw_size is Dictionary else {"x": raw_size, "y": raw_size}
        var size_scale := float(spec.get("scale", 0.5))
        var tint := Color.WHITE
        if Atmosphere.enabled("light_fit") and spec.has("baked_mean"):
            tint = UILight.light_fit(light.room_fill(light.wall), Color(str(spec["baked_mean"])))
        var at := Vector2(float(anchor.get("x", 0)), float(anchor.get("y", 0))) * size_scale
        var drawn := Vector2(float(box.get("x", 96)), float(box.get("y", 50))) * size_scale
        var pivot_at := Vector2(-1, -1)
        if pivot.has("x"):
            pivot_at = Vector2(float(pivot.get("x", 0)), float(pivot.get("y", 0))) * size_scale - at
        var cells := int(spec.get("cells", 1))
        _sway.add(ArtLibrary.sway_texture(str(spec.get("kind", "")), int(spec.get("cell", 0)), cells),
            at, drawn, float(spec.get("degrees", 1.0)),
            float(spec.get("seconds", 4.0)), rng.randf_range(0.0, TAU), tint, pivot_at,
            ArtLibrary.sway_frames(str(spec.get("kind", "")), cells),
            float(sway.get("frame_seconds", 0.0)), int(spec.get("cell", 0)))


## Painted art, when it is there: a band for the room, a city plate behind its
## glazing. When a band is missing the coded interior draws instead, so the game
## never depends on a file that has not landed.
func _apply_art(floor: Floor, registry: DataRegistry, light: UILight) -> void:
    var room_id := floor.room_id if floor.is_built() else "empty"
    var band_id := ArtLibrary.band_id_for(room_id, floor.number)
    var band := ArtLibrary.band_texture(band_id)
    _band.texture = band
    _band.visible = band != null
    _band.flip_h = UIDir.is_rtl()
    _interior.visible = band == null

    _overlay.seed_value = floor.number * 977
    if lift_here and band_id == "lift":
        # The gate itself, not the windows: the car is at this floor.
        _overlay.glow_rects = ArtLibrary.gate_rects("lift")
        _overlay.glow_color = Color("#ffe7b4")
        _overlay.glow_strength = 0.85
    elif Atmosphere.enabled("window_glow"):
        var glow := Atmosphere.glow(light.phase)
        _overlay.glow_rects = ArtLibrary.glazing_rects(band_id)
        _overlay.glow_color = glow["color"]
        _overlay.glow_strength = float(glow["strength"])
    else:
        _overlay.glow_rects = []
        _overlay.glow_strength = 0.0
    if Atmosphere.enabled("weathering") and floor.is_built():
        var wear := Atmosphere.wear(_first_year(registry), state_year(registry), _last_year(registry))
        _overlay.wear_density = float(wear["density"])
        _overlay.wear_tint = wear["tint"]
    else:
        _overlay.wear_density = 0.0
    _overlay.queue_redraw()
    _apply_sway(floor, light)

    var plate := ArtLibrary.plate_texture(registry, state_year(registry))
    _sky.texture = plate
    _sky.visible = plate != null and band != null
    if not _sky.visible:
        return
    var rect := ArtLibrary.plate_rect()
    var offset := ArtLibrary.floor_offset(floor.number)
    if UIDir.is_rtl():
        offset = -offset
    _sky.position = Vector2(rect.position.x + offset, rect.position.y)
    _sky.size = rect.size
    _sky.flip_h = floor.number % 2 == 0


func _first_year(registry: DataRegistry) -> int:
    return int((registry.eras[0] as Dictionary).get("from_calendar_year", 1972)) if not registry.eras.is_empty() else 1972


func _last_year(registry: DataRegistry) -> int:
    return int((registry.eras[registry.eras.size() - 1] as Dictionary).get("from_calendar_year", 2028)) if not registry.eras.is_empty() else 2028


## The calendar year is the row's business only through the plate, so it is set
## once per refresh by the screen.
var _year: int = 1972


var lift_here: bool = false
## Set by the tower screen: this row is inside the animation budget.
var sway_allowed: bool = false


func set_year(year: int) -> void:
    _year = year


## The car is standing at this floor: its gate is lit, which is the only sign in
## the building that the shaft is running while the player is looking at it.
func set_lift_here(here: bool) -> void:
    if lift_here == here:
        return
    lift_here = here
    queue_redraw()
    if _overlay != null:
        _overlay.queue_redraw()


func state_year(_registry: DataRegistry) -> int:
    return _year
