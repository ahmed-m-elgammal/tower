class_name Effects
extends RefCounted
## Applies one effect from data to the state. The whole vocabulary is listed in
## ARCHITECTURE.md; adding an op is an architecture change, not a content change.

signal notice(text: String)

var state: StateStore
var registry: DataRegistry
var rng: GameRng
var roster: Roster


func _init(p_state: StateStore, p_registry: DataRegistry, p_rng: GameRng, p_roster: Roster) -> void:
    state = p_state
    registry = p_registry
    rng = p_rng
    roster = p_roster


func apply(effect: Dictionary, tenant: Tenant, floor: Floor) -> void:
    var year := state.calendar_year()
    var op := str(effect.get("op", ""))
    var value: Variant = effect.get("value", 0)
    match op:
        "money":
            state.money += int(value)
        "mood":
            if tenant != null:
                tenant.mood = clampi(tenant.mood + int(value), 0, 100)
        "rent_owed":
            if tenant != null:
                tenant.rent_owed += int(value)
        "condition":
            if floor != null:
                floor.condition = clampi(floor.condition + int(value), 0, 100)
        "building":
            var target := str(effect.get("target", ""))
            state.building.set_system(target, state.building.system(target) + int(value))
        "memory":
            if tenant != null:
                tenant.remember(year, str(effect.get("kind", "")), str(effect.get("text", "")))
        "history":
            if tenant != null:
                tenant.note(year, str(effect.get("text", "")))
        "relation":
            if tenant != null:
                var other := roster.relation_target(tenant, floor, str(effect.get("other", "")))
                if other != null:
                    tenant.relations[other.id] = int(tenant.relations.get(other.id, 0)) + int(value)
        "vacate_chance":
            if tenant != null and rng.chance(float(value)):
                roster.close(tenant, floor, "left")
        "convert_room":
            if floor != null:
                floor.room_id = str(value)
                floor.rent = int(round(float(registry.room(floor.room_id).get("base_rent", 0)) * registry.rent_index(year) / 10.0)) * 10
        "let_returning_tenant":
            roster.let_returning()
        "notice":
            notice.emit(str(effect.get("text", "")))
