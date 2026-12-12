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
    var bench_wanted := _bench_requested(args)
    if bench_wanted:
        _start_bench()
    # A bench measures the building, not the front door: the title screen is
    # skipped so the numbers describe the screen the player actually plays.
    if (not args.has("--shot") and not bench_wanted) or args.has("--title"):
        title = TitleScreen.new()
        add_child(title)
        title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        title.entered.connect(_on_title_entered)
        if args.has("--shot"):
            _capture(args)
        return
    if bench_wanted:
        Game.new_game(0)
    _open_tower()
    # The capture harness ends the process, so it must never run on the web: a
    # bench would take one screenshot and quit before a single frame was timed.
    if args.has("--shot"):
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


## Frame timing, measured on the thing itself rather than guessed at. On the web
## build it switches on from the URL hash, so the numbers come from the deployed
## build on a real device, not from a desktop window.
var _bench: bool = false
var _bench_frames: int = 0
var _bench_total: float = 0.0
var _bench_max: float = 0.0
var _bench_label: Label


func _bench_requested(args: PackedStringArray) -> bool:
    if args.has("--bench"):
        return true
    if not OS.has_feature("web"):
        return false
    var raw: Variant = JavaScriptBridge.eval("String(window.location.hash || '')", true)
    var hash := "" if raw == null else str(raw)
    print("BENCHHASH '%s'" % hash)
    return hash.contains("bench")


func _start_bench() -> void:
    _bench = true
    _bench_label = Label.new()
    _bench_label.position = Vector2(16, 16)
    _bench_label.add_theme_font_size_override("font_size", 28)
    _bench_label.add_theme_color_override("font_color", Color("#ffffff"))
    _bench_label.add_theme_color_override("font_outline_color", Color("#000000"))
    _bench_label.add_theme_constant_override("outline_size", 6)
    add_child(_bench_label)


func _process(delta: float) -> void:
    if not _bench:
        return
    _bench_frames += 1
    _bench_total += delta
    _bench_max = maxf(_bench_max, delta)
    if _bench_frames >= 300:
        var average := _bench_total / float(_bench_frames) * 1000.0
        var worst := _bench_max * 1000.0
        var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
        var text := "bench %.1f ms avg | %.1f ms max | %.0f fps | %d draws" % [
            average, worst, 1000.0 / maxf(0.001, average), int(draws)]
        print(text)
        _bench_label.text = text
        _bench = false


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
    for index in range(args.size()):
        if args[index] == "--tween" and index + 1 < args.size():
            screen.debug_play_transition(args[index + 1])
            await get_tree().create_timer(0.26).timeout
    for index in range(args.size()):
        if args[index] == "--seed" and index + 1 < args.size():
            Game.new_game(int(args[index + 1]))
            screen.refresh_now()
    if args.has("--door"):
        # Two people waiting at the street door, for a capture of the choice.
        var door_floor := Game.state.floor(4)
        if door_floor != null:
            door_floor.room_id = "studio"
            door_floor.rent = Rent.for_room(Game.registry, Game.state, "studio", 4, door_floor.condition)
            var people := Game.sim.roll_applicants(Game.state, door_floor)
            var stored: Array = []
            for person in people:
                stored.append((person as Tenant).to_dict())
            Game.state.pending[4] = stored
        screen.refresh_now()
    for index in range(args.size()):
        if args[index] == "--admit" and index + 1 < args.size():
            var admit_floor := screen._applicant_floor()
            if admit_floor > 0:
                Bus.emit_intent(&"admit_tenant", {"floor": admit_floor, "index": int(args[index + 1])})
                screen.refresh_now()
    if args.has("--post"):
        # A letter in a household's box, for a capture of the post.
        var letter_floor := Game.state.floor(2)
        if letter_floor != null:
            letter_floor.room_id = "studio"
            letter_floor.rent = Rent.for_room(Game.registry, Game.state, "studio", 2, letter_floor.condition)
            var resident := Game.sim.factory.make_applicant(Game.state, letter_floor)
            # Use the supplied household when reproducing a copy issue.
            var name_option := args.find("--post-name")
            if name_option >= 0 and name_option + 1 < args.size():
                resident.name = args[name_option + 1]
            var previous := Game.state.tenant(letter_floor.tenant_id)
            if previous != null:
                Game.state.tenants.erase(previous.id)
            Game.sim.roster.move_in(resident, letter_floor)
            Game.state.post.append({"floor": 2, "tenant_id": resident.id, "kind": "repair",
                "opened_day": Game.sim._day_index(), "year": Game.state.calendar_year()})
            Game.sim._schedule_post_consequence(resident, Game.sim._post_kind("repair"), Game.sim._day_index())
        screen.refresh_now()
    for index in range(args.size()):
        if args[index] == "--cast" and index + 1 < args.size():
            screen.debug_show_lobby_cast(args[index + 1].split(","), args.has("--letter"))
        if args[index] == "--figures" and index + 1 < args.size():
            screen.debug_set_door_figures(args[index + 1].split(","))
    if args.has("--letter"):
        screen.debug_open_letter()
    if args.has("--rain"):
        screen.debug_set_raining(true)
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
