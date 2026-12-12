class_name ContentChecks
extends RefCounted
## Content checks for data/ only, called by tests/run_tests.gd so there is one
## command and one tally for the whole suite.
##
## Proves: every event is well formed, nothing is unreachable, no placeholder is
## unfilled, the pool has enough breadth per era, and a decade of play does not
## lean on the same handful of events.

var failures: int = 0
var passes: int = 0
var current_test: String = ""
var messages: Array = []

const PLACEHOLDERS: Array[String] = ["{name}", "{floor}", "{year}", "{memory}", "{memory_year}"]
const MEMORY_KINDS: Array[String] = [
    "favour", "grudge", "loss", "promise", "shame", "pride", "family", "work", "neighbour",
]
## Kinds the tenant factory writes itself, so a callback can be aimed at them too.
const ENGINE_MEMORY_KINDS: Array[String] = ["move_in", "return"]


func run(registry: DataRegistry) -> Dictionary:
    passes = 0
    failures = 0
    messages = []
    test_validates(registry)
    test_ids_are_unique(registry)
    test_events_are_well_formed(registry)
    test_placeholders(registry)
    test_era_breadth(registry)
    test_archetypes_and_names(registry)
    test_arabic_strings(registry)
    test_every_event_is_reachable(registry)
    test_decade_soak(registry)
    test_lift_reachability(registry)
    return {"passes": passes, "failures": failures, "messages": messages}


func _check(condition: bool, message: String) -> void:
    if condition:
        passes += 1
    else:
        failures += 1
        messages.append("FAIL [%s] %s" % [current_test, message])


func test_validates(registry: DataRegistry) -> void:
    current_test = "data validates"
    var problems := registry.validate()
    _check(problems.is_empty(), "no validation problems: %s" % str(problems))


func test_ids_are_unique(registry: DataRegistry) -> void:
    current_test = "ids are unique"
    _check(registry.event_order.size() == registry.events.size(), "event ids are unique")
    _check(registry.archetype_order.size() == registry.archetypes.size(), "archetype ids are unique")
    _check(registry.room_order.size() == registry.rooms.size(), "room ids are unique")
    var years: Array = []
    for era in registry.eras:
        years.append(int(era.get("from_calendar_year", 0)))
    var unique := {}
    for year in years:
        unique[year] = true
    _check(unique.size() == years.size(), "era start years are unique")
    var start := int(registry.economy.get("start_calendar_year", 0))
    _check(years.has(start), "an era starts in the game's first year")


func test_events_are_well_formed(registry: DataRegistry) -> void:
    current_test = "events are well formed"
    var bad_choices := 0
    var bad_text := 0
    var bad_kind := 0
    var bad_cost := 0
    var bad_requires := 0
    var no_memory := 0
    for event_id in registry.event_order:
        var event: Dictionary = registry.events[event_id]
        var choices: Array = event.get("choices", [])
        if choices.size() < 2:
            bad_choices += 1
        if str(event.get("title", "")).strip_edges() == "":
            bad_text += 1
        if str(event.get("body", "")).strip_edges() == "":
            bad_text += 1
        if int(event.get("weight", 0)) < 1:
            bad_cost += 1
        var remembers := false
        for choice in choices:
            if str(choice.get("label", "")).strip_edges() == "":
                bad_text += 1
            if str(choice.get("outcome", "")).strip_edges() == "":
                bad_text += 1
            if int(choice.get("cost", 0)) < 0:
                bad_cost += 1
            for effect in choice.get("effects", []):
                var op := str(effect.get("op", ""))
                if op == "memory":
                    remembers = true
                    if str(effect.get("text", "")).strip_edges() == "":
                        bad_text += 1
                    if not MEMORY_KINDS.has(str(effect.get("kind", ""))):
                        bad_kind += 1
                if op == "history" and str(effect.get("text", "")).strip_edges() == "":
                    bad_text += 1
                if op == "notice" and str(effect.get("text", "")).strip_edges() == "":
                    bad_text += 1
                if op == "building" and not ["lift_condition", "roof_condition"].has(str(effect.get("target", ""))):
                    bad_requires += 1
                if op == "relation" and not ["upstairs", "downstairs", "neighbour"].has(str(effect.get("other", ""))):
                    bad_requires += 1
        if not remembers and bool(requires_of(event).get("tenant", false)):
            no_memory += 1
        var requires: Dictionary = event.get("requires", {})
        if bool(requires.get("tenant", false)) and bool(requires.get("vacancy", false)):
            bad_requires += 1
        if int(requires.get("min_floor", 1)) > int(requires.get("max_floor", 99)):
            bad_requires += 1
        if int(requires.get("min_calendar_year", 0)) > int(requires.get("max_calendar_year", 9999)):
            bad_requires += 1
        for kind in requires.get("memory_kind", []):
            if not MEMORY_KINDS.has(str(kind)) and not ENGINE_MEMORY_KINDS.has(str(kind)):
                bad_requires += 1
        if requires.has("memory_kind"):
            if int(requires.get("memory_min_age", 0)) < 2:
                bad_requires += 1
            if not str(event.get("body", "")).contains("{memory}"):
                bad_requires += 1
        if requires.has("has_system") and not _system_exists(registry, str(requires.get("has_system", ""))):
            bad_requires += 1
        var cooldown := int(event.get("cooldown_years", -1))
        if cooldown < 1 or cooldown > 60:
            bad_requires += 1
    _check(bad_choices == 0, "every event has at least two choices")
    _check(bad_text == 0, "every event, choice, outcome, memory and history line has text")
    _check(bad_kind == 0, "every memory uses a known kind")
    _check(bad_cost == 0, "weights are positive and costs are not negative")
    _check(bad_requires == 0, "requires, effect targets and cooldowns are coherent")
    _check(no_memory == 0, "every event with a tenant leaves a memory: %d without one" % no_memory)


