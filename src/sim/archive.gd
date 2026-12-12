class_name Archive
extends RefCounted
## Closes a tenant's entry and keeps it readable forever. Nothing is deleted.

var registry: DataRegistry


func _init(p_registry: DataRegistry) -> void:
    registry = p_registry


func close_entry(state: StateStore, tenant: Tenant, reason: String) -> Dictionary:
    var year := state.calendar_year()
    var years := tenant.years_in_building(year)
    var vars := {"name": registry.name_text(tenant.name), "floor": tenant.floor_number, "year": year, "years": years}
    var key := "archive.closing_" + reason
    var closing := registry.fmt(key, vars)
    if closing == key:
        closing = registry.fmt("archive.closing_left", vars)
    var entry := {
        "id": tenant.id,
        "name": tenant.name,
        "gender": tenant.gender,
        "job": tenant.job,
        "age": tenant.age,
        "floor": tenant.floor_number,
        "moved_in_year": tenant.moved_in_year,
        "figure": tenant.figure,
        "closed_year": year,
        "years": years,
        "reason": reason,
        "closing": closing,
        "memories": tenant.memories,
        "relations": tenant.relations,
        "history": tenant.history,
    }
    tenant.status = reason
    state.archive.append(entry)
    return entry


## Active tenants rendered the same shape as closed entries, for one list.
func open_entries(state: StateStore) -> Array:
    var out: Array = []
    for tenant in state.active_tenants():
        out.append({
            "id": tenant.id,
            "name": tenant.name,
            "gender": tenant.gender,
            "job": tenant.job,
            "age": tenant.age,
            "floor": tenant.floor_number,
            "moved_in_year": tenant.moved_in_year,
            "figure": tenant.figure,
            "closed_year": 0,
            "years": tenant.years_in_building(state.calendar_year()),
            "reason": "open",
            "closing": registry.fmt("archive.closing_open", {
                "name": registry.name_text(tenant.name), "floor": tenant.floor_number, "year": tenant.moved_in_year,
            }),
            "memories": tenant.memories,
            "relations": tenant.relations,
            "history": tenant.history,
        })
    return out
