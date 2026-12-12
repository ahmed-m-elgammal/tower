class_name Rent
extends RefCounted
## One rule, one place: what a floor is worth this year. Era index, the lift
## serving the floors above it, and the condition of the floor itself.

const LIFT_BONUS := 0.12
const LIFT_MIN_CONDITION := 40
const POOR_CONDITION := 40
const POOR_PENALTY := 0.20


static func for_room(registry: DataRegistry, state: StateStore, room_id: String, floor_number: int, condition: int = 100) -> int:
    var room := registry.room(room_id)
    if room.is_empty():
        return 0
    var value := float(room.get("base_rent", 0)) * registry.rent_index(state.calendar_year())
    if lift_serves(registry, state, floor_number):
        value *= 1.0 + LIFT_BONUS
    if condition < POOR_CONDITION:
        value *= 1.0 - POOR_PENALTY
    return int(round(value / 10.0)) * 10


## A working lift somewhere below the floor raises what the floor is worth.
static func lift_serves(registry: DataRegistry, state: StateStore, floor_number: int) -> bool:
    if state.building.lift_condition < LIFT_MIN_CONDITION:
        return false
    for floor in state.building.floors:
        if floor.number >= floor_number:
            continue
        if str(registry.room(floor.room_id).get("system", "")) == "lift":
            return true
    return false


static func has_lift(registry: DataRegistry, state: StateStore) -> bool:
    for floor in state.building.floors:
        if str(registry.room(floor.room_id).get("system", "")) == "lift":
            return true
    return false
