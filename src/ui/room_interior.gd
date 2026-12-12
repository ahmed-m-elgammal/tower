class_name RoomInterior
extends Control
## One floor of the building, drawn as a room rather than a row: back wall,
## a lit window with somebody in it, a balcony rail with plants, furniture in
## silhouette, a slab between floors. All shapes, all cheap, redrawn only when
## the floor or the light changes.

var light: UILight = UILight.new()
var tint: Color = UITheme.CLAY
var kind: String = ""
var occupied: bool = false
var floor_number: int = 1
var has_problem: bool = false
var selected: bool = false

var _key: String = ""


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(queue_redraw)


func setup(p_light: UILight, p_tint: Color, p_kind: String, p_occupied: bool, p_floor: int, p_problem: bool, p_selected: bool) -> void:
    var key := "%d|%s|%s|%s|%s|%s|%s|%s" % [
        p_floor, p_tint.to_html(), p_kind, str(p_occupied), str(p_problem), str(p_selected),
        p_light.wall.to_html() + p_light.window_glow.to_html() + str(snappedf(p_light.phase, 0.02)),
    ]
    if key == _key:
        return
    _key = key
    light = p_light
    tint = p_tint
    kind = p_kind
    occupied = p_occupied
    floor_number = p_floor
    has_problem = p_problem
    selected = p_selected
    queue_redraw()


func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        return
    var built := kind != ""
    var wall := light.room_fill(tint, 1.0) if built else Color("#e6d8bd").lerp(light.wall, 0.12)
    draw_rect(Rect2(0, 0, w, h), wall, true)
    _draw_wall_depth(w, h)
    if built:
        _draw_window(w, h, Rect2(w * 0.05, h * 0.06, w * 0.24, h * 0.34), true)
        _draw_window(w, h, Rect2(w * 0.70, h * 0.06, w * 0.19, h * 0.28), false)
        _draw_furniture(w, h)
        _draw_balcony(w, h)
    else:
        _draw_unbuilt(w, h)
    _draw_slab(w, h)
    if has_problem:
        _draw_problem(w, h)
    if selected:
        _draw_selection(w, h)


func _draw_wall_depth(w: float, h: float) -> void:
    var edge := w * 0.07
    var shade := Color(light.wall_shade, 0.28)
    var clear := Color(light.wall_shade, 0.0)
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(edge, 0), Vector2(edge, h), Vector2(0, h)]),
        PackedColorArray([shade, clear, clear, shade]))
    draw_polygon(PackedVector2Array([Vector2(w - edge, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - edge, h)]),
        PackedColorArray([clear, shade, shade, clear]))
    draw_rect(Rect2(0, 0, w, h * 0.05), Color(light.wall_shade, 0.30), true)


func _draw_window(w: float, h: float, frame: Rect2, with_tenant: bool) -> void:
    if occupied:
        draw_rect(frame.grow(14.0), Color(light.window_glow, 0.07), true)
        draw_rect(frame.grow(7.0), Color(light.window_glow, 0.12), true)
    draw_rect(frame, Color(UITheme.INK, 0.42), true)
    var inner := frame.grow(-5.0)
    var gap := 4.0
    var cell := Vector2((inner.size.x - gap) * 0.5, (inner.size.y - gap) * 0.5)
    var rng := RandomNumberGenerator.new()
    rng.seed = floor_number * 37 + int(frame.position.x)
    for column in range(2):
        for row in range(2):
            var pane := Rect2(inner.position + Vector2(float(column) * (cell.x + gap), float(row) * (cell.y + gap)), cell)
            var lit := occupied and rng.randf() < 0.70 + light.lit_bias * 0.30
            draw_rect(pane, light.pane(not lit), true)
            if lit:
                draw_rect(pane.grow(-3.0), Color("#fff0cd", 0.22), true)
                draw_rect(Rect2(pane.position.x, pane.position.y + pane.size.y * 0.72, pane.size.x, pane.size.y * 0.28),
                    Color(light.window_glow, 0.30), true)
            if lit:
                draw_rect(Rect2(pane.position + Vector2(0, pane.size.y * 0.5),
                    Vector2(pane.size.x, pane.size.y * 1.9)), Color(light.window_glow, 0.12), true)
    draw_rect(Rect2(inner.position.x + inner.size.x * 0.5 - 2.0, inner.position.y, 4.0, inner.size.y),
        Color(UITheme.INK, 0.30), true)
    draw_rect(Rect2(inner.position.x, inner.position.y + inner.size.y * 0.5 - 2.0, inner.size.x, 4.0),
        Color(UITheme.INK, 0.30), true)
    draw_rect(Rect2(frame.position.x - 6.0, frame.position.y + frame.size.y, frame.size.x + 12.0, 6.0),
        Color(UITheme.CREAM, 0.42), true)
    if with_tenant and occupied:
        var head := Vector2(inner.position.x + inner.size.x * 0.5, inner.position.y + inner.size.y * 0.52)
        draw_circle(head, minf(cell.x, cell.y) * 0.22, Color(UITheme.INK, 0.55))
        draw_rect(Rect2(head.x - cell.x * 0.26, head.y + cell.y * 0.18, cell.x * 0.52, cell.y * 0.70),
            Color(UITheme.INK, 0.55), true)


