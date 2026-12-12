class_name LobbyStrip
extends Control
## The ground floor: where the lift lands, where the street door is, and the one
## room in the building that belongs to nobody. Drawn in code until a painted
## band lands, then the band draws and the code steps out of the way, the same
## way a floor row works.

signal tapped()
## A person at the door was picked. Not a menu: the tap lands on the figure.
signal applicant_chosen(floor: int, index: int)

var light: UILight = UILight.new()
var address: String = ""
var lift_floor: int = 0
var arrivals: int = 0
var condition: int = 100
## Who is standing at the door and which floor they are asking about.
var applicants: Array = []
var applicant_floor: int = 0
## Art review only. Normal play has exactly two interactive slots.
var debug_cast: PackedStringArray = []

## The band is painted, not a child node. A child Control draws after its
## parent's own drawing, so a TextureRect child would sit on top of the address,
## the car's floor and the neglect, which is the opposite of what this room
## needs. Drawing it inside _draw keeps the overlays above it.
var _band_tex: Texture2D


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(0, 156)
    resized.connect(queue_redraw)


func refresh(p_light: UILight, p_address: String, p_lift_floor: int, p_arrivals: int, p_condition: int = 100,
        p_applicants: Array = [], p_applicant_floor: int = 0) -> void:
    light = p_light
    address = p_address
    lift_floor = p_lift_floor
    arrivals = p_arrivals
    condition = p_condition
    applicants = p_applicants
    applicant_floor = p_applicant_floor
    _band_tex = ArtLibrary.lobby_texture()
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var index := _applicant_at(event.position)
        if index >= 0:
            applicant_chosen.emit(applicant_floor, index)
        else:
            tapped.emit()
        accept_event()


## Which person at the door the tap landed on, or -1 for the room itself.
func _applicant_at(point: Vector2) -> int:
    var slots: Array = ArtLibrary.lobby_dots("door")
    for index in range(mini(applicants.size(), slots.size())):
        var centre: Vector2 = slots[index]
        if Rect2(centre - Vector2(30, 70), Vector2(60, 80)).has_point(point):
            return index
    return -1


