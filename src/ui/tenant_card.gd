class_name TenantCard
extends PanelContainer
## A tenant, laid over the building like a sheet of paper from the file: a
## portrait, the facts, and what the building remembers about them.

signal closed

var _portrait: PortraitBadge
var _name: Label
var _sub: Label
var _owes: Label
var _memory: Label
var _years: Label
var _collect: Button
var _tenant: Tenant = null
var _currency: String = ""
var _shown: bool = false


func _ready() -> void:
    custom_minimum_size = Vector2(880, 0)
    add_theme_stylebox_override("panel", UITheme.paper(30, UITheme.PAPER_EDGE, true, 30))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    column.layout_direction = UIDir.layout()
    add_child(column)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 18)
    header.layout_direction = UIDir.layout()
    _portrait = PortraitBadge.new()
    _portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header.add_child(_portrait)

    var titles := VBoxContainer.new()
    titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    titles.add_theme_constant_override("separation", 0)
    titles.layout_direction = UIDir.layout()
    _name = UITheme.display_label("", UITheme.T_TITLE)
    _name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _name.horizontal_alignment = UIDir.align_start()
    _sub = UITheme.label("", UITheme.T_SMALL, UITheme.INK_SOFT)
    _years = UITheme.label("", UITheme.T_MICRO, UITheme.BRICK, UITheme.bold_for_script())
    titles.add_child(_name)
    titles.add_child(_sub)
    titles.add_child(_years)
    header.add_child(titles)

    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(72, 72)
    close.add_theme_font_size_override("font_size", 34)
    close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    close.pressed.connect(func() -> void: closed.emit())
    header.add_child(close)
    column.add_child(header)

    var rule := HSeparator.new()
    column.add_child(rule)

    var caption := UITheme.label("", UITheme.T_MICRO, UITheme.GOLD, UITheme.bold_for_script())
    caption.text = UIStrings.text(Game.registry, "ui.remember").to_upper() if Game.registry != null else ""
    caption.horizontal_alignment = UIDir.align_start()
    column.add_child(caption)
    _memory = UITheme.label("", UITheme.T_BODY, UITheme.INK)
    _memory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _memory.horizontal_alignment = UIDir.align_start()
    _memory.add_theme_stylebox_override("normal", UITheme.strip(Color(UITheme.CLAY, 0.16), 12))
    column.add_child(_memory)

    _owes = UITheme.label("", UITheme.T_SMALL, UITheme.INK, UITheme.bold_for_script())
    _owes.horizontal_alignment = UIDir.align_start()
    column.add_child(_owes)

    _collect = UITheme.gold_button(92)
    _collect.text = UIStrings.text(Game.registry, "ui.collect").to_upper() if Game.registry != null else ""
    _collect.pressed.connect(_on_collect)
    column.add_child(_collect)


func open(tenant: Tenant, floor: Floor, registry: DataRegistry, calendar_year: int) -> void:
    _tenant = tenant
    _currency = UIStrings.currency(registry)
    _portrait.setup(tenant.name, UITheme.CLAY, ArtLibrary.portrait_texture(tenant),
        ArtLibrary.door_figure_bust(registry.figure_of(tenant.id, tenant.gender, tenant.figure)),
        ArtLibrary.door_tint(tenant.id))
    _name.text = registry.name_text(tenant.name)
    _sub.text = UIStrings.text(registry, "ui.card.floor_line", {
        "job": UIStrings.job(registry, tenant.archetype_id, tenant.job), "age": tenant.age, "floor": floor.number,
    })
    var years := maxi(1, calendar_year - tenant.moved_in_year)
    _years.text = UIStrings.text(registry, "ui.lived_one" if years == 1 else "ui.lived", {"years": years})
    if tenant.rent_owed > 0:
        _owes.text = UIStrings.text(registry, "ui.rent_owed", {"amount": UIDir.money(_currency, tenant.rent_owed)})
        _owes.add_theme_color_override("font_color", UITheme.ALERT)
        _collect.visible = true
    else:
        _owes.text = UIStrings.text(registry, "ui.card.paid_up")
        _owes.add_theme_color_override("font_color", UITheme.OK)
        _collect.visible = false
    if tenant.memories.is_empty():
        _memory.text = UIStrings.text(registry, "ui.no_memories")
    else:
        var last: Dictionary = tenant.memories[tenant.memories.size() - 1]
        # The memory text is written to be read alone, and it already names its
        # year when the year matters. Appending the year again read as a stray
        # "· 1972" at the end of the line.
        _memory.text = registry.localize_saved_name(str(last.get("text", "")), tenant.name)
    _animate_in()


## Laid down, not popped: a short settle and fade, then it is still. The card
## sits in a centring container, so it scales rather than moving.
func _animate_in() -> void:
    if not is_inside_tree():
        return
    pivot_offset = size * 0.5
    modulate = Color(1, 1, 1, 0.0)
    scale = Vector2(0.97, 0.97)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "modulate", Color(1, 1, 1, 1), 0.14)
    tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Memory years arrive as JSON numbers, so 1972 can be 1972.0.
func _year(value: Variant) -> String:
    var as_float := float(str(value))
    if is_equal_approx(as_float, roundf(as_float)):
        return str(int(roundf(as_float)))
    return str(value)


func _on_collect() -> void:
    if _tenant == null:
        return
    Bus.emit_intent(&"collect_rent", {"floor": _tenant.floor_number})
