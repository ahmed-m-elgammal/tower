class_name ArtLibrary
extends RefCounted
## The one place a painted file is named. Everything about which band a floor
## wears, which plate an era shows and where the plate sits comes from
## data/art.json, so swapping art never touches layout code.

static var _cache: Dictionary = {}


## The art table comes from DataRegistry, the one place that reads data files,
## so this layer stays free of file access.
static func data() -> Dictionary:
    if Game.registry == null:
        return {}
    return Game.registry.art


static func _res(path: String) -> String:
    if path == "" or path.begins_with("res://"):
        return path
    return "res://" + path


static func _texture(path: String) -> Texture2D:
    if path == "":
        return null
    path = _res(path)
    if _cache.has(path):
        return _cache[path]
    var loaded: Resource = load(path) if ResourceLoader.exists(path) else null
    var texture: Texture2D = loaded as Texture2D
    _cache[path] = texture
    return texture


## A floor cycles through the variants of its room, so no two floors in a row
## wear the same flat. Deterministic: the same floor always looks the same.
static func band_id_for(room_id: String, floor_number: int) -> String:
    var variants: Array = (data().get("band_for_room", {}) as Dictionary).get(room_id, [])
    if variants.is_empty():
        variants = (data().get("band_for_room", {}) as Dictionary).get("empty", [])
    var files: Dictionary = data().get("band_files", {})
    # The cycle keeps its length even while a file is missing: the floor whose
    # turn it is draws the coded interior rather than repeating the floor below,
    # and the swap is a file landing, not a code change.
    var picked := str(variants[(floor_number - 1) % variants.size()])
    if not ResourceLoader.exists(_res(str(files.get(picked, "")))):
        return ""
    return picked


## The window openings of a band, in design pixels. The plate needs none of
## this, but glow is drawn into the glass, so it does.
static func glazing_rects(band_id: String) -> Array:
    var scale := float((data().get("row", {}) as Dictionary).get("band_scale", 0.5))
    var table: Dictionary = data().get("glazing", {})
    var out: Array = []
    for row in (table.get(band_id, []) as Array):
        var pixels: Dictionary = (row as Dictionary).get("pixels", {})
        out.append(Rect2(
            float(pixels.get("x", 0)) * scale, float(pixels.get("y", 0)) * scale,
            float(pixels.get("w", 0)) * scale, float(pixels.get("h", 0)) * scale))
    return out


## Where the code draws on the painted lobby: the enamel plate, the lamp over
## the gate, the arrivals board. All in design pixels from data, because a
## fraction of the screen lands in the wrong place on a real band.
static func lobby_overlay(name: String) -> Rect2:
    var scale := float((data().get("row", {}) as Dictionary).get("band_scale", 0.5))
    var entry: Dictionary = (data().get("lobby_overlays", {}) as Dictionary).get(name, {})
    var pixels: Dictionary = entry.get("pixels", {})
    return Rect2(float(pixels.get("x", 0)) * scale, float(pixels.get("y", 0)) * scale,
        float(pixels.get("w", 0)) * scale, float(pixels.get("h", 0)) * scale)


## The band is painted at twice design size; every rect in data is in band pixels.
static func band_scale() -> float:
    return float((data().get("row", {}) as Dictionary).get("band_scale", 0.5))


## The point an overlay is centred on, in design pixels.
static func lobby_anchor(name: String) -> Vector2:
    var entry: Dictionary = (data().get("lobby_overlays", {}) as Dictionary).get(name, {})
    var point: Dictionary = entry.get("anchor", {})
    return Vector2(float(point.get("x", 0)), float(point.get("y", 0))) * band_scale()


## The dot centres an overlay is laid out from, in design pixels.
static func lobby_dots(name: String) -> Array:
    var entry: Dictionary = (data().get("lobby_overlays", {}) as Dictionary).get(name, {})
    var out: Array = []
    var points: Array = entry.get("dots", entry.get("slots", []))
    for point in points:
        out.append(Vector2(float(point[0]), float(point[1])) * band_scale())
    return out


## A painted applicant, as a strip of frames. Null until that figure lands.
static func door_figure_texture(figure_id: String) -> Texture2D:
    var files: Dictionary = (data().get("door_figures", {}) as Dictionary).get("files", {})
    return _texture(str(files.get(figure_id, "")))


