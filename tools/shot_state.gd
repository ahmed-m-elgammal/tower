extends SceneTree
## Dev tool, not game code: writes one fixed save so before/after screenshots
## compare like for like. Never runs in a shipped build.
##   godot --headless --path . --script res://tools/shot_state.gd -- --seed 2026 --year 1972 --days 3 --build workshop

const SAVE := "user://tower_save.json"


func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    var seed_value := _int_arg(args, "--seed", 2026)
    var year := _int_arg(args, "--year", 1972)
    var days := _int_arg(args, "--days", 3)
    var build_room := _str_arg(args, "--build", "")

    var registry := DataRegistry.new()
    if registry.load_all() != OK:
        print("SHOT-STATE: data failed to load")
        quit(1)
        return
    var state := StateStore.create_new(registry, seed_value)
    var sim := Simulation.new(state, registry)
    sim.populate()

    if build_room != "":
        for floor in state.building.floors:
            if not floor.is_built():
                sim.resolve(&"build_room", {"floor": floor.number, "room_id": build_room})
                break

    var start_year := int(registry.economy.get("start_calendar_year", 1972))
    state.clock.year = maxi(1, year - start_year + 1)
    for _i in range(days):
        sim.resolve(&"end_day", {})

    if args.has("--bankrupt"):
        var failure: Dictionary = registry.economy.get("failure", {})
        state.money = int(failure.get("debt_limit", -1500)) - 3000
        state.years_in_debt = maxi(0, int(failure.get("years_in_debt", 2)) - 1)
        for _i in range(int(registry.economy.get("days_per_year", 12))):
            if state.game_over:
                break
            sim.resolve(&"end_day", {})

    SaveManager.save_state(state, SAVE)

    print("SHOT-STATE over=%s seed=%d year=%d day=%d money=%d let=%d/%d events=%d archive=%d" % [
        str(state.game_over),
        seed_value, state.calendar_year(), state.clock.day, state.money,
        state.building.let_floors().size(), state.building.floors.size(),
        state.active_events.size(), state.archive.size(),
    ])
    for floor in state.building.floors:
        var tenant := state.tenant(floor.tenant_id)
        print("  floor %2d  %-9s %-20s rent=%d mood=%s" % [
            floor.number, floor.room_id if floor.is_built() else "-",
            tenant.name if tenant != null else "-", floor.rent,
            str(tenant.mood) if tenant != null else "-",
        ])
    quit(0)


func _int_arg(args: PackedStringArray, name: String, fallback: int) -> int:
    var value := _str_arg(args, name, "")
    return int(value) if value != "" else fallback


func _str_arg(args: PackedStringArray, name: String, fallback: String) -> String:
    for index in range(args.size()):
        if args[index] == name and index + 1 < args.size():
            return args[index + 1]
    return fallback
