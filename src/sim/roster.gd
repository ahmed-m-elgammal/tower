class_name Roster
extends RefCounted
## Moves people in and out of floors, and keeps the archive honest about it.
## The one place that knows how a floor and a tenant are joined or separated.

signal notice(text: String)

var state: StateStore
var registry: DataRegistry
var rng: GameRng
var factory: TenantFactory
var archive: Archive


func _init(p_state: StateStore, p_registry: DataRegistry, p_rng: GameRng, p_factory: TenantFactory, p_archive: Archive) -> void:
    state = p_state
    registry = p_registry
    rng = p_rng
    factory = p_factory
    archive = p_archive


func move_in(tenant: Tenant, floor: Floor) -> void:
    tenant.floor_number = floor.number
    tenant.moved_in_year = state.calendar_year()
    floor.tenant_id = tenant.id
    state.tenants[tenant.id] = tenant
    state.building.call_lift(floor.number)
    notice.emit(registry.fmt("notices.moved_in", {"name": registry.name_text(tenant.name), "floor": floor.number}))


func close(tenant: Tenant, floor: Floor, reason: String) -> void:
    if tenant == null:
        return
    archive.close_entry(state, tenant, reason)
    if floor != null:
        floor.tenant_id = ""
        state.building.call_lift(floor.number)
    var kept: Array = []
    for instance in state.active_events:
        if str(instance.get("tenant_id", "")) != tenant.id:
            kept.append(instance)
    state.active_events = kept
    if reason == "left":
        state.reputation = clampi(state.reputation + int((registry.reputation.get("deltas", {}) as Dictionary).get("tenant_left_unhappy", 0)), 0, 100)
    elif reason == "evicted":
        state.reputation = clampi(state.reputation + int((registry.reputation.get("deltas", {}) as Dictionary).get("evicted", 0)), 0, 100)
    if reason == "deceased":
        notice.emit(registry.fmt("notices.tenant_died", {"name": registry.name_text(tenant.name), "age": tenant.age}))
    else:
        notice.emit(registry.fmt("notices.tenant_left", {"name": registry.name_text(tenant.name), "floor": tenant.floor_number}))


## Fills a free floor with a child of the building. Used by the "daughter from 4B"
## event, and available to any future content that brings someone back.
func let_returning() -> void:
    var free_floors: Array[Floor] = []
    for floor in state.building.floors:
        if not floor.is_let():
            free_floors.append(floor)
    var candidates := state.active_tenants()
    if free_floors.is_empty() or candidates.is_empty():
        return
    var parent: Tenant = rng.pick(candidates)
    var target: Floor = rng.pick(free_floors)
    if parent == null or target == null:
        return
    if not target.is_built():
        target.room_id = "studio"
        target.rent = Rent.for_room(registry, state, "studio", target.number, target.condition)
        target.condition = 100
    move_in(factory.make_returning(state, target, parent), target)


## Resolves "upstairs", "downstairs", "neighbour" or a tenant id.
func relation_target(tenant: Tenant, floor: Floor, which: String) -> Tenant:
    if floor == null:
        return null
    var target_number := floor.number
    match which:
        "upstairs":
            target_number = floor.number + 1
        "downstairs":
            target_number = floor.number - 1
        "neighbour":
            target_number = floor.number + (1 if rng.chance(0.5) else -1)
        _:
            var direct := state.tenant(which)
            if direct != null:
                return direct
    var other_floor := state.floor(target_number)
    if other_floor == null or not other_floor.is_let():
        return null
    return state.tenant(other_floor.tenant_id)