## Which figures have landed, in order.
static func door_figure_ids() -> Array:
    var files: Dictionary = (data().get("door_figures", {}) as Dictionary).get("files", {})
    var ids: Array = files.keys()
    ids.sort()
    return ids


## Which figure stands for a given person, until the archetype table is authored.
## Stable per tenant id, so the same household is the same figure every time.
## Which figure a household wears. The rule lives in DataRegistry so it can be
## tested without a screen; this is only the door into it.
static func door_figure_for(tenant_id: String, gender: String = "") -> String:
    return Game.registry.door_figure_for(tenant_id, gender) if Game.registry != null else ""


## The head and shoulders of a figure, for the small round badges that used to
## draw the same generic person for everybody. Same art, no faces invented.
static func door_figure_bust(figure_id: String) -> AtlasTexture:
    var tex := door_figure_texture(figure_id)
    if tex == null:
        return null
    var cfg: Dictionary = data().get("door_figures", {})
    var frame_cfg: Dictionary = cfg.get("frame", {})
    var fw := float(frame_cfg.get("w", 64))
    var fh := float(frame_cfg.get("h", 192))
    var atlas := AtlasTexture.new()
    atlas.atlas = tex
    atlas.region = Rect2(0, 0, fw, floor(fh * 0.54))
    return atlas


static func door_figure_frame(figure_id: String, frame: int) -> AtlasTexture:
    var tex := door_figure_texture(figure_id)
    if tex == null:
        return null
    var cfg: Dictionary = data().get("door_figures", {})
    var frame_cfg: Dictionary = cfg.get("frame", {})
    var fw := float(frame_cfg.get("w", 64))
    var fh := float(frame_cfg.get("h", 192))
    var count := maxi(1, int(cfg.get("frames", 4)))
    var atlas := AtlasTexture.new()
    atlas.atlas = tex
    atlas.region = Rect2(fw * float(frame % count), 0, fw, fh)
    return atlas


## Where the foot sits inside a frame, in design pixels.
static func door_figure_foot(figure_id: String, frame: int = 0) -> Vector2:
    var cfg: Dictionary = data().get("door_figures", {})
    var foot: Dictionary = cfg.get("foot", {})
    var override: Dictionary = cfg.get("feet", {}).get(figure_id, {})
    var x := float(override.get("x", foot.get("x", 0)))
    var frame_x: Array = override.get("frame_x", [])
    if not frame_x.is_empty():
        x = float(frame_x[posmod(frame, frame_x.size())])
    return Vector2(x, float(override.get("y", foot.get("y", 0)))) * band_scale()


## The size a figure is drawn at, in design pixels.
static func door_figure_size() -> Vector2:
    var frame: Dictionary = (data().get("door_figures", {}) as Dictionary).get("frame", {})
    return Vector2(float(frame.get("w", 64)), float(frame.get("h", 192))) * band_scale()


## A household's tint. Picked from the person's own id, so the same tenant is
## the same colour every time they stand at that door.
static func door_tint(tenant_id: String) -> Color:
    var tints: Array = (data().get("door_figures", {}) as Dictionary).get("tints", [])
    if tints.is_empty():
        return Color(1, 1, 1)
    var slot := absi(tenant_id.hash()) % tints.size()
    var tint: Array = tints[slot]
    return Color(float(tint[0]), float(tint[1]), float(tint[2]), 1.0)


## The painted gate of a band that has one, in design pixels, for the glow that
## says the car is standing there.
static func gate_rects(band_id: String) -> Array:
    var scale := float((data().get("row", {}) as Dictionary).get("band_scale", 0.5))
    var table: Dictionary = data().get("gates", {})
    var out: Array = []
    for row in (table.get(band_id, []) as Array):
        var pixels: Dictionary = (row as Dictionary).get("pixels", {})
        out.append(Rect2(float(pixels.get("x", 0)) * scale, float(pixels.get("y", 0)) * scale,
            float(pixels.get("w", 0)) * scale, float(pixels.get("h", 0)) * scale))
    return out


## The overlays that move. Named here with the rest of the art, so the UI never
## learns a path.
## Every cell of a strip, in order, so a placement can play the frames rather
## than sit on one of them.
static func sway_frames(kind: String, cells: int) -> Array:
    var out: Array = []
    if cells <= 1:
        return out
    for index in range(cells):
        out.append(sway_texture(kind, index, cells))
    return out


