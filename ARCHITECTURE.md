# ARCHITECTURE — THE TOWER

This document is the contract. A subsystem agent builds against these interfaces and does not change them without updating this file in the same commit.

## 1. The four layers

```
                    data/  (JSON content, no code)
                       |
   core  ──────────────┼──────────────  sim
   clock, rng,         |                tenant state machine, events,
   state store,        |                relationships, memory, ledger, archive
   save/load, bus      |
                       |
                    ui/  (screens: read state, emit intents)
```

| Layer | Directory | Owns | May not |
|---|---|---|---|
| **Content** | `data/` | Every room, archetype, name, event, price, era, and player-facing string | Contain code, or reference a scene |
| **Core** | `src/core/` | Clock, RNG, `StateStore` (the single state), `SaveManager`, `EventBus`, the `Game` composition root | Contain game rules or know about UI nodes |
| **Simulation** | `src/sim/` | All rules: what happens when a day ends, a floor is built, an event resolves, a tenant ages | Touch files, nodes, or the event bus |
| **Presentation** | `src/ui/` | Drawing state, capturing taps, emitting intents | Mutate state, or read `user://` |

Dependency direction is one way: `ui -> core -> sim -> core(data types) -> data`. The simulation never imports a UI script. The UI never calls a simulation method: it emits an intent.

## 2. One state store, one bus

**`StateStore`** (`src/core/state_store.gd`) is the only mutable game state. Nothing else holds a copy. Fields: `seed_value`, `rng_state`, `clock`, `money`, `building`, `tenants`, `archive`, `ledger`, `active_events`, `next_tenant_id`, `next_event_id`, `years_in_debt`, `game_over`.

**`EventBus`** (`src/core/event_bus.gd`, autoload `Bus`) carries two kinds of message:

```gdscript
signal intent_emitted(intent: StringName, payload: Dictionary)   # ui -> sim, the only write path
signal state_changed(reason: StringName)                         # sim -> ui, redraw
signal notice(text: String)                                      # one-line player feedback
signal year_advanced(calendar_year: int)
```

Screens call `Bus.emit_intent(&"build_room", {"floor": 4, "room_id": "studio"})`. `Game` forwards every intent to `Simulation.resolve()`, which is the only code that mutates `StateStore`. When the simulation is done it emits `state_changed`; `Game` then autosaves and the screens redraw.

### The intent contract

| Intent | Payload | Resolved by |
|---|---|---|
| `build_room` | `{floor: int, room_id: String}` | Builds an empty floor, deducts the cost, lets it if a tenant applies |
| `resolve_event` | `{event_id: String, choice_index: int}` | Applies the chosen effects, records it in the tenant's history, closes the event |
| `collect_rent` | `{floor: int}` | Collects arrears from a tenant, at a mood cost |
| `end_day` | `{}` | Advances the clock, runs the ledger, opens events, ages the building |
| `add_floor` | `{}` | Adds one floor to the frame, at the escalating cost in `economy.building` |
| `new_game` | `{seed: int}` | Rebuilds the state from data |

`resolve()` returns `bool`: true if the intent was accepted. A refused intent (not enough money, floor occupied, stale event) emits `notice` and changes nothing. UI treats false as "the tap did nothing" and never needs its own rule copy.

## 3. Determinism

One `RandomNumberGenerator` per save, wrapped in `GameRng` (`src/core/rng.gd`), seeded from `StateStore.seed_value`. After every resolved intent the simulation writes `rng.state` back into `StateStore.rng_state`, and the save file stores it. Loading restores the generator exactly, so a year replays identically from the same seed. **Rule: no `randi()`, `randf()` or `Time` in the simulation.** All randomness goes through `GameRng`, all time through `Clock`.

## 4. Data schemas

All files are UTF-8 JSON under `data/`. `DataRegistry` (`src/data/data_registry.gd`) loads and validates them at boot; `load_all()` returns an error code and `validate()` returns a list of human-readable problems (bad references, missing fields). A data file that fails validation stops the game with a message, never a silent default.

