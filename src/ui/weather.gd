class_name Weather
extends Control
## Dust in the air and rain across the tower, both drawn by one node: a single
## canvas item, no child nodes, nothing allocated while drawing. Particles are
## seeded once per size change, so a frame costs the draws and nothing else.

var dust_on := false
var rain_on := false

var _clock: float = 0.0
var _motes: Array = []
var _drops: Array = []
var _built_for := Vector2(-1, -1)
var _built_flags: int = -1


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_process(false)
    resized.connect(_rebuild)


## The first configure can arrive before the rows have a size, so a resize
## rebuilds with whatever is switched on at that moment.
func _rebuild() -> void:
    configure(dust_on, rain_on)


func configure(dust_enabled: bool, rain_enabled: bool) -> void:
    var flags := (1 if dust_enabled else 0) + (2 if rain_enabled else 0)
    if flags == _built_flags and size.is_equal_approx(_built_for):
        return
    dust_on = dust_enabled
    rain_on = rain_enabled
    _built_flags = flags
    _built_for = size
    _motes.clear()
    _drops.clear()
    if flags == 0 or size.x <= 0.0 or size.y <= 0.0:
        set_process(false)
        return
    var dust: Dictionary = Atmosphere.data().get("dust", {})
    var rain: Dictionary = Atmosphere.data().get("rain", {})
    var rng := RandomNumberGenerator.new()
    rng.seed = 4241
    if dust_on:
        for _i in range(int(dust.get("count", 34))):
            _motes.append(Vector3(rng.randf() * size.x, rng.randf() * size.y, rng.randf()))
    if rain_on:
        for _i in range(int(rain.get("drops", 80))):
            _drops.append(Vector3(rng.randf() * size.x, rng.randf() * size.y, rng.randf()))
    set_process(true)
    queue_redraw()


func _process(delta: float) -> void:
    _clock += delta
    queue_redraw()


func _draw() -> void:
    var dust: Dictionary = Atmosphere.data().get("dust", {})
    var rain: Dictionary = Atmosphere.data().get("rain", {})
    if rain_on:
        var haze := float(rain.get("haze_alpha", 0.1))
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.68, 0.78, haze), true)
        var speed := float(rain.get("speed", 900.0))
        var alpha := float(rain.get("alpha", 0.22))
        for drop in _drops:
            var v: Vector3 = drop
            var y := fposmod(v.y + _clock * speed * (0.7 + 0.3 * v.z), size.y)
            var x := fposmod(v.x + _clock * 40.0, size.x)
            draw_line(Vector2(x, y), Vector2(x - 3.5, y + 24.0),
                Color(0.88, 0.92, 1.0, alpha * (0.5 + 0.5 * v.z)), 2.0)
    if dust_on:
        var alpha := float(dust.get("alpha", 0.18))
        var radius := float(dust.get("size", 2.0))
        var speed := float(dust.get("speed", 6.0))
        for mote in _motes:
            var v: Vector3 = mote
            var y := fposmod(v.y - _clock * speed * (0.4 + 0.6 * v.z), size.y)
            var x := fposmod(v.x + sin(_clock * 0.6 + v.z * TAU) * 14.0, size.x)
            draw_circle(Vector2(x, y), radius * (0.6 + 0.6 * v.z),
                Color(1.0, 0.93, 0.8, alpha * (0.4 + 0.6 * v.z)))
