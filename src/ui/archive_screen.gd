class_name ArchiveScreen
extends PanelContainer
## The record, not a list: a register page with a margin rule, a year gutter,
## and one line that closes each life. Closed entries stay readable forever.

signal closed

var _registry: DataRegistry
var _list: VBoxContainer
var _count: Label
var _subtitle: Label


func _ready() -> void:
    var page_style := UITheme.box(UITheme.CREAM, 0, Color(0, 0, 0, 0), 0)
    page_style.content_margin_left = 26
    page_style.content_margin_right = 26
    page_style.content_margin_top = 30
    page_style.content_margin_bottom = 26
    add_theme_stylebox_override("panel", page_style)
    layout_direction = UIDir.layout()
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    column.layout_direction = UIDir.layout()
    add_child(column)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 14)
    header.layout_direction = UIDir.layout()
    var titles := VBoxContainer.new()
    titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    titles.add_theme_constant_override("separation", 0)
    titles.layout_direction = UIDir.layout()
    var title := UITheme.display_label("", UITheme.T_TITLE)
    title.text = UIStrings.text(Game.registry, "ui.archive.title") if Game.registry != null else ""
    title.horizontal_alignment = UIDir.align_start()
    _subtitle = UITheme.label("", UITheme.T_MICRO, UITheme.INK_SOFT)
    _subtitle.text = UIStrings.text(Game.registry, "ui.archive.rule") if Game.registry != null else ""
    _subtitle.horizontal_alignment = UIDir.align_start()
    titles.add_child(title)
    titles.add_child(_subtitle)
    _count = UITheme.chip("", UITheme.T_MICRO, UITheme.CREAM, UITheme.BRICK, 12)
    _count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(72, 72)
    close.add_theme_font_size_override("font_size", 34)
    close.pressed.connect(func() -> void: closed.emit())
    header.add_child(titles)
    header.add_child(_count)
    header.add_child(close)
    column.add_child(header)

    var rule := ColorRect.new()
    rule.color = Color(UITheme.BRICK, 0.55)
    rule.custom_minimum_size = Vector2(0, 3)
    column.add_child(rule)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var page := HBoxContainer.new()
    page.add_theme_constant_override("separation", 16)
    page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    page.layout_direction = UIDir.layout()
    var margin_rule := ColorRect.new()
    margin_rule.color = Color(UITheme.GOLD, 0.45)
    margin_rule.custom_minimum_size = Vector2(4, 0)
    page.add_child(margin_rule)
    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 0)
    _list.layout_direction = UIDir.layout()
    page.add_child(_list)
    scroll.add_child(page)
    column.add_child(scroll)


func refresh(state: StateStore, registry: DataRegistry) -> void:
    _registry = registry
    for child in _list.get_children():
        child.queue_free()
    var entries: Array = []
    for tenant in state.active_tenants():
        entries.append({
            "id": tenant.id,
            "gender": tenant.gender,
            "figure": tenant.figure,
            "name": registry.name_text(tenant.name),
            "years": "%d – " % tenant.moved_in_year,
            "line": "%s · floor %d" % [UIStrings.job(registry, tenant.archetype_id, tenant.job), tenant.floor_number],
            "closing": UIStrings.text(registry, "archive.still_here"),
            "note": _last_line(tenant.history),
            "open": true,
        })
    for entry in state.archive:
        entries.append({
            "id": str(entry.get("id", "")),
            "gender": str(entry.get("gender", "")),
            "figure": str(entry.get("figure", "")),
            "name": registry.name_text(str(entry.get("name", ""))),
            "years": "%d – %d" % [int(entry.get("moved_in_year", 0)), int(entry.get("closed_year", 0))],
            "line": "%s · floor %d" % [str(entry.get("job", "")), int(entry.get("floor", 0))],
            "closing": registry.localize_saved_name(str(entry.get("closing", "")), str(entry.get("name", ""))),
            "note": _last_line(entry.get("history", [])),
            "open": false,
        })
    _count.text = UIStrings.text(registry, "ui.archive.count", {
        "here": state.active_tenants().size(), "gone": state.archive.size(),
    }).to_upper()
    for index in range(entries.size()):
        _list.add_child(_entry_row(entries[index]))
        if index < entries.size() - 1:
            var hairline := ColorRect.new()
            hairline.color = Color(UITheme.INK, 0.10)
            hairline.custom_minimum_size = Vector2(0, 2)
            _list.add_child(hairline)


func _entry_row(entry: Dictionary) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    row.layout_direction = UIDir.layout()
    var gutter := VBoxContainer.new()
    gutter.custom_minimum_size = Vector2(150, 0)
    gutter.add_theme_constant_override("separation", 4)
    gutter.layout_direction = UIDir.layout()
    var years := UITheme.number_label(str(entry["years"]), UITheme.T_MICRO, UITheme.BRICK, false)
    years.horizontal_alignment = UIDir.align_start()
    var badge := PortraitBadge.new()
    badge.custom_minimum_size = Vector2(56, 56)
    badge.setup(str(entry["name"]), UITheme.BRICK if not bool(entry["open"]) else UITheme.CLAY, null,
        ArtLibrary.door_figure_bust(_registry.figure_of(str(entry.get("id", "")), str(entry.get("gender", "")), str(entry.get("figure", "")))),
        ArtLibrary.door_tint(str(entry.get("id", ""))))
    gutter.add_child(years)
    gutter.add_child(badge)
    row.add_child(gutter)

    var body := VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 0)
    body.layout_direction = UIDir.layout()
    var name_label := UITheme.label(str(entry["name"]), 30, UITheme.INK, UITheme.bold_for_script())
    name_label.horizontal_alignment = UIDir.align_start()
    var line_label := UITheme.label(str(entry["line"]), UITheme.T_MICRO, UITheme.INK_SOFT)
    line_label.horizontal_alignment = UIDir.align_start()
    var closing_label := UITheme.label(str(entry["closing"]), UITheme.T_SMALL,
        UITheme.OK if bool(entry["open"]) else UITheme.INK)
    closing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    closing_label.horizontal_alignment = UIDir.align_start()
    body.add_child(name_label)
    body.add_child(line_label)
    body.add_child(closing_label)
    var note := str(entry.get("note", ""))
    if note != "":
        var note_label := UITheme.label(note, UITheme.T_MICRO, UITheme.INK_SOFT)
        note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        note_label.horizontal_alignment = UIDir.align_start()
        body.add_child(note_label)
    row.add_child(body)
    return row


func _last_line(history: Array) -> String:
    if history.is_empty():
        return ""
    var last: Dictionary = history[history.size() - 1]
    var year := float(str(last.get("year", "")))
    var label := str(int(roundf(year))) if is_equal_approx(year, roundf(year)) else str(year)
    return "%s (%s)" % [str(last.get("text", "")), label]