func _draw_furniture(w: float, h: float) -> void:
    var dark := Color(UITheme.INK, 0.34)
    var warm := Color(light.window_glow, 0.45)
    match kind:
        "shop":
            draw_rect(Rect2(w * 0.32, h * 0.08, w * 0.34, h * 0.10), Color(UITheme.BRICK, 0.55), true)
            for stripe in range(4):
                draw_rect(Rect2(w * (0.32 + 0.085 * float(stripe)), h * 0.08, w * 0.042, h * 0.10),
                    Color(UITheme.CREAM, 0.30), true)
            draw_rect(Rect2(w * 0.60, h * 0.40, w * 0.20, h * 0.10), dark, true)
        "workshop":
            draw_line(Vector2(w * 0.44, h * 0.06), Vector2(w * 0.44, h * 0.18), Color(UITheme.INK, 0.35), 3.0)
            draw_circle(Vector2(w * 0.44, h * 0.21), h * 0.06, warm)
            draw_rect(Rect2(w * 0.36, h * 0.38, w * 0.26, h * 0.08), dark, true)
        "lift":
            draw_rect(Rect2(w * 0.33, h * 0.04, w * 0.34, h * 0.92), Color(UITheme.INK, 0.26), true)
            draw_rect(Rect2(w * 0.36, h * 0.14, w * 0.28, h * 0.66), Color(light.wall_shade, 0.50), true)
            draw_line(Vector2(w * 0.50, h * 0.02), Vector2(w * 0.50, h * 0.98), Color(UITheme.INK, 0.35), 3.0)
        _:
            draw_rect(Rect2(w * 0.34, h * 0.34, w * 0.24, h * 0.12), dark, true)
            draw_rect(Rect2(w * 0.35, h * 0.28, w * 0.10, h * 0.07), Color(UITheme.INK, 0.24), true)
            draw_line(Vector2(w * 0.52, h * 0.06), Vector2(w * 0.52, h * 0.12), Color(UITheme.INK, 0.30), 3.0)
            draw_circle(Vector2(w * 0.52, h * 0.15), h * 0.05, warm)


func _draw_balcony(w: float, h: float) -> void:
    var rail_y := h * 0.44
    var rail := Color(UITheme.INK, 0.26)
    draw_rect(Rect2(w * 0.02, rail_y, w * 0.62, 4.0), rail, true)
    var count := 12
    for index in range(count):
        var x := w * 0.03 + float(index) * (w * 0.60 / float(count - 1))
        draw_rect(Rect2(x, rail_y, 2.0, h * 0.05), Color(UITheme.INK, 0.14), true)
    var rng := RandomNumberGenerator.new()
    rng.seed = floor_number * 53 + 7
    var plants := 2 + (floor_number % 2)
    var leaf := Color(UITheme.OLIVE, 0.80).lerp(light.window_glow, 0.12)
    for index in range(plants):
        var x := w * (0.06 + 0.16 * float(index)) + rng.randf_range(-8.0, 8.0)
        var top := rail_y - 4.0
        draw_rect(Rect2(x - 10.0, top, 20.0, 14.0), Color(UITheme.BRICK, 0.90), true)
        draw_rect(Rect2(x - 11.0, top, 22.0, 4.0), Color(UITheme.BRICK_LIGHT, 0.95), true)
        for leaf_index in range(4):
            var angle := -1.35 + 0.55 * float(leaf_index)
            var tip := Vector2(x + sin(angle) * 26.0, top - 18.0 - cos(angle) * 30.0)
            draw_line(Vector2(x, top), tip, leaf.darkened(0.12), 4.0)
            draw_circle(tip, 8.0, leaf)
            draw_circle(tip + Vector2(-4.0, 3.0), 5.0, leaf.darkened(0.08))
    if floor_number % 3 == 0:
        draw_line(Vector2(w * 0.66, rail_y - 2.0), Vector2(w * 0.66, rail_y - 26.0), Color(UITheme.INK, 0.22), 2.0)
        draw_rect(Rect2(w * 0.66 - 16.0, rail_y - 30.0, 32.0, 12.0), Color(UITheme.CREAM, 0.35), true)


func _draw_unbuilt(w: float, h: float) -> void:
    var dash := Color(UITheme.INK, 0.12)
    var x := w * 0.06
    while x < w * 0.34:
        draw_rect(Rect2(x, h * 0.24, w * 0.018, 3.0), dash, true)
        x += w * 0.036
    draw_rect(Rect2(w * 0.05, h * 0.10, w * 0.24, h * 0.26), Color(UITheme.INK, 0.05), true)
    draw_rect(Rect2(w * 0.05, h * 0.10, w * 0.24, h * 0.26), Color(UITheme.INK, 0.10), false, 2.0)


func _draw_slab(w: float, h: float) -> void:
    draw_rect(Rect2(0, h - 7.0, w, 7.0), Color(light.wall_shade, 0.60), true)
    draw_rect(Rect2(0, h - 9.0, w, 2.0), Color(UITheme.CREAM, 0.28), true)


func _draw_problem(w: float, h: float) -> void:
    draw_rect(Rect2(0, 0, 6.0, h), Color(UITheme.ALERT, 0.85), true)
    draw_rect(Rect2(w - 6.0, 0, 6.0, h), Color(UITheme.ALERT, 0.85), true)


func _draw_selection(w: float, h: float) -> void:
    draw_rect(Rect2(0, 0, w, h), Color(UITheme.GOLD, 0.95), false, 5.0)
    draw_rect(Rect2(0, 0, w, h * 0.10), Color(UITheme.GOLD, 0.18), true)