func _system_exists(registry: DataRegistry, p_system: String) -> bool:
    for room_id in registry.room_order:
        if str(registry.room(room_id).get("system", "")) == p_system:
            return true
    return false


func test_placeholders(registry: DataRegistry) -> void:
    current_test = "placeholders are fillable"
    var unknown := 0
    var name_without_tenant := 0
    for event_id in registry.event_order:
        var event: Dictionary = registry.events[event_id]
        var requires: Dictionary = event.get("requires", {})
        var texts: Array = [str(event.get("body", ""))]
        for choice in event.get("choices", []):
            texts.append(str(choice.get("outcome", "")))
        for text in texts:
            for token in _tokens(str(text)):
                if not PLACEHOLDERS.has(token):
                    unknown += 1
        if not bool(requires.get("tenant", false)):
            for text in texts:
                if str(text).contains("{name}"):
                    name_without_tenant += 1
    _check(unknown == 0, "no event text uses an unknown placeholder")
    _check(name_without_tenant == 0, "no event without a tenant refers to {name}")


func _tokens(text: String) -> Array:
    var out: Array = []
    var index := text.find("{")
    while index >= 0:
        var close := text.find("}", index)
        if close < 0:
            break
        out.append(text.substr(index, close - index + 1))
        index = text.find("{", close)
    return out


func test_era_breadth(registry: DataRegistry) -> void:
    current_test = "every era has breadth"
    for era in registry.eras:
        var year := int(era.get("from_calendar_year", 0))
        var available := 0
        for event_id in registry.event_order:
            var requires: Dictionary = registry.events[event_id].get("requires", {})
            if year < int(requires.get("min_calendar_year", 0)):
                continue
            if year > int(requires.get("max_calendar_year", 9999)):
                continue
            available += 1
        _check(available >= 40, "era %d can draw on %d events" % [year, available])


func test_archetypes_and_names(registry: DataRegistry) -> void:
    current_test = "people can be generated"
    var home_pool := 0
    var trade_pool := 0
    for archetype_id in registry.archetype_order:
        var tags: Array = registry.archetypes[archetype_id].get("tags", [])
        if tags.has("home"):
            home_pool += 1
        if tags.has("trade"):
            trade_pool += 1
    _check(home_pool >= 12, "at least twelve archetypes fit a flat: %d" % home_pool)
    _check(trade_pool >= 6, "at least six archetypes fit a shop or workshop: %d" % trade_pool)
    var males: Array = registry.names.get("first_male", [])
    var females: Array = registry.names.get("first_female", [])
    var families: Array = registry.names.get("family", [])
    _check(males.size() >= 40, "at least forty male first names: %d" % males.size())
    _check(females.size() >= 40, "at least forty female first names: %d" % females.size())
    _check(families.size() >= 50, "at least fifty family names: %d" % families.size())
    var combos := (males.size() + females.size()) * families.size()
    _check(combos >= 4000, "name space is large enough to avoid repeats: %d" % combos)


func requires_of(event: Dictionary) -> Dictionary:
    return event.get("requires", {})


