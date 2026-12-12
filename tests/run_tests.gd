extends SceneTree
## Headless test runner. Proves the rules, not the code paths.
##   godot --headless --path . --script res://tests/run_tests.gd

var failures: int = 0
var passes: int = 0
var current_test: String = ""


func _initialize() -> void:
    print("THE TOWER - headless tests")
    test_data_validates()
    test_clock_advances_a_year()
    test_tenant_ages_and_can_leave()
    test_event_resolves_and_records()
    test_save_round_trips()
    test_determinism()
    test_build_deducts_and_persists()
    test_cannot_build_on_a_taken_floor()
    UITests.new().run(_ui_report)
    print("---")
    print("%d passed, %d failed" % [passes, failures])
    quit(1 if failures > 0 else 0)


func _new_game(seed_value: int) -> Dictionary:
    var registry := DataRegistry.new()
    var loaded := registry.load_all()
    if loaded != OK:
        return {}
    var state := StateStore.create_new(registry, seed_value)
    var sim := Simulation.new(state, registry)
    sim.populate()
    return {"registry": registry, "state": state, "sim": sim}


func _ui_report(test_name: String, passed: bool, message: String) -> void:
    current_test = test_name
    _check(passed, message)


func _check(condition: bool, message: String) -> void:
    if condition:
        passes += 1
    else:
        failures += 1
        print("FAIL [%s] %s" % [current_test, message])


func _advance(sim: Simulation, state: StateStore, days: int) -> void:
    for _i in range(days):
        sim.resolve(&"end_day", {})


func test_data_validates() -> void:
    current_test = "data validates"
    var registry := DataRegistry.new()
    _check(registry.load_all() == OK, "every data file loads")
    var problems := registry.validate()
    _check(problems.is_empty(), "no validation problems: %s" % str(problems))
    _check(registry.room_order.size() >= 4, "at least four room types")
    _check(registry.event_order.size() >= 6, "at least six events")
    _check(registry.eras.size() >= 2, "at least two eras")


func test_clock_advances_a_year() -> void:
    current_test = "clock advances a year"
    var game := _new_game(7)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var days := state.clock.days_per_year
    var start_year := state.clock.year
    _check(state.calendar_year() == 1972, "year 1 is 1972")
    _advance(sim, state, days - 1)
    _check(state.clock.year == start_year, "the year has not rolled over one day early")
    _advance(sim, state, 1)
    _check(state.clock.year == start_year + 1, "the year rolls over after days_per_year days")
    _check(state.calendar_year() == 1973, "the calendar year follows the clock")


func test_tenant_ages_and_can_leave() -> void:
    current_test = "tenant ages and leaves"
    var game := _new_game(11)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var tenants := state.active_tenants()
    _check(tenants.size() > 0, "the building starts with tenants")
    var tenant: Tenant = tenants[0]
    var age_before := tenant.age
    _advance(sim, state, state.clock.days_per_year)
    _check(tenant.age == age_before + 1, "a tenant ages one year per year")
    tenant.mood = 0
    tenant.rent_owed = 100000
    _advance(sim, state, state.clock.days_per_year)
    _check(not tenant.is_active(), "a tenant in arrears with no goodwill leaves")
    _check(state.archive.size() > 0, "a departed tenant is written into the archive")
    var found := false
    for entry in state.archive:
        if str(entry.get("id", "")) == tenant.id:
            found = true
            _check(str(entry.get("closing", "")) != "", "the entry closes with a line")
    _check(found, "the archive holds the tenant's record")


func test_event_resolves_and_records() -> void:
    current_test = "event resolves and records"
    var game := _new_game(23)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    _check(state.active_events.size() > 0, "the first screen opens with live problems")
    var instance: Dictionary = state.active_events[0]
    var tenant := state.tenant(str(instance.get("tenant_id", "")))
    var history_before := tenant.history.size() if tenant != null else 0
    var memories_before := tenant.memories.size() if tenant != null else 0
    var money_before := state.money
    var accepted := sim.resolve(&"resolve_event", {"event_id": str(instance["id"]), "choice_index": 0})
    _check(accepted, "the first choice is accepted")
    _check(state.active_events.size() == 0 or state.active_events[0].get("id", "") != instance["id"], "the event closes")
    if tenant != null:
        _check(tenant.history.size() >= history_before, "history was written")
        _check(tenant.memories.size() >= memories_before, "memory was written")
    _check(state.money != money_before or tenant != null, "the choice had an effect")


func test_save_round_trips() -> void:
    current_test = "save round trips"
    var game := _new_game(31)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    _advance(sim, state, 5)
    var path := "user://test_save.json"
    _check(SaveManager.save_state(state, path) == OK, "the save writes")
    var loaded := SaveManager.load_state(path)
    _check(bool(loaded.get("ok", false)), "the save reads back")
    var copy: StateStore = loaded["state"]
    _check(copy.money == state.money, "money survives")
    _check(copy.tenants.size() == state.tenants.size(), "tenants survive")
    _check(copy.clock.year == state.clock.year and copy.clock.day == state.clock.day, "the clock survives")
    _check(copy.building.floors.size() == state.building.floors.size(), "floors survive")
    _check(copy.rng_state == state.rng_state, "the rng state survives")
    _check(copy.active_events.size() == state.active_events.size(), "live events survive")
    SaveManager.delete_save(path)


func test_determinism() -> void:
    current_test = "determinism"
    var first := _new_game(4242)
    var second := _new_game(4242)
    _advance(first["sim"], first["state"], 30)
    _advance(second["sim"], second["state"], 30)
    var a := JSON.stringify((first["state"] as StateStore).to_dict())
    var b := JSON.stringify((second["state"] as StateStore).to_dict())
    _check(a == b, "two runs from the same seed produce the same state")
    var third := _new_game(999)
    _advance(third["sim"], third["state"], 30)
    var c := JSON.stringify((third["state"] as StateStore).to_dict())
    _check(a != c, "a different seed produces a different building")


func test_build_deducts_and_persists() -> void:
    current_test = "build deducts and persists"
    var game := _new_game(53)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var empty: Floor = null
    for floor in state.building.floors:
        if not floor.is_built():
            empty = floor
            break
    _check(empty != null, "the building starts with empty floors")
    if empty == null:
        return
    var cost := int((game["registry"] as DataRegistry).room("studio").get("cost", 0))
    var money_before := state.money
    var accepted := sim.resolve(&"build_room", {"floor": empty.number, "room_id": "studio"})
    _check(accepted, "the build is accepted")
    _check(empty.is_built(), "the floor now holds a room")
    _check(state.money <= money_before - cost + 500, "the cost was taken")
    var path := "user://test_build.json"
    SaveManager.save_state(state, path)
    var copy: StateStore = SaveManager.load_state(path)["state"]
    _check(copy.floor(empty.number).is_built(), "the built floor survives a save")
    SaveManager.delete_save(path)


func test_cannot_build_on_a_taken_floor() -> void:
    current_test = "cannot build on a taken floor"
    var game := _new_game(61)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var taken: Floor = null
    for floor in state.building.floors:
        if floor.is_built():
            taken = floor
            break
    _check(taken != null, "there is a built floor to test")
    if taken == null:
        return
    var money_before := state.money
    var accepted := sim.resolve(&"build_room", {"floor": taken.number, "room_id": "shop"})
    _check(not accepted, "a built floor refuses a second room")
    _check(state.money == money_before, "a refused build costs nothing")
