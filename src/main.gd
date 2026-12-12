extends Control
## Entry point. Owns the screen; the screen itself lives in src/ui/.
## The screenshot harness at the bottom is a dev tool, not part of the game.

var screen: TowerScreen = null


func _ready() -> void:
    if Game.boot_error != "":
        _show_boot_error(Game.boot_error)
        return
    var args := OS.get_cmdline_user_args()
    # Reading direction comes from data; the flag exists for the RTL proof capture.
    if Game.registry != null:
        UIDir.set_language(str(Game.registry.economy.get("language", "en")))
    for index in range(args.size()):
        if args[index] == "--locale" and index + 1 < args.size():
            Game.set_locale(args[index + 1])
    if args.has("--rtl"):
        UIDir.force_rtl = true
    screen = TowerScreen.new()
    add_child(screen)
    screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if args.has("--shot"):
        _capture(args)


func _show_boot_error(message: String) -> void:
    var label := Label.new()
    label.text = message
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(label)


func _capture(args: PackedStringArray) -> void:
    await get_tree().process_frame
    await get_tree().process_frame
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