## The Arabic mirror must carry every key the English has, with the same
## placeholders, or the Arabic build shows blank labels.
func test_arabic_strings(registry: DataRegistry) -> void:
    current_test = "arabic strings mirror the english"
    var path := "res://data/strings.ar.json"
    if not FileAccess.file_exists(path):
        _check(false, "strings.ar.json is present")
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    _check(parsed != null, "strings.ar.json parses")
    if parsed == null:
        return
    var arabic: Dictionary = parsed
    var missing: Array = []
    var bad_tokens: Array = []
    _compare_strings(registry.strings, arabic, "", missing, bad_tokens)
    _check(missing.is_empty(), "every string key has an Arabic line: %s" % str(missing))
    _check(bad_tokens.is_empty(), "every placeholder survives translation: %s" % str(bad_tokens))
    _check(arabic.has("_meta"), "strings.ar.json carries its right-to-left notes")


## Walks both trees together, however deep the blocks go, so a nested block such as
## ui.row or ui.event is compared key by key and placeholder by placeholder.
func _compare_strings(english: Dictionary, arabic: Dictionary, prefix: String, missing: Array, bad_tokens: Array) -> void:
    for key in english.keys():
        if str(key) == "_meta":
            continue
        var path := str(key) if prefix == "" else prefix + "." + str(key)
        var english_value: Variant = english[key]
        if typeof(english_value) == TYPE_DICTIONARY:
            if typeof(arabic.get(key)) != TYPE_DICTIONARY:
                missing.append(path)
                continue
            _compare_strings(english_value, arabic[key], path, missing, bad_tokens)
            continue
        if not arabic.has(key):
            missing.append(path)
            continue
        var arabic_tokens := _tokens(str(arabic[key]))
        for token in _tokens(str(english_value)):
            if not arabic_tokens.has(token):
                bad_tokens.append(path + " is missing " + str(token))


## Structural reachability: with a full building and long standing tenants, every
## event must be selectable in at least one year of the sixty. This proves the
## requirements can be met at all, without depending on the luck of a soak.
func test_every_event_is_reachable(registry: DataRegistry) -> void:
    current_test = "every event is reachable"
    var full := _synthetic_building(registry, true)
    var with_vacancy := _synthetic_building(registry, false)
    var engine := EventEngine.new(registry, GameRng.new(1, -1))
    var unreachable: Array = []
    for event_id in registry.event_order:
        var definition: Dictionary = registry.events[event_id]
        var found := false
        for year in range(int(registry.economy.get("start_calendar_year", 1972)), 2033):
            for state in [full, with_vacancy]:
                (state as StateStore).clock.year = year - int(registry.economy.get("start_calendar_year", 1972)) + 1
                if not engine._context(state as StateStore, definition).is_empty():
                    found = true
                    break
            if found:
                break
        if not found:
            unreachable.append(event_id)
    _check(unreachable.is_empty(), "every event can be selected in some year: %s" % str(unreachable))


## A building that satisfies almost any requirement: every floor built and let,
## tenants who have been here forty years. With `p_all_let` false, two floors are
## left empty so vacancy events can be reached too.
func _synthetic_building(registry: DataRegistry, p_all_let: bool) -> StateStore:
    var state := StateStore.create_new(registry, 1)
    var let_rooms: Array = []
    for room_id in registry.room_order:
        if bool(registry.room(room_id).get("let", false)):
            let_rooms.append(room_id)
    var max_floors := int((registry.economy.get("building", {}) as Dictionary).get("max_floors", 13))
    for number in range(1, max_floors + 1):
        var floor := state.building.floor(number)
        if floor == null:
            floor = state.building.add_floor(number)
        var keep_empty := (not p_all_let) and (number == 2 or number == max_floors)
        if keep_empty:
            floor.room_id = "studio"
            floor.rent = 300
            floor.condition = 100
            floor.tenant_id = ""
            continue
        if number == 1:
            # A working lift at street level, so the system events are reachable.
            floor.room_id = "lift"
            floor.rent = 0
            floor.condition = 100
            floor.tenant_id = ""
            continue
        floor.room_id = str(let_rooms[number % let_rooms.size()])
        floor.rent = 300
        floor.condition = 100
        var tenant := Tenant.new()
        tenant.id = "t%d" % number
        tenant.name = "Test Tenant"
        tenant.age = 40
        tenant.floor_number = number
        tenant.moved_in_year = 1972 - 40
        for kind in MEMORY_KINDS:
            tenant.remember(1972 - 20, str(kind), "Something from twenty years ago.")
        for kind in ENGINE_MEMORY_KINDS:
            tenant.remember(1972 - 20, str(kind), "Something from twenty years ago.")
        state.tenants[tenant.id] = tenant
        floor.tenant_id = tenant.id
    return state


