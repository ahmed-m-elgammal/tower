class_name UILight
extends RefCounted
## Time of day and decade, reduced to one light state. The tower is lit from
## outside, so sky, walls and windows agree with each other. Pure values.

const MORNING := {"top": "#8fb4d6", "bottom": "#f8dcb4", "haze": "#f6d3a4",
    "glow": "#fff3d6", "wall": "#b97049", "shade": "#8f4c2e",
    "sil": "#7d7a92", "lit": "#ffc877"}
const NOON := {"top": "#7fa8ce", "bottom": "#f3d4a4", "haze": "#f0d7b3",
    "glow": "#fff6e2", "wall": "#b2653f", "shade": "#8a4728",
    "sil": "#79758e", "lit": "#ffc46b"}
const DUSK := {"top": "#5b5f8c", "bottom": "#f4b183", "haze": "#f2a273",
    "glow": "#ffd9a0", "wall": "#a85a38", "shade": "#7d3f26",
    "sil": "#5a5470", "lit": "#ffbd63"}
const EVENING := {"top": "#2a3054", "bottom": "#7a5570", "haze": "#9a6470",
    "glow": "#f5c98f", "wall": "#8f4c30", "shade": "#653222",
    "sil": "#2f2c44", "lit": "#ffb85c"}

var sky_top: Color = Color("#8fb4d6")
var sky_bottom: Color = Color("#f6e2c0")
var haze: Color = Color("#f3c391")
var glow: Color = Color("#fff0cf")
var glow_at: Vector2 = Vector2(0.72, 0.28)
var glow_strength: float = 0.55
var silhouette: Color = Color("#6f6a86")
var wall: Color = Color("#b2653f")
var wall_shade: Color = Color("#8d4a2c")
var glass: Color = Color("#3a3128")
var window_glow: Color = Color("#ffd79a")
var lit_bias: float = 0.0
var room_warmth: float = 0.6
var phase: float = 0.0


## day runs 1..days_per_year: the light moves as the player closes the days.
static func for_day(calendar_year: int, day: int, days_per_year: int) -> UILight:
    var light := UILight.new()
    var span := float(maxi(1, days_per_year))
    var t := clampf((float(day - 1) + 0.5) / span, 0.0, 1.0)
    light.phase = t
    var anchors: Array = [MORNING, NOON, DUSK, EVENING]
    var scaled := t * float(anchors.size() - 1)
    var index := clampi(int(floor(scaled)), 0, anchors.size() - 2)
    var mix := scaled - float(index)
    var a: Dictionary = anchors[index]
    var b: Dictionary = anchors[index + 1]
    light.sky_top = _mix(a, b, "top", mix)
    light.sky_bottom = _mix(a, b, "bottom", mix)
    light.haze = _mix(a, b, "haze", mix)
    light.glow = _mix(a, b, "glow", mix)
    light.wall = _mix(a, b, "wall", mix)
    light.wall_shade = _mix(a, b, "shade", mix)
    light.silhouette = _mix(a, b, "sil", mix)
    light.window_glow = _mix(a, b, "lit", mix)
    light.glow_at = Vector2(0.78 - 0.55 * t, 0.12 + 0.34 * t)
    light.glow_strength = 0.35 + 0.5 * t
    light.lit_bias = t * 0.55
    light.room_warmth = 0.35 + 0.45 * t
    light.apply_era(calendar_year)
    return light


## The decade is the second half of the light: soot, then sodium streetlight.
func apply_era(calendar_year: int) -> void:
    if calendar_year >= 1991:
        var age := clampf(float(calendar_year - 1991) / 20.0, 0.0, 1.0)
        wall = wall.lerp(Color("#9c5b3c"), 0.25 + 0.35 * age)
        wall_shade = wall_shade.lerp(Color("#6b3a26"), 0.30 + 0.35 * age)
        glass = glass.lerp(Color("#2f3b45"), 0.4 * age)
        window_glow = window_glow.lerp(Color("#ffe1ad"), 0.35 * age)
        lit_bias = minf(1.0, lit_bias + 0.15 * age)
        silhouette = silhouette.lerp(Color("#43405c"), 0.4 * age)


static func _mix(a: Dictionary, b: Dictionary, key: String, t: float) -> Color:
    return Color(str(a.get(key, "#ffffff"))).lerp(Color(str(b.get(key, "#ffffff"))), t)


## A room's own colour, pulled toward this light so the facade holds together.
func room_fill(tint: Color, warmth: float = 1.0) -> Color:
    return tint.lerp(Color("#5c3a29"), 0.44).lerp(window_glow, 0.09 * room_warmth * warmth)


func pane(unlit: bool) -> Color:
    if unlit:
        return glass.lerp(sky_top, 0.34)
    return window_glow.lerp(Color("#ffe7b4"), 0.16)


func is_night() -> bool:
    return phase > 0.72
