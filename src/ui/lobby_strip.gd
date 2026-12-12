class_name LobbyStrip
extends Control
## The ground floor: where the lift lands, where the street door is, and the one
## room in the building that belongs to nobody. Drawn in code until a painted
## band lands, then the band draws and the code steps out of the way, the same
## way a floor row works.

signal tapped()

var light: UILight = UILight.new()
var address: String = ""
var lift_floor: int = 0
var arrivals: int = 0
var condition: int = 100

var _band: TextureRect


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(0, 156)
    _band = TextureRect.new()
    _band.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _band.stretch_mode = TextureRect.STRETCH_SCALE
    _band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _band.visible = false
    add_child(_band)
    resized.connect(queue_redraw)


func refresh(p_light: UILight, p_address: String, p_lift_floor: int, p_arrivals: int, p_condition: int = 100) -> void:
    light = p_light
    address = p_address
    lift_floor = p_lift_floor
    arrivals = p_arrivals
    condition = p_condition
    var band := ArtLibrary.lobby_texture()
    _band.texture = band
    _band.visible = band != null
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        tapped.emit()
        accept_event()


func _draw() -> void:
    if _band.visible:
        return
    var w := size.x
    var h := size.y
    var wall := light.room_fill(light.wall, 0.6)
    var deep := light.room_fill(light.wall_shade, 0.4)
    # The lobby is the one room with a stone floor: a plinth, then the wall.
    var plinth := h * 0.16
    draw_rect(Rect2(0, 0, w, h), wall, true)
    draw_rect(Rect2(0, h - plinth, w, plinth), deep, true)
    draw_rect(Rect2(0, h - plinth - 2.0, w, 2.0), Color(deep, 0.7), true)
    # The lift doorway, left: the one opening in the building that is a machine.
    var door := Rect2(w * 0.07, h * 0.18, w * 0.15, h * 0.66)
    draw_rect(door, Color(light.glass, 0.9), true)
    draw_rect(door, Color(light.window_glow, 0.5), false, 3.0)
    var split := door.position.x + door.size.x * 0.5
    draw_line(Vector2(split, door.position.y), Vector2(split, door.end.y), Color(light.window_glow, 0.45), 2.0)
    # A lit floor indicator over the lift, so the shaft is doing something.
    var lamp := Rect2(door.position.x + door.size.x * 0.32, door.position.y - h * 0.13, door.size.x * 0.36, h * 0.09)
    draw_rect(lamp, Color(light.glow, 0.9), true)
    # The car's floor, in the lamp: the shaft is doing something, and the number
    # is the one thing in this room that changes without anyone saying so.
    if lift_floor >= 0:
        var font_lift := get_theme_default_font()
        var label := str(lift_floor)
        var label_size := font_lift.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 15)
        draw_string(font_lift, Vector2(lamp.position.x + (lamp.size.x - label_size.x) * 0.5,
            lamp.position.y + lamp.size.y * 0.82), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 15,
            Color(light.wall_shade, 0.95))
    # The street door, right: daylight, a step, and the way in.
    var out := Rect2(w * 0.76, h * 0.16, w * 0.17, h * 0.70)
    draw_rect(out, Color(light.sky_bottom, 0.85), true)
    draw_rect(out, Color(light.wall_shade, 0.9), false, 4.0)
    draw_line(Vector2(out.position.x, out.position.y + out.size.y * 0.45),
        Vector2(out.end.x, out.position.y + out.size.y * 0.45), Color(light.wall_shade, 0.7), 2.0)
    # The plaque by the lift: the address, which is the building's own name.
    if address != "":
        var font := get_theme_default_font()
        var plaque := Rect2(w * 0.30, h * 0.30, w * 0.30, h * 0.22)
        draw_rect(plaque, Color(deep, 0.85), true)
        draw_rect(plaque, Color(light.glow, 0.35), false, 2.0)
        var text_size := font.get_string_size(address, HORIZONTAL_ALIGNMENT_CENTER, -1, 22)
        draw_string(font, Vector2(plaque.position.x + (plaque.size.x - text_size.x) * 0.5,
            plaque.position.y + plaque.size.y * 0.62), address, HORIZONTAL_ALIGNMENT_CENTER, -1, 22,
            Color(light.glow, 0.92))
    # The lobby is the one room everyone walks through, so its neglect shows:
    # a grubby wall, worn tiles and a scuff by the door as the condition drops.
    var neglect := clampf(1.0 - float(condition) / 100.0, 0.0, 1.0)
    if neglect > 0.0:
        draw_rect(Rect2(0, 0, w, h), Color(0.20, 0.16, 0.12, 0.30 * neglect), true)
        var rng := RandomNumberGenerator.new()
        rng.seed = 991
        for _i in range(int(neglect * 70.0)):
            var spot := Vector2(rng.randf() * w, rng.randf() * h)
            draw_rect(Rect2(spot, Vector2(rng.randf_range(3.0, 9.0), rng.randf_range(2.0, 5.0))),
                Color(0.16, 0.13, 0.10, 0.25 * neglect), true)
        draw_rect(Rect2(0, h - plinth, w, plinth), Color(0.22, 0.17, 0.12, 0.35 * neglect), true)
    # Who came and went: the one number this room owns.
    if arrivals > 0:
        var font2 := get_theme_default_font()
        var spot := Vector2(w * 0.30, h * 0.72)
        for index in range(mini(arrivals, 5)):
            draw_circle(spot + Vector2(float(index) * 14.0, 0), 4.0, Color(light.window_glow, 0.8))
