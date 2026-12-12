class_name Ledger
extends RefCounted
## Rent in, upkeep out, one line per day. Pure arithmetic over the state.

var registry: DataRegistry


func _init(p_registry: DataRegistry) -> void:
    registry = p_registry


func run_day(state: StateStore) -> Dictionary:
    var days := maxi(1, int(registry.economy.get("days_per_year", 12)))
    var rent := 0
    var upkeep := int(registry.economy.get("upkeep_per_floor_per_day", 0)) * state.building.floors.size()
    for floor in state.building.floors:
        if floor.is_let():
            rent += int(round(float(floor.rent) / float(days)))
        if floor.is_built():
            upkeep += int(registry.room(floor.room_id).get("upkeep", 0))
    var net := rent - upkeep
    state.money += net
    state.add_ledger({
        "year": state.calendar_year(),
        "day": state.clock.day,
        "rent": rent,
        "upkeep": upkeep,
        "net": net,
        "money": state.money,
    })
    return {"rent": rent, "upkeep": upkeep, "net": net}
