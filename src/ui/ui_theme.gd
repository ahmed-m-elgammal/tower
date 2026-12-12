class_name UITheme
extends RefCounted
## The one source of colour, type and surface style. The GDD palette, warmed:
## dusk light, brick, paper, gold. Swapping in painted art later means changing
## these values, not the layout.

# --- GDD section 9 palette, unchanged ---------------------------------------
const CREAM := Color("#f4e9d7")
const CREAM_DEEP := Color("#e8d8bd")
const INK := Color("#2b2521")
const INK_SOFT := Color("#6b5f53")
const BRICK := Color("#b2653f")
const CLAY := Color("#d9a66c")
const TEAL := Color("#3e5f5b")
const GOLD := Color("#c08a2e")
const OLIVE := Color("#7a7a4e")
const PANEL := Color("#fbf4e7")
const ALERT := Color("#a6402f")
const OK := Color("#4e7a55")

# --- surfaces and light, added for the warm pass ----------------------------
const PAPER := Color("#fdf7ea")
const PAPER_EDGE := Color("#e7d6b8")
const PLASTER := Color("#eadcc2")
const BRICK_DARK := Color("#8d4a2c")
const BRICK_LIGHT := Color("#c98a62")
const GLASS := Color("#3a3128")
const WARM := Color("#f6c987")
const WARM_DEEP := Color("#e0975a")
const NIGHT := Color("#2b2f4d")
const WOOD := Color("#8a5a38")

const DISPLAY_FONT := "res://assets/fonts/DMSerifDisplay-Regular.ttf"
const BODY_FONT := "res://assets/fonts/Lato-Regular.ttf"
const BODY_BOLD := "res://assets/fonts/Lato-Bold.ttf"
const ARABIC_FONT := "res://assets/fonts/NotoNaskhArabic-Regular.ttf"

# --- type scale (1080 wide, nothing below 16) --------------------------------
const T_YEAR := 66
const T_MONEY := 50
const T_TITLE := 42
const T_NAME := 31
const T_RENT := 38
const T_BODY := 25
const T_SMALL := 20
const T_MICRO := 16

static var _display: Font = null
static var _body: Font = null
static var _bold: Font = null
static var _arabic: Font = null


static func display() -> Font:
    if _display == null:
        _display = load(DISPLAY_FONT)
    return _display


static func body() -> Font:
    if _body == null:
        _body = load(BODY_FONT)
    return _body


static func bold() -> Font:
    if _bold == null:
        _bold = load(BODY_BOLD)
    return _bold


## Arabic needs its own face: Lato and DM Serif carry no Arabic glyphs.
static func arabic() -> Font:
    if _arabic == null:
        if ResourceLoader.exists(ARABIC_FONT):
            _arabic = load(ARABIC_FONT)
        else:
            _arabic = body()
    return _arabic


static func body_for_script() -> Font:
    return arabic() if UIDir.is_rtl() else body()


static func bold_for_script() -> Font:
    return arabic() if UIDir.is_rtl() else bold()


static func display_for_script() -> Font:
    return arabic() if UIDir.is_rtl() else display()


