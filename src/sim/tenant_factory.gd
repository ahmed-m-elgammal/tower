class_name TenantFactory
extends RefCounted
## Makes people from data. No name, job, age or mood number is written in code.

var registry: DataRegistry
var rng: GameRng


func _init(p_registry: DataRegistry, p_rng: GameRng) -> void:
    registry = p_registry
    rng = p_rng


## Returns null when no archetype fits the room.
func make_applicant(state: StateStore, floor: Floor) -> Tenant:
    var room := registry.room(floor.room_id)
    var room_tags: Array = room.get("tags", [])
    var income_cap := int(registry.reputation.get("income_cap_base", 200)) + state.reputation * int(registry.reputation.get("income_cap_per_point", 5))
    var pool: Array = []
    var total_weight := 0
    for archetype_id in registry.archetype_order:
        var archetype: Dictionary = registry.archetypes[archetype_id]
        var income: Array = archetype.get("income", [])
        if income.size() > 1 and int(income[1]) > income_cap:
            continue
        var fits := false
        for tag in archetype.get("tags", []):
            if room_tags.has(tag):
                fits = true
        if fits:
            pool.append(archetype)
            total_weight += maxi(1, int(archetype.get("weight", 1)))
    if pool.is_empty():
        return null
    var roll := rng.range_i(1, maxi(1, total_weight))
    var chosen: Dictionary = pool[0]
    var accumulated := 0
    for archetype in pool:
        accumulated += maxi(1, int(archetype.get("weight", 1)))
        if roll <= accumulated:
            chosen = archetype
            break
    var tenant := Tenant.new()
    tenant.id = _next_id(state)
    tenant.name = _make_name()
    var attempts := 0
    while _name_in_use(tenant.name, state) and attempts < 24:
        tenant.name = _make_name()
        attempts += 1
    tenant.gender = _name_gender
    tenant.age = rng.range_i(int(chosen.get("age_min", 20)), int(chosen.get("age_max", 60)))
    tenant.job = str(chosen.get("job", ""))
    tenant.archetype_id = str(chosen.get("id", ""))
    tenant.mood = clampi(55 + int(chosen.get("mood_bias", 0)) + rng.range_i(-5, 5), 0, 100)
    tenant.moved_in_year = state.calendar_year()
    tenant.figure = registry.door_figure_for(tenant.id, tenant.gender)
    tenant.origin = "applicant"
    tenant.remember(state.calendar_year(), "move_in", registry.fmt("archive.moved_in", {
        "name": registry.name_text(tenant.name), "floor": floor.number, "year": state.calendar_year(),
    }))
    return tenant


## A child of the building, applying for a floor of their own.
func make_returning(state: StateStore, floor: Floor, parent: Tenant) -> Tenant:
    var tenant := Tenant.new()
    tenant.id = _next_id(state)
    tenant.name = _child_name(parent.name)
    tenant.gender = _name_gender
    tenant.age = rng.range_i(21, 34)
    var archetype_id := str(rng.pick(registry.archetype_order))
    tenant.archetype_id = archetype_id
    tenant.job = str(registry.archetype(archetype_id).get("job", ""))
    tenant.mood = 70
    tenant.moved_in_year = state.calendar_year()
    tenant.figure = registry.door_figure_for(tenant.id, tenant.gender)
    tenant.origin = "returning"
    tenant.parent_id = parent.id
    tenant.remember(state.calendar_year(), "return", registry.fmt("archive.returned", {
        "name": registry.name_text(tenant.name), "floor": floor.number, "year": state.calendar_year(),
    }))
    return tenant


func _next_id(state: StateStore) -> String:
    var tenant_id := "t%d" % state.next_tenant_id
    state.next_tenant_id += 1
    return tenant_id


func _make_name() -> String:
    var pool: Array = registry.names.get("first_male", [])
    _name_gender = "male"
    if rng.chance(0.5):
        pool = registry.names.get("first_female", [])
        _name_gender = "female"
    var first := str(rng.pick(pool))
    var family := str(rng.pick(registry.names.get("family", [])))
    return (first + " " + family).strip_edges()


## A building this small should not hold two people with the same name.
func _name_in_use(candidate: String, state: StateStore) -> bool:
    for tenant in state.tenants.values():
        if (tenant as Tenant).name == candidate and (tenant as Tenant).is_active():
            return true
    return false


## Set by _make_name and _child_name: the pool a name came from is the only
## honest source for a tenant's gender.
var _name_gender: String = ""


func _child_name(parent_name: String) -> String:
    var parts := parent_name.split(" ")
    var family := parent_name
    if parts.size() > 1:
        family = " ".join(parts.slice(1))
    var pool: Array = registry.names.get("first_female", [])
    _name_gender = "female"
    if rng.chance(0.5):
        pool = registry.names.get("first_male", [])
        _name_gender = "male"
    return (str(rng.pick(pool)) + " " + family).strip_edges()
