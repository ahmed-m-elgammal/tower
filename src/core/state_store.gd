class_name StateStore
extends RefCounted
## The single mutable game state. Nothing else holds a copy of the game.
## Every field here is part of the save contract (to_dict / from_dict).

const LEDGER_LIMIT := 40

var version: int = 2
var seed_value: int = 1
var rng_state: int = -1
var start_calendar_year: int = 1972
var clock: Clock = Clock.new()
var money: int = 0
var building: Building = Building.new()
var tenants: Dictionary = {}
var archive: Array = []
var ledger: Array = []
var active_events: Array = []
## People at the street door, keyed by the floor they are asking about. They
## are not tenants: nothing is owed, charged or counted until one is let in.
var pending: Dictionary = {}
## Letters sitting in the boxes, one per floor at most, and the consequences of
## the ones nobody answered, waiting for their day.
var post: Array = []
var post_due: Array = []
var last_post_day: int = -99
var event_last_fired: Dictionary = {}
var next_tenant_id: int = 1
var next_event_id: int = 1
var years_in_debt: int = 0
var reputation: int = 50
var game_over: bool = false
var game_over_reason: String = ""


static func create_new(registry: DataRegistry, p_seed: int) -> StateStore:
    var state := StateStore.new()
    state.seed_value = p_seed
    state.rng_state = -1
    state.start_calendar_year = int(registry.economy.get("start_calendar_year", 1972))
    state.clock = Clock.new(int(registry.economy.get("days_per_year", 12)))
    state.reputation = int((registry.reputation.get("start", 50)))
    state.money = int(registry.economy.get("start_money", 0))
    var building_data: Dictionary = registry.economy.get("building", {})
    state.building = Building.new()
    state.building.name = str(building_data.get("name", ""))
    var start_floors := int(building_data.get("start_floors", 9))
    # Floor zero is the ground floor: the lobby, which is a real plate with its
    # own condition and upkeep, and never a letting.
    state.building.add_floor(0)
    for number in range(1, start_floors + 1):
        state.building.add_floor(number)
    return state


func calendar_year() -> int:
    return start_calendar_year + clock.year - 1


func tenant(tenant_id: String) -> Tenant:
    return tenants.get(tenant_id, null)


func floor(number: int) -> Floor:
    return building.floor(number)


func active_tenants() -> Array:
    var out: Array = []
    for tenant_id in tenants.keys():
        var t: Tenant = tenants[tenant_id]
        if t.is_active():
            out.append(t)
    return out


func vacant_floors() -> Array[Floor]:
    return building.vacant_floors()


func add_ledger(entry: Dictionary) -> void:
    ledger.append(entry)
    while ledger.size() > LEDGER_LIMIT:
        ledger.pop_front()


func to_dict() -> Dictionary:
    var tenant_data: Dictionary = {}
    for tenant_id in tenants.keys():
        tenant_data[tenant_id] = (tenants[tenant_id] as Tenant).to_dict()
    return {
        "version": version,
        "seed_value": seed_value,
        "rng_state": str(rng_state),
        "start_calendar_year": start_calendar_year,
        "clock": clock.to_dict(),
        "money": money,
        "building": building.to_dict(),
        "tenants": tenant_data,
        "archive": archive,
        "ledger": ledger,
        "active_events": active_events,
        "pending": pending,
        "post": post,
        "post_due": post_due,
        "last_post_day": last_post_day,
        "event_last_fired": event_last_fired,
        "next_tenant_id": next_tenant_id,
        "next_event_id": next_event_id,
        "years_in_debt": years_in_debt,
        "reputation": reputation,
        "game_over": game_over,
        "game_over_reason": game_over_reason,
    }


static func from_dict(data: Dictionary) -> StateStore:
    var state := StateStore.new()
    state.version = int(data.get("version", 1))
    state.seed_value = int(data.get("seed_value", 1))
    state.rng_state = int(str(data.get("rng_state", "-1")))
    state.start_calendar_year = int(data.get("start_calendar_year", 1972))
    state.clock = Clock.new()
    state.clock.from_dict(data.get("clock", {}))
    state.money = int(data.get("money", 0))
    state.building = Building.from_dict(data.get("building", {}))
    for tenant_id in data.get("tenants", {}).keys():
        state.tenants[tenant_id] = Tenant.from_dict(data["tenants"][tenant_id])
    state.archive = data.get("archive", [])
    state.ledger = data.get("ledger", [])
    state.active_events = data.get("active_events", [])
    state.pending = data.get("pending", {})
    state.post = data.get("post", [])
    state.post_due = data.get("post_due", [])
    state.last_post_day = int(data.get("last_post_day", -99))
    state.event_last_fired = data.get("event_last_fired", {})
    state.next_tenant_id = int(data.get("next_tenant_id", 1))
    state.next_event_id = int(data.get("next_event_id", 1))
    state.years_in_debt = int(data.get("years_in_debt", 0))
    state.reputation = int(data.get("reputation", 50))
    state.game_over = bool(data.get("game_over", false))
    state.game_over_reason = str(data.get("game_over_reason", ""))
    return state