## Plays the way a player would: resolve what is live, close the day. Runs the
## whole sixty years so every era is exercised, and reports how much a single
## decade repeats itself.
## The four lift events are gated on the building having a lift. Nothing in a
## soak that makes no build choices can reach them, so this plays the way a
## player does: build the shaft, keep the floors let, and let the years run.
## It also proves no event repeats faster than its own cooldown allows.
func test_lift_reachability(registry: DataRegistry) -> void:
    current_test = "the lift, and how often a problem comes back"
    var lift_ids: Array[String] = ["lift_failing", "second_lift_petition", "the_lift_quote", "the_lift_contract"]
    var fired := {}
    for id in lift_ids:
        fired[id] = 0
    var too_soon: Array = []
    var last_year := {}
    var days_per_year := int(registry.economy.get("days_per_year", 12))
    var default_cooldown := int((registry.economy.get("events", {}) as Dictionary).get("default_cooldown_years", 6))
    for seed_value in [7, 23, 4242, 11, 99]:
        var state := StateStore.create_new(registry, seed_value)
        var sim := Simulation.new(state, registry)
        sim.populate()
        last_year = {}
        sim.resolve(&"build_room", {"floor": 9, "room_id": "lift"})
        sim.resolve(&"build_room", {"floor": 7, "room_id": "studio"})
        for day in range(60 * days_per_year):
            var live: Array = state.active_events.duplicate()
            for instance in live:
                var instance_id := str(instance.get("id", ""))
                var def_id := str(instance.get("def_id", ""))
                if fired.has(def_id):
                    fired[def_id] = int(fired[def_id]) + 1
                var year := state.calendar_year()
                var cooldown := int(registry.event(def_id).get("cooldown_years", default_cooldown))
                if cooldown > 0 and last_year.has(def_id):
                    var gap := year - int(last_year[def_id])
                    if gap < cooldown and too_soon.size() < 4:
                        too_soon.append("%s after %d years, cooldown %d" % [def_id, gap, cooldown])
                last_year[def_id] = year
                var options: Array = instance.get("options", [])
                var pick := (day + instance_id.length()) % maxi(1, options.size())
                if not sim.resolve(&"resolve_event", {"event_id": instance_id, "choice_index": pick}):
                    var kept: Array = []
                    for other in state.active_events:
                        if str(other.get("id", "")) != instance_id:
                            kept.append(other)
                    state.active_events = kept
            sim.resolve(&"end_day", {})
            state.reputation = 50
            for floor in state.building.floors:
                if not floor.is_let() and floor.is_built():
                    var applicant := sim.factory.make_applicant(state, floor)
                    if applicant != null:
                        sim.roster.move_in(applicant, floor)
            for number in state.pending.keys():
                var waiting: Array = state.pending.get(number, [])
                if not waiting.is_empty():
                    sim.resolve(&"admit_tenant", {"floor": int(number), "index": 0})
    print("  lift events in five sixty-year runs with a shaft built: %s" % str(fired))
    var unreached: Array = []
    for id in lift_ids:
        if int(fired[id]) == 0:
            unreached.append(id)
    _check(unreached.is_empty(), "every lift event is reachable once the shaft is built: %s" % str(unreached))
    _check(too_soon.is_empty(), "no event comes back before its cooldown is up: %s" % str(too_soon))


