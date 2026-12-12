class_name TitleScreen
extends Control
## The front door: the painted tower, its name, one line about the premise, and
## two ways in. The art is a file and the words are data, so this screen owns no
## colour or copy of its own beyond the scrim that keeps the type legible.

signal entered(start_new: bool)


## A soft wash behind the lockup. The title art gives the words a calm band at
## the top, and this keeps them readable at any sky the file may carry later.
class Scrim:
    extends Control

    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        resized.connect(queue_redraw)

    func _draw() -> void:
        # Stacked bands rather than one flat wash: a single stop reads as a seam
        # across the sky, and a generated gradient texture is one more thing to
        # be wrong at boot.
        var steps := 24
        var reach := size.y * 0.42
        for index in range(steps):
            var t := float(index) / float(steps - 1)
            var alpha := 0.40 * pow(1.0 - t, 1.7)
            draw_rect(Rect2(0, reach * float(index) / float(steps), size.x, reach / float(steps) + 1.0),
                Color(0.09, 0.06, 0.10, alpha), true)


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP

    var art := TextureRect.new()
    art.texture = ArtLibrary.title_texture()
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(art)

    var scrim := Scrim.new()
    scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(scrim)

    var lockup := VBoxContainer.new()
    lockup.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    lockup.offset_left = 56
    lockup.offset_right = -56
    lockup.offset_top = 64
    lockup.add_theme_constant_override("separation", 10)
    lockup.layout_direction = UIDir.layout()
    add_child(lockup)

    var registry := Game.registry
    var name_label := UITheme.display_label(str(ProjectSettings.get_setting("application/config/name", "")).to_upper(),
        UITheme.T_YEAR, UITheme.CREAM)
    name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lockup.add_child(name_label)

    var subtitle := UITheme.label(UIStrings.text(registry, "ui.title.subtitle"), UITheme.T_BODY, Color(UITheme.CREAM, 0.92))
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lockup.add_child(subtitle)

    var buttons := VBoxContainer.new()
    buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    buttons.offset_left = 56
    buttons.offset_right = -56
    buttons.offset_top = -260
    buttons.offset_bottom = -72
    buttons.add_theme_constant_override("separation", 16)
    buttons.alignment = BoxContainer.ALIGNMENT_END
    buttons.layout_direction = UIDir.layout()
    add_child(buttons)

    var start := UITheme.gold_button(112)
    start.text = UIStrings.text(registry, "ui.title.start").to_upper()
    start.pressed.connect(_on_start.bind(true))
    buttons.add_child(start)

    var cont := UITheme.ink_button(96)
    cont.text = UIStrings.text(registry, "ui.title.continue").to_upper()
    cont.pressed.connect(_on_start.bind(false))
    # A first-time player has nothing to continue, so the door is not shown.
    cont.visible = Game.resumed_from_save
    buttons.add_child(cont)


func _on_start(start_new: bool) -> void:
    entered.emit(start_new)
