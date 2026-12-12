class_name TenantCard
extends PanelContainer
## A tenant, opened over the building. Never a new screen: the floor stays
## visible behind it, so the card reads as a thing on the tower.

signal closed

var _name: Label
var _sub: Label
var _owes: Label
var _memory: Label
var _years: Label
var _collect: Button
var _tenant: Tenant = null
var _currency: String = ""


func _ready() -> void:
    custom_minimum_size = Vector2(860, 0)
    add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 30, Color(UITheme.INK, 0.14), 3))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    add_child(column)

    var header := HBoxContainer.new()
    _name = UITheme.display_label("", 46)
    _name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(72, 72)
    close.add_theme_font_size_override("font_size", 34)
    close.pressed.connect(func() -> void: closed.emit())
    header.add_child(_name)
    header.add_child(close)
    column.add_child(header)

    _sub = UITheme.label("", 24, UITheme.INK_SOFT)
    _years = UITheme.label("", 20, UITheme.INK_SOFT)
    _owes = UITheme.label("", 28, UITheme.INK, UITheme.bold())
    column.add_child(_sub)
    column.add_child(_years)
    column.add_child(_owes)

    var rule := HSeparator.new()
    column.add_child(rule)

    var caption := UITheme.label("THE BUILDING REMEMBERS", 18, UITheme.GOLD, UITheme.bold())
    column.add_child(caption)
    _memory = UITheme.label("", 26, UITheme.INK)
    _memory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_memory)

    _collect = Button.new()
    _collect.text = "COLLECT ARREARS"
    _collect.custom_minimum_size = Vector2(0, 92)
    _collect.add_theme_font_size_override("font_size", 26)
    _collect.pressed.connect(_on_collect)
    column.add_child(_collect)


func open(tenant: Tenant, floor: Floor, registry: DataRegistry, calendar_year: int) -> void:
    _tenant = tenant
    _currency = str(registry.economy.get("currency", ""))
    _name.text = tenant.name
    _sub.text = "%d · %s · floor %d" % [tenant.age, tenant.job, floor.number]
    var years := maxi(1, calendar_year - tenant.moved_in_year)
    _years.text = registry.fmt("ui.lived_one" if years == 1 else "ui.lived", {"years": years})
    if tenant.rent_owed > 0:
        _owes.text = registry.fmt("ui.rent_owed", {"amount": "%s%d" % [_currency, tenant.rent_owed]})
        _owes.add_theme_color_override("font_color", UITheme.ALERT)
        _collect.visible = true
    else:
        _owes.text = "Rent paid up"
        _owes.add_theme_color_override("font_color", UITheme.OK)
        _collect.visible = false
    if tenant.memories.is_empty():
        _memory.text = registry.fmt("ui.no_memories")
    else:
        var last: Dictionary = tenant.memories[tenant.memories.size() - 1]
        _memory.text = "%s" % str(last.get("text", ""))


func _on_collect() -> void:
    if _tenant == null:
        return
    Bus.emit_intent(&"collect_rent", {"floor": _tenant.floor_number})
