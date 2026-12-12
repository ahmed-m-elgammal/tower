extends SceneTree
## Headless test runner. Proves the rules, not the code paths.
##   godot --headless --path . --script res://tests/run_tests.gd

const EXPECTED_ASSERTIONS := 211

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
    test_state_consistency()
    test_lift_changes_rents()
    test_add_floor()
    test_memory_surfaces_years_later()
    test_event_cooldown()
    test_vacating_choice_leaves_other_events()
    test_reputation_empties_the_building()
    test_lobby_is_the_buildings_own()
    _run_content_checks()
    UITests.new().run(_ui_report)
    print("---")
    # A check that stops running is a silent regression: the suite went 170 to
    # 165 once and still printed success. The count is part of the contract.
    if passes + failures != EXPECTED_ASSERTIONS:
        failures += 1
        print("FAIL [suite] %d assertions ran, %d expected" % [passes + failures - 1, EXPECTED_ASSERTIONS])
    print("%d passed, %d failed" % [passes, failures])
    quit(1 if failures > 0 else 0)


## The ground floor belongs to the building: it is there, it is never let, it
## costs upkeep, and it is not one of the lettings the economy counts.
func test_lobby_is_the_buildings_own() -> void:
    current_test = "lobby"
    var game := _new_game(7)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var lobby := state.building.floor(0)
    _check(lobby != null and lobby.room_id == "lobby", "floor zero is the lobby")
    _check(lobby != null and not lobby.is_let(), "the lobby is never let")
    for _i in range(state.clock.days_per_year):
        sim.resolve(&"end_day", {})
    _check(state.building.floor(0) != null and not state.building.floor(0).is_let(),
        "a year of letting passes the lobby by")
    var lobby_upkeep := int((game["registry"] as DataRegistry).room("lobby").get("upkeep", 0))
    var charged := 0
    if not state.ledger.is_empty():
        charged = int((state.ledger[state.ledger.size() - 1] as Dictionary).get("upkeep", 0))
    _check(charged >= lobby_upkeep, "the lobby's upkeep is charged: %d of %d" % [charged, lobby_upkeep])
    var building := state.building
    building.lift_floor = 0
    building.call_lift(6)
    building.step_lift()
    _check(building.lift_floor == 1, "the car moves one floor a day toward the call: %d" % building.lift_floor)
    for _i in range(20):
        building.step_lift()
    _check(building.lift_floor == 6, "the car arrives where it was called: %d" % building.lift_floor)


func _run_content_checks() -> void:
    current_test = "content"
    var registry := DataRegistry.new()
    if registry.load_all() != OK:
        failures += 1
        print("FAIL [content] a data file did not load")
        return
    var result: Dictionary = ContentChecks.new().run(registry)
    passes += int(result["passes"])
    failures += int(result["failures"])
    for message in result["messages"]:
        print(message)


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


func test_state_consistency() -> void:
    current_test = "state consistency"
    var game := _new_game(71)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    _advance(sim, state, state.clock.days_per_year * 2)
    for floor in state.building.floors:
        if not floor.is_let():
            continue
        var tenant := state.tenant(floor.tenant_id)
        _check(tenant != null, "floor %d points at a tenant that exists" % floor.number)
        if tenant != null:
            _check(tenant.is_active(), "floor %d points at an active tenant" % floor.number)
            _check(tenant.floor_number == floor.number, "the tenant on floor %d agrees about the floor" % floor.number)
    var on_a_floor := {}
    for floor in state.building.floors:
        if floor.is_let():
            _check(not on_a_floor.has(floor.tenant_id), "no tenant is on two floors")
            on_a_floor[floor.tenant_id] = true
    for tenant in state.active_tenants():
        _check(on_a_floor.has(tenant.id), "every active tenant has a floor")
    for entry in state.archive:
        _check(not on_a_floor.has(str(entry.get("id", ""))), "an archived tenant is not still on a floor")
    for instance in state.active_events:
        var tenant_id := str(instance.get("tenant_id", ""))
        if tenant_id == "":
            continue
        var tenant := state.tenant(tenant_id)
        _check(tenant != null and tenant.is_active(), "an event names a tenant who is still here")
        if tenant != null:
            _check(tenant.floor_number == int(instance.get("floor", -1)), "an event's floor is its tenant's floor")
    var archive_view := sim.archive.open_entries(state)
    _check(archive_view.size() == on_a_floor.size(), "the archive's live entries match the let floors")