static func sway_texture(kind: String, cell: int = 0, cells: int = 1) -> Texture2D:
    var files: Dictionary = data().get("overlay_files", {})
    var base := _texture(str(files.get("sway_" + kind, "")))
    if base == null or cells <= 1:
        return base
    # A strip of frames: the cell index picks one, so two rooms never show the
    # same frame and nothing reads as a tiled pattern.
    var key := "sway_%s_%d_%d" % [kind, cell, cells]
    if _cache.has(key):
        return _cache[key] as Texture2D
    var width := float(base.get_width()) / float(cells)
    var atlas := AtlasTexture.new()
    atlas.atlas = base
    atlas.region = Rect2(float(clampi(cell, 0, cells - 1)) * width, 0.0, width, float(base.get_height()))
    _cache[key] = atlas
    return atlas


## The ground floor's band, when it lands. Until then the lobby strip draws
## itself, so the building has an entrance before it has a painting of one.
static func lobby_texture() -> Texture2D:
    var files: Dictionary = data().get("band_files", {})
    return _texture(str(files.get("lobby", "")))


static func band_texture(band_id: String) -> Texture2D:
    var files: Dictionary = data().get("band_files", {})
    return _texture(str(files.get(band_id, "")))


## The plate for a calendar year: the era's own plate, and one per era by design.
static func plate_texture(registry: DataRegistry, calendar_year: int) -> Texture2D:
    var era := registry.era_for(calendar_year)
    var key := str(int(era.get("from_calendar_year", 0)))
    var plates: Dictionary = data().get("plates", {})
    return _texture(str(plates.get(key, "")))


static func street_texture() -> Texture2D:
    return _texture(str((data().get("street", {}) as Dictionary).get("path", "")))


static func roof_texture() -> Texture2D:
    return _texture(str((data().get("roof", {}) as Dictionary).get("path", "")))


static func title_texture() -> Texture2D:
    return _texture(str((data().get("title", {}) as Dictionary).get("path", "")))


static func panel_texture() -> Texture2D:
    return _texture(str((data().get("ui", {}) as Dictionary).get("panel", {}).get("path", "")))


static func button_texture() -> Texture2D:
    return _texture(str((data().get("ui", {}) as Dictionary).get("button", {}).get("path", "")))


static func backdrop_texture(registry: DataRegistry, calendar_year: int) -> Texture2D:
    var era := registry.era_for(calendar_year)
    var key := str(int(era.get("from_calendar_year", 0)))
    var backdrops: Dictionary = data().get("backdrops", {})
    return _texture(str(backdrops.get(key, "")))


## The painted portrait for a tenant: age band from data, gender from the sim.
## A tenant without a gender (an old save) gets no portrait, and the badge draws
## the coded stand-in instead.
static func portrait_texture(tenant: Tenant) -> Texture2D:
    if tenant == null or tenant.gender == "":
        return null
    var map: Dictionary = data().get("portraits", {})
    var band := ""
    for row in (map.get("bands", []) as Array):
        var bounds: Array = row
        if tenant.age >= int(bounds[0]) and tenant.age <= int(bounds[1]):
            band = str(bounds[2])
            break
    if band == "":
        return null
    var files: Dictionary = map.get("files", {})
    return _texture(str(files.get("%s-%s" % [band, tenant.gender], "")))


## Where the plate sits inside a floor row, in design pixels, and how far a floor
## may shift it. Both come from the manifest through data/art.json.
static func plate_rect() -> Rect2:
    var placement: Dictionary = data().get("plate_placement", {})
    var row: Dictionary = data().get("row", {})
    var scale := float(row.get("band_scale", 0.5))
    var plate_size := Vector2(1929, 146)
    var size := plate_size * scale
    var origin := Vector2(float(placement.get("x", 0)), float(placement.get("y", 0))) * scale
    return Rect2(origin, size)


static func max_floor_offset() -> float:
    var placement: Dictionary = data().get("plate_placement", {})
    var row: Dictionary = data().get("row", {})
    return float(placement.get("max_offset", 0)) * float(row.get("band_scale", 0.5))


## A deterministic shift per floor so no two windows show the same slice.
static func floor_offset(floor_number: int) -> float:
    var budget := max_floor_offset()
    if budget <= 0.0:
        return 0.0
    var steps := 17
    var step := (floor_number * 7) % steps
    return -budget + (2.0 * budget) * (float(step) / float(steps - 1))