**`economy.json`**
```jsonc
{
  "start_calendar_year": 1972,      // year 1 on the clock
  "start_money": 4200,              // pounds
  "currency": "E£",
  "days_per_year": 12,              // clock compression
  "building": {"name": "14 Kamel Street", "start_floors": 9, "max_floors": 13, "start_let_floors": 6},
  "upkeep_per_floor_per_day": 6,
  "tenant": {"leave_mood": 18, "leave_rent_owed_years": 2, "death_age": 82,
             "child_min_years_in_building": 8, "child_chance": 0.25, "mood_drift": 1,
             "condition_decay_per_day": 1},
  "failure": {"debt_limit": -1500, "years_in_debt": 2},
  "events": {"target_live": 2, "max_live": 3, "open_chance_per_day": 0.85},
  "save": {"file": "user://tower_save.json", "version": 1}
}
```

**`rooms.json`** — array of room types:
```jsonc
{"id": "studio", "label": "Studio", "short": "Flat", "cost": 900, "base_rent": 260,
 "upkeep": 4, "capacity": 1, "let": true, "tint": "#D9A66C", "tags": ["home"],
 "description": "One room, one window, one family."}
```
`let: true` means the room can hold a tenant; `let: false` marks a system (the lift).

**`tenant_archetypes.json`** — array:
```jsonc
{"id": "taxi_driver", "job": "Taxi driver", "age_min": 24, "age_max": 58,
 "income": [220, 340], "mood_bias": 2, "needs": ["sleep", "money"],
 "tags": ["home", "trade"], "weight": 3}
```
`tags` must overlap the room's tags for the archetype to apply for it.

**`names.json`** — `{"first_male": [...], "first_female": [...], "family": [...]}`.

**`timeline.json`** — `{"eras": [{"from_calendar_year": 1972, "label": "...", "rent_index": 1.0, "note": "..."}]}`. The era with the highest `from_calendar_year` at or below the current year supplies the rent index.

**`events.json`** — array:
```jsonc
{"id": "ceiling_leak", "title": "The ceiling is wet",
 "body": "{name} on {floor} says the ceiling above the kitchen has been wet since Tuesday.",
 "weight": 3,
 "requires": {"tenant": true, "min_floor": 2, "room_tags": ["home"],
              "min_years_in_building": 0, "min_calendar_year": 0, "vacancy": false},
 "choices": [
   {"label": "Send a plumber", "cost": 140, "outcome": "Fixed the same week.",
    "effects": [{"op": "money", "value": -140}, {"op": "mood", "value": 8},
                {"op": "memory", "kind": "favour", "text": "..."},
                {"op": "history", "text": "..."}]}]}
```
`{name}`, `{floor}`, `{year}`, `{memory}`, `{memory_year}` in `body` and `outcome` are filled from the event's tenant, floor and the memory that made it eligible.

Extra requirement keys, used by the memory and system events:

| Key | Meaning |
|---|---|
| `has_system` | a floor holds a room whose `system` equals this value (e.g. `lift`) |
| `memory_kind` | the tenant must hold a memory of one of these kinds (`favour`, `grudge`, `move_in`, `return`) |
| `memory_min_age` | that memory must be at least this many years old, so a decision comes back years later |

The selected memory is passed to the body as `{memory}`, which is how a tenant raises something the player actually did.

**Effect ops** (the whole vocabulary; new ops are an architecture change):

| op | fields | effect |
|---|---|---|
| `money` | `value` | adds to the player's money |
| `mood` | `value` | tenant mood, clamped 0-100 |
| `rent_owed` | `value` | adds arrears |
| `condition` | `value` | floor condition, clamped 0-100 |
| `building` | `target`, `value` | `lift_condition` or `roof_condition`, clamped 0-100 |
| `memory` | `kind`, `text` | writes a memory the tenant can reference later |
| `history` | `text` | writes a dated line into the tenant's record |
| `relation` | `other`, `value` | `other` is `upstairs`, `downstairs`, `neighbour` or a tenant id |
| `vacate_chance` | `value` | probability the tenant leaves now |
| `convert_room` | `value` | turns the floor into that room id |
| `let_returning_tenant` | `value` | fills a vacant floor with a child of the building |
| `notice` | `text` | a one-line player message, no state change |

**`strings.json`** — every player-facing string that is not event text: notice templates, archive closing lines, screen labels. Keys are addressed as `DataRegistry.fmt("notices.moved_in", {"name": ...})`.

## 5. Simulation modules