func _draw() -> void:
    var w := size.x
    var h := size.y
    var painted := _band_tex != null
    if painted:
        draw_texture_rect(_band_tex, Rect2(0, 0, w, h), false, Color(1, 1, 1, 1))
    else:
        _draw_coded(w, h)
    # The overlays draw either way. The band cannot carry the car's floor or how
    # neglected the room is, and those are the room's only changing information,
    # so an early return here would make the painted room a step backwards from
    # the coded one. No address: the HUD already reads the street and the let
    # count, and the painted enamel plate stays blank.
    var scale := ArtLibrary.band_scale()
    var lamp := ArtLibrary.lobby_overlay("lamp")
    if lamp.size.x > 0.0:
        var anchor := ArtLibrary.lobby_anchor("lamp")
        var lit := Color(light.glow, 0.85 if painted else 0.95)
        draw_circle(anchor, lamp.size.x * 0.5, Color(lit, 0.35))
        draw_circle(anchor, lamp.size.x * 0.34, lit)
        var font := get_theme_default_font()
        var label := str(lift_floor)
        var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
        draw_string(font, anchor + Vector2(-label_size.x * 0.5, label_size.y * 0.34), label,
            HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(light.wall_shade, 0.95))
    var dots: Array = ArtLibrary.lobby_dots("arrivals")
    if arrivals > 0 and not dots.is_empty():
        for index in range(mini(arrivals, dots.size())):
            var centre: Vector2 = dots[index]
            draw_circle(centre, 9.0 * scale, Color(light.window_glow, 0.9))
            draw_circle(centre, 9.0 * scale, Color(light.wall_shade, 0.5), false, 1.5)
    for i in range(debug_cast.size()):
        var id := debug_cast[i]
        var foot := Vector2(w * (float(i) + 0.8) / (float(debug_cast.size()) + 0.6), h - 7.0)
        _draw_figure(id, "cast_%s" % id, foot)
    # The people at the door. Two of them, standing in front of the street door
    # with what a person can see from across the road: who they are and what
    # they offer. What they are not saying comes after the door opens.
    var slots: Array = ArtLibrary.lobby_dots("door")
    if not applicants.is_empty() and not slots.is_empty():
        var font := get_theme_default_font()
        for index in range(mini(applicants.size(), slots.size())):
            var person: Dictionary = applicants[index]
            var foot: Vector2 = slots[index]
            # A painted figure when one has landed, and the drawn stand-in
            # until then. Both stand on the same anchor, so swapping the art in
            # does not move anybody.
            var figure_id := str(person.get("figure", "01"))
            if not _draw_figure(figure_id, str(person.get("id", "")), foot):
                var coats := [Color(0.19, 0.15, 0.13, 0.92), Color(0.16, 0.22, 0.24, 0.92)]
                var coat: Color = coats[index % coats.size()]
                var rim := Color(0.99, 0.93, 0.80, 0.55)
                var head := foot - Vector2(0, 82 - index * 4)
                draw_circle(head, 12.5, rim)
                draw_circle(head, 11.0, coat)
                draw_rect(Rect2(head + Vector2(-13, 8), Vector2(26, 52)), rim, true)
                draw_rect(Rect2(head + Vector2(-11, 10), Vector2(22, 48)), coat, true)
                draw_rect(Rect2(foot - Vector2(10, 24), Vector2(8, 24)), coat, true)
                draw_rect(Rect2(foot + Vector2(2, -24), Vector2(8, 24)), coat, true)
            var tag_top := 146.0
            var tag := Rect2(foot - Vector2(58, tag_top), Vector2(116, 48))
            draw_rect(tag, Color(0.97, 0.93, 0.84, 0.95), true)
            draw_rect(tag, Color(0.42, 0.33, 0.24, 0.55), false, 1.0)
            draw_string(font, tag.position + Vector2(6, 15), str(person.get("name", "")),
                HORIZONTAL_ALIGNMENT_LEFT, tag.size.x - 12, 12, Color(0.20, 0.16, 0.12))
            draw_string(font, tag.position + Vector2(6, 28),
                "%s, %d" % [str(person.get("job", "")), int(person.get("age", 0))],
                HORIZONTAL_ALIGNMENT_LEFT, tag.size.x - 12, 10, Color(0.34, 0.27, 0.20))
            draw_string(font, tag.position + Vector2(6, 41),
                offer_line(int(person.get("offer_rent", 0))),
                HORIZONTAL_ALIGNMENT_LEFT, tag.size.x - 12, 10, Color(0.24, 0.36, 0.24))
    var neglect := clampf(1.0 - float(condition) / 100.0, 0.0, 1.0)
    if neglect > 0.0:
        draw_rect(Rect2(0, 0, w, h), Color(0.20, 0.16, 0.12, 0.30 * neglect), true)
        var rng := RandomNumberGenerator.new()
        rng.seed = 991
        for _i in range(int(neglect * 70.0)):
            var spot := Vector2(rng.randf() * w, rng.randf() * h)
            draw_rect(Rect2(spot, Vector2(rng.randf_range(3.0, 9.0), rng.randf_range(2.0, 5.0))),
                Color(0.16, 0.13, 0.10, 0.25 * neglect), true)


func _draw_figure(id: String, household_id: String, foot: Vector2) -> bool:
    var texture := ArtLibrary.door_figure_frame(id, 0)
    if texture == null:
        return false
    draw_texture_rect(texture, Rect2(foot - ArtLibrary.door_figure_foot(id, 0), ArtLibrary.door_figure_size()),
        false, ArtLibrary.door_tint(household_id))
    return true


## The stand-in room, drawn only until a painted band lands.
func _draw_coded(w: float, h: float) -> void:
    var wall := light.room_fill(light.wall, 0.6)
    var deep := light.room_fill(light.wall_shade, 0.4)
    var plinth := h * 0.16
    draw_rect(Rect2(0, 0, w, h), wall, true)
    draw_rect(Rect2(0, h - plinth, w, plinth), deep, true)
    draw_rect(Rect2(0, h - plinth - 2.0, w, 2.0), Color(deep, 0.7), true)
    var door := Rect2(w * 0.07, h * 0.18, w * 0.15, h * 0.66)
    draw_rect(door, Color(light.glass, 0.9), true)
    draw_rect(door, Color(light.window_glow, 0.5), false, 3.0)
    var out := Rect2(w * 0.76, h * 0.16, w * 0.17, h * 0.70)
    draw_rect(out, Color(light.sky_bottom, 0.85), true)
    draw_rect(out, Color(light.wall_shade, 0.9), false, 4.0)


## What they say they can pay. Kept in one place so the door and the ledger
## cannot drift apart.
func offer_line(amount: int) -> String:
    return "offers %d a year" % amount
