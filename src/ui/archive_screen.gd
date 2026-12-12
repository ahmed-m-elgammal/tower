class_name ArchiveScreen
extends PanelContainer
## The record. Every tenant who ever lived here, oldest entries first-class:
## a name, the years, and the line that closes the entry.

signal closed

var _list: VBoxContainer
var _count: Label


func _ready() -> void:
    add_theme_stylebox_override("panel", UITheme.box(UITheme.CREAM, 0))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    add_child(column)

    var header := HBoxContainer.new()
    var title := UITheme.display_label("The archive", 44)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _count = UITheme.label("", 22, UITheme.INK_SOFT)
    var close := Button.new()
    close.text = "×"
    close.custom_minimum_size = Vector2(72, 72)
    close.add_theme_font_size_override("font_size", 34)
    close.pressed.connect(func() -> void: closed.emit())
    header.add_child(title)
    header.add_child(_count)
    header.add_child(close)
    column.add_child(header)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 10)
    scroll.add_child(_list)
    column.add_child(scroll)


func refresh(state: StateStore, registry: DataRegistry) -> void:
    for child in _list.get_children():
        child.queue_free()
    var entries: Array = []
    for tenant in state.active_tenants():
        entries.append({
            "name": tenant.name,
            "line": "%s · floor %d · since %d" % [tenant.job, tenant.floor_number, tenant.moved_in_year],
            "closing": registry.fmt("archive.still_here"),
            "note": _last_line(tenant.history),
            "open": true,
        })
    for entry in state.archive:
        entries.append({
            "name": str(entry.get("name", "")),
            "line": "%s · floor %d · %d-%d" % [
                str(entry.get("job", "")), int(entry.get("floor", 0)),
                int(entry.get("moved_in_year", 0)), int(entry.get("closed_year", 0)),
            ],
            "closing": str(entry.get("closing", "")),
            "note": _last_line(entry.get("history", [])),
            "open": false,
        })
    _count.text = "%d here · %d gone" % [state.active_tenants().size(), state.archive.size()]
    for entry in entries:
        var card := PanelContainer.new()
        card.add_theme_stylebox_override("panel", UITheme.box(UITheme.PANEL, 18, Color(UITheme.INK, 0.10), 2))
        var column := VBoxContainer.new()
        column.add_theme_constant_override("separation", 2)
        var name_label := UITheme.label(str(entry["name"]), 30, UITheme.INK, UITheme.bold())
        var line_label := UITheme.label(str(entry["line"]), 20, UITheme.INK_SOFT)
        var closing_label := UITheme.label(str(entry["closing"]), 22, UITheme.INK if not bool(entry["open"]) else UITheme.OK)
        closing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        column.add_child(name_label)
        column.add_child(line_label)
        column.add_child(closing_label)
        var note := str(entry.get("note", ""))
        if note != "":
            var note_label := UITheme.label(note, 20, UITheme.INK_SOFT)
            note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            column.add_child(note_label)
        card.add_child(column)
        _list.add_child(card)


func _last_line(history: Array) -> String:
    if history.is_empty():
        return ""
    var last: Dictionary = history[history.size() - 1]
    return "%s (%s)" % [str(last.get("text", "")), str(last.get("year", ""))]