| Script | Responsibility | Public API |
|---|---|---|
| `simulation.gd` | The only mutator. Owns the day and year tick, intent resolution, effect application | `_init(state, registry)`, `resolve(intent, payload) -> bool`, `populate()`, signals `state_changed`, `notice` |
| `tenant_factory.gd` | Makes applicants and returning children from archetype pools | `make_applicant(state, floor) -> Tenant`, `make_returning(state, floor, parent) -> Tenant` |
| `event_engine.gd` | Selects events that fit the state, templates their text, reports effects | `open_events(state, max_new) -> Array`, `resolve(state, instance, choice_index) -> Dictionary` |
| `ledger.gd` | Rent in, upkeep out, one line per day | `run_day(state) -> Dictionary` |
| `archive.gd` | Closes an entry when a tenant leaves, is evicted or dies | `close_entry(state, tenant, reason) -> Dictionary` |
| `rent.gd` | The one rent rule: era index, a working lift below the floor (+12%), a floor in poor condition (-20%) | `Rent.for_room(registry, state, room_id, floor, condition) -> int`, `Rent.has_lift`, `Rent.lift_serves` |

Rent is **derived, never stored as a decision**: `Simulation.recompute_rents()` runs after a system room is built, after any event resolves, and on every year rollover. A broken lift (condition under 40) drops the premium on every floor above it until it is repaired.

`Tenant` (`src/sim/tenant.gd`) is a plain data object: `id, name, age, job, archetype_id, floor_number, moved_in_year, rent_owed, mood, status, origin, parent_id, memories, relations, history`. Methods `remember(year, kind, text)`, `note(year, text)`, `to_dict()`, `from_dict()`.

`Floor` (`src/sim/floor.gd`): `number, room_id, tenant_id, rent, condition, issue`. `Building` (`src/sim/building.gd`): `name, floors, lift_condition, roof_condition`.

## 6. Save format

One JSON file at `user://tower_save.json`, written by `SaveManager` (`src/core/save_manager.gd`) on every resolved intent and every closed card:

```jsonc
{"version": 1, "saved_at": 1234.5, "state": { ...StateStore.to_dict()... }}
```
`StateStore.to_dict()` is the whole save contract: change it and bump `version`. Loading a save with an older version is a migration job, not a silent best-effort parse.

## 7. Rules a subsystem agent must follow

1. **Content is data.** If you are typing a room name, a price, a year, an event line or a player-facing label into a `.gd` file, stop: it belongs in `data/`.
2. **No god scripts.** A script over ~250 lines is doing two jobs. Split it. The simulation file resolves intents and applies effects; it does not generate names, pick events, or format the ledger.
3. **The UI never mutates.** No `state.money -= x` in `src/ui/`. Emit an intent, then wait for `state_changed`.
4. **The simulation never renders.** No `Node`, no `queue_redraw`, no file access in `src/sim/`.
5. **Determinism is a test, not an intention.** Any new randomness goes through `GameRng`; any new time through `Clock`. The determinism test must stay green.
6. **Every new system ships with a headless test** in `tests/` that proves the rule, not the code path.
7. **Adding content is a data change plus, at most, one new effect op.** Adding a room, an event or an archetype must not touch a script.
8. **Public interfaces change only with this file.** If an agent needs a new intent, it adds the row above and the handler in the same commit.
9. **One commit, one subsystem.** Commit messages name the layer: `sim:`, `ui:`, `data:`, `core:`, `test:`, `docs:`.

## 8. Test suite

`godot --headless --path . --script res://tests/run_tests.gd`

| Test | Proves |
|---|---|
| `test_clock_advances_a_year` | `days_per_year` days roll the calendar year over once |
| `test_tenant_ages_and_leaves` | a tenant ages each year and can leave when the rules say so |
| `test_event_resolves_and_records` | an event's choice applies its effects and lands in the tenant's history and memory |
| `test_save_round_trips` | `to_dict` / `from_dict` reproduce money, tenants, events and RNG state |
| `test_determinism` | two simulations from the same seed produce identical state after N days |
| `test_data_validates` | every data file parses and every cross-reference resolves |
| `test_build_and_autosave_flow` | building a floor deducts money, lets it, and survives a save/load |
| `test_cannot_build_on_a_taken_floor` | a built floor refuses a second room and costs nothing |
| `test_state_consistency` | floors, tenants, archive and live events always describe the same building |
| `test_lift_changes_rents` | a lift raises rents above it, a broken lift takes the premium away, a repair restores it |
| `test_add_floor` | the frame grows, the cost escalates, the save keeps it, and max_floors is a wall |
| `test_memory_surfaces_years_later` | a six-year-old favour makes a tenant eligible and is quoted in the event body |