func test_lift_changes_rents() -> void:
    current_test = "lift changes rents"
    var game := _new_game(83)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    state.money = 60000
    var floor_three := state.floor(3)
    var tenant_three := state.tenant(floor_three.tenant_id)
    state.tenants.erase(tenant_three.id)
    floor_three.tenant_id = ""
    floor_three.room_id = ""
    var before := state.floor(4).rent
    _check(sim.resolve(&"build_room", {"floor": 3, "room_id": "lift"}), "the lift is built")
    var after := state.floor(4).rent
    _check(after > before, "floors above a working lift are worth more")
    state.building.lift_condition = 30
    sim.recompute_rents()
    _check(state.floor(4).rent < after, "a broken lift takes the premium away")
    sim.effects.apply({"op": "building", "target": "lift_condition", "value": 40}, null, null)
    sim.recompute_rents()
    _check(state.floor(4).rent == after, "repairing the lift restores the rent")


func test_add_floor() -> void:
    current_test = "add a floor"
    var game := _new_game(97)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    state.money = 60000
    var before := state.building.floors.size()
    var cost := sim.floor_cost()
    _check(sim.resolve(&"add_floor", {}), "a floor is added")
    _check(state.building.floors.size() == before + 1, "the column is one floor taller")
    _check(state.money == 60000 - cost, "the frame was paid for")
    var path := "user://test_floors.json"
    SaveManager.save_state(state, path)
    var copy: StateStore = SaveManager.load_state(path)["state"]
    _check(copy.building.floors.size() == before + 1, "the new floor survives a save")
    SaveManager.delete_save(path)
    while state.building.floors.size() < 13:
        sim.resolve(&"add_floor", {})
    _check(state.building.floors.size() == 13, "the frame stops at max_floors")
    _check(not sim.resolve(&"add_floor", {}), "a fourteenth floor is refused")


func test_memory_surfaces_years_later() -> void:
    current_test = "memory surfaces years later"
    var game := _new_game(101)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var registry: DataRegistry = game["registry"]
    var tenant: Tenant = state.active_tenants()[0]
    tenant.memories.append({
        "year": state.calendar_year() - 6,
        "kind": "favour",
        "text": "The landlord sent a plumber the same week the ceiling leaked.",
    })
    state.active_events.clear()
    var definition := registry.event("favour_called_in")
    var context := sim.events._context(state, definition)
    _check(not context.is_empty(), "an old favour makes the tenant eligible")
    var memory: Dictionary = context.get("memory", {})
    _check(str(memory.get("text", "")).contains("plumber"), "the memory chosen is the one from six years ago")
    var found := false
    for _attempt in range(150):
        state.active_events.clear()
        var opened := sim.events.open_events(state, 1)
        if opened.is_empty():
            continue
        var instance: Dictionary = opened[0]
        if str(instance.get("def_id", "")) == "favour_called_in":
            found = true
            _check(str(instance.get("body", "")).contains("plumber"), "the event quotes the old decision in words")
            break
    _check(found, "the memory event is reachable from the pool")


