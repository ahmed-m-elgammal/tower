class_name SkyBackdrop
extends Control
## The city behind the building: dusk sky, low sun, two rows of rooftops.
## Drawn once per light change, never per frame. No textures, no allocation
## while drawing beyond the polygons themselves.

var light: UILight = UILight.new()
var seed_value: int = 7
## Where the street level sits, in this control's own pixels. The tower screen
## keeps it on the roofline, so the neighbours across the street line up.
var horizon: float = -1.0

var backdrop: Texture2D

var _last_phase: float = -1.0
var _last_year: int = -1
## The plate's own colour where it stops, sampled once, so the sky below it can
## carry on from the same colour instead of meeting it at a hard line.
var _plate_edge: Color = Color(0, 0, 0, 0)
var _plate_edge_ready := false


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    resized.connect(queue_redraw)


## The painted city for the era. Drawn instead of the coded skyline when it is
## there, so a missing file never leaves the tower floating.
func set_backdrop(tex: Texture2D) -> void:
    if backdrop == tex:
        return
    backdrop = tex
    queue_redraw()


func set_horizon(y: float) -> void:
    if absf(y - horizon) < 1.0:
        return
    horizon = y
    queue_redraw()


func set_light(new_light: UILight, year: int) -> void:
    if is_equal_approx(new_light.phase, _last_phase) and year == _last_year:
        return
    light = new_light
    _last_phase = new_light.phase
    _last_year = year
    queue_redraw()


func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        return
    _draw_sky(w, h)
    if backdrop != null:
        var painted := w * 0.5
        # The city's own skyline has to clear the parapet, so the plate's bottom
        # sits below the roofline and its buildings read above it.
        var bottom := (horizon + painted * 0.42) if horizon > 0.0 else h
        draw_texture_rect(backdrop, Rect2(0, bottom - painted, w, painted), false)
        _draw_below_plate(w, h, bottom)
        _draw_haze(w, h)
        return
    _draw_sun(w, h)
    _draw_clouds(w, h)
    _draw_skyline(w, h)
    _draw_haze(w, h)


## The sky has to keep going after the panorama stops. The plate's own bottom
## colour is sampled once and the gradient below it starts there, so the eye
## finds no edge: without this the evening sky is a flat slab under a straight
## line, which reads as a missing texture.
func _draw_below_plate(w: float, h: float, top: float) -> void:
    if top >= h - 1.0:
        return
    var from := _plate_colour()
    var points := PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)])
    var colours := PackedColorArray([from, from, light.sky_bottom, light.sky_bottom])
    draw_polygon(points, colours)


func _plate_colour() -> Color:
    if _plate_edge_ready:
        return _plate_edge
    _plate_edge_ready = true
    if backdrop == null:
        return light.sky_bottom
    var image := backdrop.get_image()
    if image == null:
        return light.sky_bottom
    var row := maxi(0, image.get_height() - 1)
    var total := Color(0, 0, 0, 0)
    var count := 0
    for x in range(0, image.get_width(), 12):
        total += image.get_pixel(x, row)
        count += 1
    if count > 0:
        _plate_edge = total / float(count)
    else:
        _plate_edge = light.sky_bottom
    return _plate_edge


func _draw_sky(w: float, h: float) -> void:
    var points := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
    var colours := PackedColorArray([light.sky_top, light.sky_top, light.sky_bottom, light.sky_bottom])
    draw_polygon(points, colours)


func _draw_sun(w: float, h: float) -> void:
    var centre := Vector2(light.glow_at.x * w, light.glow_at.y * h)
    var reach := w * 0.95
    for step in range(7, 0, -1):
        var t := float(step) / 7.0
        var radius := reach * t
        var alpha := light.glow_strength * 0.16 * (1.0 - t) + 0.03
        draw_circle(centre, radius, Color(light.glow, alpha))
    draw_circle(centre, w * 0.055, Color(light.glow, 0.55 + 0.25 * light.glow_strength))


func _draw_clouds(w: float, h: float) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    for index in range(5):
        var centre := Vector2(rng.randf_range(0.05, 0.95) * w, rng.randf_range(0.08, 0.34) * h)
        var width := rng.randf_range(0.10, 0.24) * w
        var height := width * 0.26
        var tint := Color(light.glow, 0.10 + 0.05 * float(index % 2))
        for puff in range(3):
            var offset := Vector2((float(puff) - 1.0) * width * 0.32, 0.0)
            draw_circle(centre + offset, height, tint)


func _draw_skyline(w: float, h: float) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value + 31
    var base := horizon if horizon > 0.0 else h * 0.18
    base = clampf(base, h * 0.05, h * 0.9)
    _row(w, h, rng, base - h * 0.03, 0.34, Color(light.silhouette, 0.30))
    _row(w, h, rng, base, 0.50, Color(light.silhouette, 0.55))


func _row(w: float, h: float, rng: RandomNumberGenerator, base: float, alpha: float, tint: Color) -> void:
    var x := -w * 0.04
    while x < w * 1.04:
        var width := rng.randf_range(0.045, 0.115) * w
        var height := rng.randf_range(0.045, 0.16) * h
        draw_rect(Rect2(x, base - height, width, height + h * 0.3), tint, true)
        var windows := int(rng.randf_range(1.0, 4.0))
        for window_index in range(windows):
            var wx := x + width * rng.randf_range(0.15, 0.75)
            var wy := base - height + height * rng.randf_range(0.15, 0.7)
            draw_rect(Rect2(wx, wy, width * 0.12, h * 0.008), Color(light.window_glow, 0.55), true)
        if rng.randf() > 0.45:
            draw_rect(Rect2(x + width * 0.42, base - height - h * 0.012, width * 0.16, h * 0.012), tint, true)
        x += width * rng.randf_range(0.86, 1.25)
    draw_rect(Rect2(0, base, w, h * 0.4), Color(tint, alpha * 0.5), true)


func _draw_haze(w: float, h: float) -> void:
    var top := maxf(h * 0.06, (horizon if horizon > 0.0 else h * 0.18) - h * 0.22)
    var points := PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)])
    var colours := PackedColorArray([
        Color(light.haze, 0.0), Color(light.haze, 0.0),
        Color(light.haze, 0.34), Color(light.haze, 0.34),
    ])
    draw_polygon(points, colours)
