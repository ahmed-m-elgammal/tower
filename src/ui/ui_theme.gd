class_name UITheme
extends RefCounted
## The one source of colour, type and surface style. Art direction from the
## reference sheets, reduced to flat values: warm cream paper, brick, gold.
## Swapping in painted art later means changing these values, not the layout.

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

const DISPLAY_FONT := "res://assets/fonts/DMSerifDisplay-Regular.ttf"
const BODY_FONT := "res://assets/fonts/Lato-Regular.ttf"
const BODY_BOLD := "res://assets/fonts/Lato-Bold.ttf"


static func display() -> Font:
    return load(DISPLAY_FONT)


static func body() -> Font:
    return load(BODY_FONT)


static func bold() -> Font:
    return load(BODY_BOLD)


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


static func label(text: String, size: int, color: Color = INK, font: Font = null) -> Label:
    var node := Label.new()
    node.text = text
    node.add_theme_font_size_override("font_size", size)
    node.add_theme_color_override("font_color", color)
    if font != null:
        node.add_theme_font_override("font", font)
    return node


static func display_label(text: String, size: int, color: Color = INK) -> Label:
    return label(text, size, color, display())


static func build_theme() -> Theme:
    var built := Theme.new()
    built.default_font = body()
    built.default_font_size = 26

    var button_normal := box(PANEL, 18, Color(INK, 0.12), 2)
    button_normal.content_margin_top = 20
    button_normal.content_margin_bottom = 20
    var button_hover := box(Color("#f7eedd"), 18, Color(GOLD, 0.9), 3)
    button_hover.content_margin_top = 20
    button_hover.content_margin_bottom = 20
    var button_pressed := box(CREAM_DEEP, 18, GOLD, 3)
    button_pressed.content_margin_top = 20
    button_pressed.content_margin_bottom = 20

    built.set_stylebox("normal", "Button", button_normal)
    built.set_stylebox("hover", "Button", button_hover)
    built.set_stylebox("pressed", "Button", button_pressed)
    built.set_stylebox("disabled", "Button", box(Color("#e6dcc9"), 18))
    built.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    built.set_color("font_color", "Button", INK)
    built.set_color("font_hover_color", "Button", INK)
    built.set_color("font_pressed_color", "Button", INK)
    built.set_font_size("font_size", "Button", 28)
    built.set_font("font", "Button", bold())

    built.set_stylebox("panel", "PanelContainer", box(PANEL))
    return built