static func box(fill: Color, radius: int = 22, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.set_corner_radius_all(radius)
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 16
    style.content_margin_bottom = 16
    if border_width > 0:
        style.set_border_width_all(border_width)
        style.border_color = border_color
    return style


## A sheet of paper: cream stock, soft edge, a shadow that lifts it off the tower.
static func paper(radius: int = 26, edge: Color = PAPER_EDGE, shadow: bool = true, pad: int = 26) -> StyleBoxFlat:
    var style := box(PAPER, radius, edge, 0)
    style.content_margin_left = pad
    style.content_margin_right = pad
    style.content_margin_top = pad - 6
    style.content_margin_bottom = pad - 6
    if shadow:
        style.shadow_color = Color(INK, 0.20)
        style.shadow_size = 22
        style.shadow_offset = Vector2(0, 12)
    return style


## A small paper label pinned on the wall, so text stays readable over a room.
static func strip(fill: Color = PAPER, radius: int = 10) -> StyleBoxFlat:
    var style := box(fill, radius)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 4
    style.content_margin_bottom = 4
    style.shadow_color = Color(INK, 0.14)
    style.shadow_size = 8
    style.shadow_offset = Vector2(0, 3)
    return style


static func label(text: String, size: int, color: Color = INK, font: Font = null) -> Label:
    var node := Label.new()
    node.text = text
    node.add_theme_font_size_override("font_size", size)
    node.add_theme_color_override("font_color", color)
    node.add_theme_font_override("font", font if font != null else body_for_script())
    node.text_direction = UIDir.text_direction()
    return node


static func display_label(text: String, size: int, color: Color = INK) -> Label:
    return label(text, size, color, display_for_script())


## A number, kept in the order the player expects even inside a right-to-left
## layout: digits never mirror, the currency never jumps.
static func number_label(text: String, size: int, color: Color = INK, serif: bool = true) -> Label:
    var node := label(text, size, color, display_for_script() if serif else bold_for_script())
    node.text_direction = Control.TEXT_DIRECTION_LTR
    return node


static func chip(text: String, size: int, fg: Color, bg: Color, radius: int = 14) -> Label:
    var node := label(text, size, fg, bold_for_script())
    node.add_theme_stylebox_override("normal", strip(bg, radius))
    return node


static func gold_button(height: int = 100) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(0, height)
    button.add_theme_font_size_override("font_size", 30)
    button.add_theme_font_override("font", bold_for_script())
    button.add_theme_stylebox_override("normal", box(GOLD, 20, GOLD.darkened(0.25), 2))
    button.add_theme_stylebox_override("hover", box(GOLD.lightened(0.10), 20, GOLD.darkened(0.25), 2))
    button.add_theme_stylebox_override("pressed", box(GOLD.darkened(0.18), 20, GOLD.darkened(0.35), 2))
    button.add_theme_stylebox_override("disabled", box(Color("#cfc0a3"), 20))
    button.add_theme_color_override("font_color", INK)
    button.add_theme_color_override("font_hover_color", INK)
    button.add_theme_color_override("font_pressed_color", INK)
    button.add_theme_color_override("font_disabled_color", INK_SOFT)
    return button


static func ink_button(height: int = 104) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(0, height)
    button.add_theme_font_size_override("font_size", 30)
    button.add_theme_font_override("font", bold_for_script())
    button.add_theme_stylebox_override("normal", box(INK, 22))
    button.add_theme_stylebox_override("hover", box(TEAL, 22))
    button.add_theme_stylebox_override("pressed", box(TEAL.darkened(0.2), 22))
    button.add_theme_color_override("font_color", CREAM)
    button.add_theme_color_override("font_hover_color", CREAM)
    button.add_theme_color_override("font_pressed_color", CREAM)
    return button


static func build_theme() -> Theme:
    var built := Theme.new()
    built.default_font = body_for_script()
    built.default_font_size = T_BODY

    built.set_stylebox("normal", "Button", box(PAPER, 18, Color(INK, 0.12), 2))
    built.set_stylebox("hover", "Button", box(Color("#f9efdc"), 18, Color(GOLD, 0.9), 2))
    built.set_stylebox("pressed", "Button", box(CREAM_DEEP, 18, GOLD, 2))
    built.set_stylebox("disabled", "Button", box(Color("#e6dcc9"), 18))
    built.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    built.set_color("font_color", "Button", INK)
    built.set_color("font_hover_color", "Button", INK)
    built.set_color("font_pressed_color", "Button", INK)
    built.set_font_size("font_size", "Button", 28)
    built.set_font("font", "Button", bold_for_script())

    built.set_stylebox("panel", "PanelContainer", paper())
    built.set_stylebox("separator", "HSeparator", _rule())
    built.set_constant("separation", "HSeparator", 18)
    built.set_color("font_color", "Label", INK)
    return built


static func _rule() -> StyleBoxLine:
    var line := StyleBoxLine.new()
    line.color = Color(INK, 0.12)
    line.thickness = 2
    return line