func test_decade_soak(registry: DataRegistry) -> void:
    current_test = "sixty years of play"
    var seen := {}
    var opened := 0
    var seeds: Array[int] = [7, 23, 4242]
    var years := 60
    var days_per_year := int(registry.economy.get("days_per_year", 12))
    var decade_distinct: Array = []
    var decade_opened: Array = []
    for seed_value in seeds:
        var state := StateStore.create_new(registry, seed_value)
        var sim := Simulation.new(state, registry)
        sim.populate()
        var decade_seen := {}
        var decade_count := 0
        var counted := {}
        for day in range(years * days_per_year):
            var live: Array = state.active_events.duplicate()
            for instance in live:
                var instance_id := str(instance.get("id", ""))
                if not counted.has(instance_id):
                    counted[instance_id] = true
                    opened += 1
                    decade_count += 1
                    var def_id := str(instance.get("def_id", ""))
                    seen[def_id] = int(seen.get(def_id, 0)) + 1
                    decade_seen[def_id] = true
                var options: Array = instance.get("options", [])
                var pick := int(seed_value + opened) % maxi(1, options.size())
                if not sim.resolve(&"resolve_event", {"event_id": instance_id, "choice_index": pick}):
                    var kept: Array = []
                    for other in state.active_events:
                        if str(other.get("id", "")) != instance_id:
                            kept.append(other)
                    state.active_events = kept
            sim.resolve(&"end_day", {})
            state.reputation = 50
            for floor in state.building.floors:
                if not floor.is_let() and floor.is_built():
                    var applicant := sim.factory.make_applicant(state, floor)
                    if applicant != null:
                        sim.roster.move_in(applicant, floor)
            if (day + 1) % (days_per_year * 10) == 0:
                decade_distinct.append(decade_seen.size())
                decade_opened.append(decade_count)
                decade_seen = {}
                decade_count = 0
    print("  soak: %d events resolved across %d runs of sixty years" % [opened, seeds.size()])
    print("  distinct events per decade: %s" % str(decade_distinct))
    print("  events resolved per decade: %s" % str(decade_opened))
    var worst := 0
    var worst_id := ""
    for event_id in seen.keys():
        var count := int(seen[event_id])
        if count > worst:
            worst = count
            worst_id = str(event_id)
    print("  most repeated event: %s x%d" % [worst_id, worst])
    var unseen: Array = []
    for event_id in registry.event_order:
        if not seen.has(event_id):
            unseen.append(event_id)
    print("  never fired in 180 years of play: %s" % str(unseen))
    _check(seen.size() >= 100, "the pool is actually used: %d distinct fired" % seen.size())
    _check(opened > 0, "events open at all")
    var thinnest := 999
    for count in decade_distinct:
        thinnest = mini(thinnest, int(count))
    # A floor, not a target: cooldowns of 12-40 years thin a decade out, and the
    # content pass is still short of the volume that would keep every decade above
    # 55. Measured thinnest decade is 50; the gap is a content job, not an engine one.
    _check(thinnest >= 45, "the thinnest decade still reaches 45 distinct events: %d" % thinnest)

    # The painted lobby band is in, and the room's changing information draws on
    # top of it from rects the band supplies. A band with no rects would put the
    # lamp back on a screen fraction, which lands in the wrong place.
    var art_file := FileAccess.open("res://data/art.json", FileAccess.READ)
    var art: Dictionary = JSON.parse_string(art_file.get_as_text()) if art_file != null else {}
    var band_files: Dictionary = art.get("band_files", {})
    var lobby_band := str(band_files.get("lobby", ""))
    _check(lobby_band != "" and FileAccess.file_exists("res://" + lobby_band),
        "the painted lobby band is in the build: %s" % lobby_band)
    var overlays: Dictionary = art.get("lobby_overlays", {})
    var bad_overlay: Array = []
    for name in ["lamp", "arrivals"]:
        var entry: Dictionary = overlays.get(name, {})
        if entry.is_empty():
            bad_overlay.append(name)
    _check(bad_overlay.is_empty(), "the lamp and the arrival dots have rects in data: %s" % str(bad_overlay))
    _check(int((art.get("alpha_floor", {}) as Dictionary).get("lobby", 0)) == 12000,
        "the lobby band's zero-alpha floor is recorded as 12000, not the flats' 45000")

    # The choice at the door. Two people, differing in what the player can see
    # standing there and in what is only learned after they are let in, and
    # nobody moves in until one of them is picked.
    var door_state := StateStore.create_new(registry, 11)
    var door_sim := Simulation.new(door_state, registry)
    var door_floor := door_state.floor(3)
    door_floor.room_id = "studio"
    door_floor.rent = 300
    var pair := door_sim.roll_applicants(door_state, door_floor)
    _check(pair.size() == 2, "two applicants come to the door: %d" % pair.size())
    var visible_differ: bool = pair.size() == 2 and (str(pair[0].job) != str(pair[1].job) or int(pair[0].age) != int(pair[1].age) or int(pair[0].offer_rent) != int(pair[1].offer_rent))
    _check(visible_differ, "they differ in what can be seen from across the road")
    var hidden_differ: bool = pair.size() == 2 and JSON.stringify(pair[0].hidden) != JSON.stringify(pair[1].hidden)
    _check(hidden_differ, "and in something only learned once the door is open")
    var stored: Array = []
    for person in pair:
        stored.append((person as Tenant).to_dict())
    door_state.pending[3] = stored
    var round_trip := StateStore.from_dict(door_state.to_dict())
    _check((round_trip.pending.get(3, []) as Array).size() == 2, "people waiting at the door survive a save")
    var admitted: bool = door_sim.resolve(&"admit_tenant", {"floor": 3, "index": 0})
    _check(admitted and door_state.active_tenants().size() == 1, "picking one at the door moves them in")
    _check((door_state.pending.get(3, []) as Array).size() == 1, "the other one is still standing there")

    # The figure is settled at the door, so the person the player let in is the
    # person the archive shows, including the one moved off a duplicate.
    var cast_state := StateStore.create_new(registry, 77)
    var cast_sim := Simulation.new(cast_state, registry)
    var cast_floor := cast_state.floor(5)
    cast_floor.room_id = "studio"
    cast_floor.rent = 300
    var duplicate_pair: Array = []
    for attempt in range(200):
        var rolled := cast_sim.roll_applicants(cast_state, cast_floor)
        if rolled.size() == 2:
            var a: Tenant = rolled[0]
            var b: Tenant = rolled[1]
            if registry.door_figure_for(a.id, a.gender) == registry.door_figure_for(b.id, b.gender):
                duplicate_pair = rolled
                break
    _check(duplicate_pair.size() == 2, "a pair whose figures collide turns up, to test the fallback")
    if duplicate_pair.size() == 2:
        var first_person: Tenant = duplicate_pair[0]
        var second_person: Tenant = duplicate_pair[1]
        _check(first_person.figure != second_person.figure
            and second_person.figure == registry.door_figure_next(first_person.figure, second_person.gender),
            "the second applicant is moved off the duplicate and the move is written down")
        var stored_pair: Array = []
        for person in duplicate_pair:
            stored_pair.append((person as Tenant).to_dict())
        cast_state.pending[5] = stored_pair
        var seen_at_door := str((stored_pair[1] as Dictionary).get("figure", ""))
        cast_sim.resolve(&"admit_tenant", {"floor": 5, "index": 1})
        var kept := cast_state.tenant(second_person.id)
        _check(kept != null and kept.figure == seen_at_door,
            "the person let in keeps the figure they were seen as: %s" % seen_at_door)
        _check(kept != null and Tenant.from_dict(kept.to_dict()).figure == seen_at_door,
            "and the figure survives a save and a load")
        var archived: Dictionary = {}
        var archive_view := Archive.new(registry)
        for entry in archive_view.open_entries(cast_state):
            if str(entry.get("id", "")) == second_person.id:
                archived = entry
        _check(str(archived.get("figure", "")) == seen_at_door
            and registry.figure_of(str(archived.get("id", "")), str(archived.get("gender", "")), str(archived.get("figure", ""))) == seen_at_door,
            "the archive shows the same figure the door did")
    _check(registry.figure_of("legacy_tenant", "female", "") == registry.door_figure_for("legacy_tenant", "female"),
        "a household saved before the cast existed still gets a figure")

    # The post. One letter, in one box, asking for something. Answering costs
    # money today; ignoring costs nothing today and something a month later.
    var post_state := StateStore.create_new(registry, 21)
    var post_sim := Simulation.new(post_state, registry)
    var post_floor := post_state.floor(2)
    post_floor.room_id = "studio"
    post_floor.rent = 300
    var post_tenant := post_sim.factory.make_applicant(post_state, post_floor)
    post_sim.roster.move_in(post_tenant, post_floor)
    post_state.post.append({"floor": 2, "tenant_id": post_tenant.id, "kind": "repair",
        "opened_day": post_sim._day_index(), "year": post_state.calendar_year()})
    post_sim._schedule_post_consequence(post_tenant, post_sim._post_kind("repair"), post_sim._day_index())
    var post_kind: Dictionary = post_sim._post_kind("repair")
    var cheap: Dictionary = post_sim._post_answer(post_kind, "send_porter")
    var money_before := post_state.money
    var answered: bool = post_sim.resolve(&"answer_post", {"floor": 2, "answer": "send_porter"})
    _check(answered and post_state.post.is_empty(), "a letter that is answered leaves the box")
    _check(post_state.post_due.is_empty(), "and the bill comes off the calendar with it")
    _check(post_state.money == money_before - int(cheap.get("cost", 0)),
        "the answer costs what that answer said it would: %d" % (money_before - post_state.money))
    _check((post_kind.get("answers", []) as Array).size() == 2, "the letter offers two answers, not one")

    var post_state2 := StateStore.create_new(registry, 22)
    var post_sim2 := Simulation.new(post_state2, registry)
    var post_floor2 := post_state2.floor(2)
    post_floor2.room_id = "studio"
    post_floor2.rent = 300
    var tenant2 := post_sim2.factory.make_applicant(post_state2, post_floor2)
    post_sim2.roster.move_in(tenant2, post_floor2)
    post_state2.post.append({"floor": 2, "tenant_id": tenant2.id, "kind": "repair",
        "opened_day": post_sim2._day_index(), "year": post_state2.calendar_year()})
    post_sim2._schedule_post_consequence(tenant2, post_sim2._post_kind("repair"), post_sim2._day_index())
    var money_held := post_state2.money
    var mood_before := tenant2.mood
    var ignored: bool = post_sim2.resolve(&"ignore_post", {"floor": 2})
    _check(ignored and post_state2.money == money_held, "ignoring a letter costs nothing the day it is ignored")
    _check(post_state2.post_due.size() == 1, "and leaves the consequence it arrived with on the calendar")
    var delay := int((post_kind.get("ignore", {}) as Dictionary).get("delay_days", 30))
    for _day in range(delay + 2):
        post_sim2.resolve(&"end_day", {})
    _check(post_state2.post_due.is_empty(), "the consequence arrives after %d days, not before" % delay)
    var memory_found := false
    for memory in tenant2.memories:
        if str(memory.get("kind", "")) == "unanswered":
            memory_found = true
    _check(memory_found, "and it is remembered by the household, not just a number")

    # Every string that takes {room} must be complete once a real room type is
    # in it, in both locales, or the letter reads with a placeholder in it years
    # after anyone would look.
    var post_file := FileAccess.open("res://data/post.json", FileAccess.READ)
    var post_data: Dictionary = JSON.parse_string(post_file.get_as_text()) if post_file != null else {}
    var room_words: Array = ["studio", "shop", "workshop", "lobby"]
    var unfilled: Array = []
    for kind in post_data.get("kinds", []):
        var texts: Array = []
        for key in ["body", "body_ar", "ignore"]:
            if key == "ignore":
                texts.append(str((kind.get("ignore", {}) as Dictionary).get("text", "")))
                texts.append(str((kind.get("ignore", {}) as Dictionary).get("text_ar", "")))
            else:
                texts.append(str(kind.get(key, "")))
        for answer in kind.get("answers", []):
            texts.append(str(answer.get("outcome", "")))
            texts.append(str(answer.get("outcome_ar", "")))
        for text in texts:
            var source := str(text)
            for room_word in room_words:
                var filled: String = source.replace("{name}", "X").replace("{room}", str(room_word))
                if filled.contains("{"):
                    unfilled.append(filled)
    _check(unfilled.is_empty(), "every post string is complete with a real room type in it: %s" % str(unfilled))

    # Names in Arabic are authored, not derived. A part with a spelling is used;
    # a part without one stays Latin rather than being invented.
    var name_registry := DataRegistry.new()
    name_registry.load_all()
    var spellings: Dictionary = name_registry.names.get("ar", {})
    _check(spellings.size() >= 200, "every name part has a slot for its Arabic spelling: %d" % spellings.size())
    var unspelled := 0
    for key in spellings.keys():
        if str(spellings[key]).strip_edges() == "":
            unspelled += 1
    print("  name spellings: %d keys, %d still empty" % [spellings.size(), unspelled])
    # The mechanism, proved on a copy with the spellings taken out, so it holds
    # whether the map is empty or full: a spelled part is used, an unspelled one
    # keeps its Latin rather than being guessed.
    var blank := DataRegistry.new()
    blank.load_all()
    var cleared: Dictionary = {}
    for key in (blank.names.get("ar", {}) as Dictionary).keys():
        cleared[str(key)] = ""
    blank.names["ar"] = cleared
    blank.set_locale("ar")
    _check(blank.name_text("Kamal Hassanein") == "Kamal Hassanein",
        "with no spelling at all, a name stays Latin rather than being guessed")
    blank.names["ar"]["Kamal"] = "كمال"
    _check(blank.name_text("Kamal Hassanein") == "كمال Hassanein",
        "one spelled part changes that part and leaves the rest alone")
    if not spellings.is_empty() and str(spellings.get("Kamal", "")) != "":
        name_registry.set_locale("ar")
        _check(name_registry.name_text("Kamal Hassanein").begins_with(str(spellings["Kamal"])),
            "the real map is what the game uses: %s" % name_registry.name_text("Kamal Hassanein"))
    var arabic_state := StateStore.create_new(blank, 11)
    var arabic_sim := Simulation.new(arabic_state, blank)
    var arabic_floor := arabic_state.floor(2)
    var arabic_tenant := Tenant.new()
    arabic_tenant.id = "toast_test"
    arabic_tenant.name = "Kamal Hassanein"
    var notices: Array[String] = []
    arabic_sim.notice.connect(func(text: String) -> void: notices.append(text))
    arabic_sim.roster.move_in(arabic_tenant, arabic_floor)
    _check(notices.size() == 1 and notices[0].contains("كمال Hassanein") and arabic_tenant.name == "Kamal Hassanein",
        "move-in notice uses the authored spelling but leaves the saved name untouched")
    _check(blank.localize_saved_name("From Kamal Hassanein.", arabic_tenant.name) == "From كمال Hassanein.",
        "filled prose from an older save uses the same name map")
    # The cast. Four men and four women, each household wearing one of them for
    # good, and the pick independent of what they earn or what they hide.
    var cast: Dictionary = name_registry.art["door_figures"].get("cast", {})
    var men: Array = cast.get("male", [])
    var women: Array = cast.get("female", [])
    var all_figures: Array = (name_registry.art["door_figures"]["files"] as Dictionary).keys()
    all_figures.sort()
    _check(men.size() == 4 and women.size() == 4 and all_figures.size() == 8,
        "eight figures, four men and four women: %d / %d" % [men.size(), women.size()])
    var covered: Array = men.duplicate()
    covered.append_array(women)
    covered.sort()
    _check(covered == all_figures, "every figure belongs to a pool, and no figure is in both: %s" % str(covered))
    var wrong_pool: Array = []
    var variety := {}
    for index in range(240):
        var male_id := "t%d" % index
        var female_id := "f%d" % index
        if not men.has(name_registry.door_figure_for(male_id, "male")):
            wrong_pool.append(male_id)
        if not women.has(name_registry.door_figure_for(female_id, "female")):
            wrong_pool.append(female_id)
        variety[name_registry.door_figure_for(male_id, "male")] = true
    _check(wrong_pool.is_empty(), "a household only ever wears a figure from its own pool: %s" % str(wrong_pool))
    _check(variety.size() == men.size(), "the men's pool is actually used, not one face for everyone: %s" % str(variety.keys()))
    _check(name_registry.door_figure_for("t7", "male") == name_registry.door_figure_for("t7", "male"),
        "the same household wears the same figure every time they stand at the door")
    var next_man: String = name_registry.door_figure_next(name_registry.door_figure_for("t7", "male"), "male")
    _check(next_man != name_registry.door_figure_for("t7", "male") and men.has(next_man),
        "a second man at the same door is given a different figure: %s" % next_man)
    _check(name_registry.door_figure_for("old_save_entry", "").length() == 2,
        "a household saved before the cast existed still gets a figure")
    var payer := {"id": "t99", "gender": "male", "hidden": {"pays": true}, "offer_rent": 400}
    var chancer := {"id": "t99", "gender": "male", "hidden": {"pays": false}, "offer_rent": 120}
    _check(name_registry.door_figure_for(str(payer["id"]), str(payer["gender"])) == name_registry.door_figure_for(str(chancer["id"]), str(chancer["gender"])),
        "the figure does not change with what they offer or what they are hiding")

    # Every given name against every family name, with a marker spelling on
    # every part, so a boundary that gets swallowed shows up as a name that is
    # not a name rather than as a spelling somebody has to notice years later.
    var split_registry := DataRegistry.new()
    split_registry.load_all()
    var marker: Dictionary = {}
    for part in split_registry.names.get("first_male", []) + split_registry.names.get("first_female", []) + split_registry.names.get("family", []):
        marker[str(part)] = "[" + str(part) + "]"
    split_registry.names["ar"] = marker
    split_registry.set_locale("ar")
    var swallowed: Array = []
    for first in split_registry.names.get("first_male", []) + split_registry.names.get("first_female", []):
        for family in split_registry.names.get("family", []):
            var got := split_registry.name_text(str(first) + " " + str(family))
            var want := "[" + str(first) + "] [" + str(family) + "]"
            if got != want and swallowed.size() < 5:
                swallowed.append("%s -> %s" % [want, got])
    _check(swallowed.is_empty(), "no given name and family name are ever read as one part: %s" % str(swallowed))