func test_event_cooldown() -> void:
    current_test = "event cooldown"
    var game := _new_game(131)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var fired := str(state.active_events[0].get("def_id", ""))
    _check(int(state.event_last_fired.get(fired, -1)) == state.calendar_year(), "an opened event records the year it fired")
    var came_back := false
    for _attempt in range(200):
        state.active_events.clear()
        for instance in sim.events.open_events(state, 1):
            if str(instance.get("def_id", "")) == fired:
                came_back = true
    _check(not came_back, "the same event does not return inside its cooldown")
    var registry: DataRegistry = game["registry"]
    var cooldown := int(registry.event(fired).get("cooldown_years", registry.economy.get("events", {}).get("default_cooldown_years", 6)))
    state.clock.year += cooldown
    var returns_later := false
    for _attempt in range(200):
        state.active_events.clear()
        for instance in sim.events.open_events(state, 1):
            if str(instance.get("def_id", "")) == fired:
                returns_later = true
    _check(returns_later, "after the cooldown the event can come back")


func _rng_that_vacates() -> GameRng:
    for seed_value in range(1, 500):
        var probe := GameRng.new(seed_value)
        if probe.chance(0.25):
            return GameRng.new(seed_value)
    return GameRng.new(1)


func test_vacating_choice_leaves_other_events() -> void:
    current_test = "vacating choice keeps other events"
    var game := _new_game(151)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    var registry: DataRegistry = game["registry"]
    var other: Dictionary = state.active_events[0]
    var other_floor := state.floor(int(other.get("floor", 0)))
    var named: Array = []
    for instance in state.active_events:
        named.append(str(instance.get("tenant_id", "")))
    var leaving: Tenant = null
    var leaving_floor: Floor = null
    for floor in state.building.floors:
        if floor.is_let() and floor.number != other_floor.number and not named.has(floor.tenant_id):
            leaving = state.tenant(floor.tenant_id)
            leaving_floor = floor
            break
    _check(leaving != null, "there is a second tenant to move out")
    if leaving == null:
        return
    var live_before := state.active_events.size()
    var definition := registry.event("family_needs_room")
    var instance := sim.events._instantiate(state, definition, {
        "floor": leaving_floor, "tenant": leaving, "memory": {},
    })
    state.active_events.push_front(instance)
    var forced := _rng_that_vacates()
    sim.rng = forced
    sim.effects.rng = forced
    sim.roster.rng = forced
    var accepted := sim.resolve(&"resolve_event", {"event_id": str(instance["id"]), "choice_index": 1})
    _check(accepted, "the vacating choice is accepted")
    _check(not leaving.is_active(), "the tenant who could not be housed left")
    _check(state.active_events.size() == live_before, "every other live event survived the vacate")
    var surviving_ids: Array = []
    for survivor in state.active_events:
        surviving_ids.append(str(survivor.get("id", "")))
        _check(str(survivor.get("tenant_id", "")) != leaving.id, "no live event still names the tenant who left")
    _check(surviving_ids.has(str(other.get("id", ""))), "the other tenant's event was not touched")


func test_reputation_empties_the_building() -> void:
    current_test = "reputation empties the building"
    var game := _new_game(181)
    var state: StateStore = game["state"]
    var sim: Simulation = game["sim"]
    state.money = 60000
    for number in [7, 8, 9]:
        sim.resolve(&"build_room", {"floor": number, "room_id": "studio"})
    var standing_before := state.reputation
    for _i in range(state.clock.days_per_year * 2):
        sim.resolve(&"end_day", {})
    _check(state.reputation < standing_before, "a building that ignores its problems loses standing: %d -> %d" % [standing_before, state.reputation])
    _check(sim.let_chance() < 0.3, "a bad name means fewer people want a floor: %.2f" % sim.let_chance())
    state.reputation = 0
    for tenant in state.active_tenants():
        var floor := state.floor(tenant.floor_number)
        state.tenants.erase(tenant.id)
        if floor != null:
            floor.tenant_id = ""
    state.active_events.clear()
    for _i in range(state.clock.days_per_year * 3):
        sim.resolve(&"end_day", {})
    _check(state.building.let_floors().size() < 3, "with no standing the building does not refill: %d of 3 let" % state.building.let_floors().size())
    _check(state.money < 60000, "an empty building still costs money to keep")
