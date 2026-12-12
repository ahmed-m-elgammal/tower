class_name EventEngine
extends RefCounted
## Picks the problems the player is shown, and turns a choice into effects.
## Selection is weighted and filtered by what the state actually contains.

var registry: DataRegistry
var rng: GameRng


func _init(p_registry: DataRegistry, p_rng: GameRng) -> void:
    registry = p_registry
    rng = p_rng


## Opens up to max_new events that fit the current state. Returns the new instances.
func open_events(state: StateStore, max_new: int) -> Array:
    var opened: Array = []
    var live := {}
    for instance in state.active_events:
        live[str(instance.get("def_id", ""))] = true
    var default_cooldown := int((registry.economy.get("events", {}) as Dictionary).get("default_cooldown_years", 6))
    var year := state.calendar_year()
    var candidates: Array = []
    for def_id in registry.event_order:
        if live.has(def_id):
            continue
        var definition: Dictionary = registry.events[def_id]
        var cooldown := int(definition.get("cooldown_years", default_cooldown))
        if cooldown > 0:
            var last_fired := int(state.event_last_fired.get(def_id, -9999))
            if year - last_fired < cooldown:
                continue
        var context := _context(state, definition)
        if context.is_empty():
            continue
        candidates.append({"definition": definition, "context": context})
    var attempts := maxi(0, max_new)
    while attempts > 0 and not candidates.is_empty():
        attempts -= 1
        var total := 0
        for candidate in candidates:
            total += maxi(1, int(candidate["definition"].get("weight", 1)))
        var roll := rng.range_i(1, maxi(1, total))
        var accumulated := 0
        var chosen_index := 0
        for index in range(candidates.size()):
            accumulated += maxi(1, int(candidates[index]["definition"].get("weight", 1)))
            if roll <= accumulated:
                chosen_index = index
                break
        var chosen: Dictionary = candidates[chosen_index]
        candidates.remove_at(chosen_index)
        var instance := _instantiate(state, chosen["definition"], chosen["context"])
        state.active_events.append(instance)
        opened.append(instance)
    return opened


## Turns a choice index into the effects to apply. Does not mutate state.
func resolve(state: StateStore, instance: Dictionary, choice_index: int) -> Dictionary:
    var definition := registry.event(str(instance.get("def_id", "")))
    var choices: Array = definition.get("choices", [])
    if choice_index < 0 or choice_index >= choices.size():
        return {"ok": false}
    var choice: Dictionary = choices[choice_index]
    var floor := state.floor(int(instance.get("floor", 0)))
    var tenant := state.tenant(str(instance.get("tenant_id", "")))
    var vars := {
        "name": registry.name_text(tenant.name) if tenant != null else "",
        "floor": floor.number if floor != null else 0,
        "year": state.calendar_year(),
    }
    return {
        "ok": true,
        "choice": choice,
        "cost": int(choice.get("cost", 0)),
        "outcome": _fill(str(choice.get("outcome", "")), vars),
    }


## {} when the requirements do not hold, otherwise {floor, tenant}.
func _context(state: StateStore, definition: Dictionary) -> Dictionary:
    var requires: Dictionary = definition.get("requires", {})
    var year := state.calendar_year()
    if year < int(requires.get("min_calendar_year", 0)):
        return {}
    if requires.has("max_calendar_year") and year > int(requires.get("max_calendar_year", 9999)):
        return {}
    var needs_tenant := bool(requires.get("tenant", false))
    var needs_vacancy := bool(requires.get("vacancy", false))
    var min_floor := int(requires.get("min_floor", 1))
    var max_floor := int(requires.get("max_floor", 99))
    var room_tags: Array = requires.get("room_tags", [])
    var min_years := int(requires.get("min_years_in_building", 0))
    var memory_kinds: Array = requires.get("memory_kind", [])
    var memory_min_age := int(requires.get("memory_min_age", 0))
    if requires.has("has_system"):
        var wanted := str(requires.get("has_system", ""))
        var present := false
        for floor in state.building.floors:
            if str(registry.room(floor.room_id).get("system", "")) == wanted:
                present = true
        if not present:
            return {}
    var floors: Array = []
    var matched_memories: Dictionary = {}
    for floor in state.building.floors:
        if floor.number < min_floor or floor.number > max_floor:
            continue
        if needs_vacancy and floor.is_let():
            continue
        if not room_tags.is_empty():
            var tags: Array = registry.room(floor.room_id).get("tags", [])
            var fits := false
            for tag in room_tags:
                if tags.has(tag):
                    fits = true
            if not fits:
                continue
        if needs_tenant:
            if not floor.is_let():
                continue
            var tenant := state.tenant(floor.tenant_id)
            if tenant == null:
                continue
            if tenant.years_in_building(year) < min_years:
                continue
            if not memory_kinds.is_empty():
                var memory := _match_memory(tenant, memory_kinds, year, memory_min_age)
                if memory.is_empty():
                    continue
                matched_memories[floor.number] = memory
        floors.append(floor)
    if floors.is_empty():
        return {}
    var picked: Floor = rng.pick(floors)
    var tenant_on_floor: Tenant = null
    if picked != null and picked.is_let():
        tenant_on_floor = state.tenant(picked.tenant_id)
    if needs_tenant and tenant_on_floor == null:
        return {}
    return {
        "floor": picked,
        "tenant": tenant_on_floor,
        "memory": matched_memories.get(picked.number, {}),
    }


## The most recent memory of a wanted kind that is old enough to be raised again.
func _match_memory(tenant: Tenant, kinds: Array, year: int, min_age: int) -> Dictionary:
    var found: Dictionary = {}
    for entry in tenant.memories:
        if not kinds.has(str(entry.get("kind", ""))):
            continue
        if int(entry.get("year", 0)) > year - min_age:
            continue
        found = entry
    return found


func _instantiate(state: StateStore, definition: Dictionary, context: Dictionary) -> Dictionary:
    var floor: Floor = context.get("floor", null)
    var tenant: Tenant = context.get("tenant", null)
    var memory: Dictionary = context.get("memory", {})
    var vars := {
        "name": registry.name_text(tenant.name) if tenant != null else "",
        "floor": floor.number if floor != null else 0,
        "year": state.calendar_year(),
        "memory": registry.localize_saved_name(str(memory.get("text", "")), tenant.name if tenant != null else ""),
        "memory_year": int(memory.get("year", 0)),
    }
    var options: Array = []
    for choice in definition.get("choices", []):
        options.append({
            "label": str(choice.get("label", "")),
            "cost": int(choice.get("cost", 0)),
        })
    var instance := {
        "id": "evt%d" % state.next_event_id,
        "def_id": str(definition.get("id", "")),
        "floor": floor.number if floor != null else 0,
        "tenant_id": tenant.id if tenant != null else "",
        "title": str(definition.get("title", "")),
        "body": _fill(str(definition.get("body", "")), vars),
        "opened_calendar_year": state.calendar_year(),
        "opened_day": state.clock.year * maxi(1, state.clock.days_per_year) + state.clock.day,
        "options": options,
    }
    state.next_event_id += 1
    state.event_last_fired[str(definition.get("id", ""))] = state.calendar_year()
    return instance


func _fill(text: String, vars: Dictionary) -> String:
    var out := text
    for key in vars.keys():
        out = out.replace("{" + str(key) + "}", str(vars[key]))
    return out
