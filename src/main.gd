extends Control
## Entry point. Owns the screen; the screen itself lives in src/ui/.
## The screenshot harness at the bottom is a dev tool, not part of the game.

var screen: TowerScreen = null
var title: TitleScreen = null


func _ready() -> void:
    if Game.boot_error != "":
        _show_boot_error(Game.boot_error)
        return
    var args := OS.get_cmdline_user_args()
    # Reading direction comes from data; the two flags exist for the language
    # captures, and both go through the same UIStrings path the game uses.
    if Game.registry != null:
        UIDir.set_language(str(Game.registry.economy.get("language", "en")))
    for index in range(args.size()):
        if args[index] == "--locale" and index + 1 < args.size():
            Game.set_locale(args[index + 1])
    if args.has("--ar"):
        UIDir.set_language("ar")
        _load_arabic_strings()
    elif args.has("--rtl"):
        UIDir.force_rtl = true
    # The capture harness goes straight to the building; a player meets the
    # front door first.
    if not args.has("--shot") or args.has("--title"):
        title = TitleScreen.new()
        add_child(title)
        title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        title.entered.connect(_on_title_entered)
        if args.has("--shot"):
            _capture(args)
        return
    _open_tower()
    _capture(args)


func _on_title_entered(start_new: bool) -> void:
    if start_new:
        Game.new_game(0)
    else:
        Game.reload()
    if title != null:
        title.queue_free()
        title = null
    _open_tower()


func _open_tower() -> void:
    screen = TowerScreen.new()
    add_child(screen)
    screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The Arabic mirror, loaded for the language capture. A real locale switch
## belongs to the core: it would read this file once at boot.
func _load_arabic_strings() -> void:
    var path := "res://data/strings.ar.json"
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        push_warning("THE TOWER: no Arabic strings at " + path)
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) == TYPE_DICTIONARY:
        UIStrings.apply_overrides(parsed)


func _show_boot_error(message: String) -> void:
    var label := Label.new()
    label.text = message
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(label)


func _capture(args: PackedStringArray) -> void:
    await get_tree().process_frame
    await get_tree().process_frame
    for index in range(args.size()):
        if args[index] == "--day" and index + 1 < args.size():
            Game.state.clock.day = int(args[index + 1])
            screen.refresh_now()
    for index in range(args.size()):
        if args[index] == "--rooms" and index + 1 < args.size():
            var wanted: PackedStringArray = args[index + 1].split(",")
            for slot in range(wanted.size()):
                var forced := Game.state.floor(slot + 1)
                if forced == null:
                    continue
                forced.room_id = wanted[slot]
                forced.rent = Rent.for_room(Game.registry, Game.state, forced.room_id, forced.number, forced.condition)
            screen.refresh_now()
    if args.has("--card"):
        screen.debug_open_card()
    if args.has("--event"):
        screen.debug_open_event()
    if args.has("--archive"):
        screen.debug_open_archive()
    if args.has("--gameover"):
        Game.state.game_over = true
        Game.state.game_over_reason = Game.registry.fmt("notices.failure", {
            "year": Game.state.calendar_year(), "money": Game.state.money - 4200,
        })
        Game.state.money = -4200
        screen.refresh_now()
    await get_tree().process_frame
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var out := "/tmp/shot.png"
    for index in range(args.size()):
        if args[index] == "--out" and index + 1 < args.size():
            out = args[index + 1]
    var error := image.save_png(out)
    print("SHOT %s %dx%d error=%d" % [out, image.get_width(), image.get_height(), error])
    get_tree().quit()
