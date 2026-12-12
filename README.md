# THE TOWER

A portrait building sim for Android and iOS. You play the skyscraper, not the people: floors, four room types, sixty years of tenants passing through one address.

Godot 4.7.2 · GDScript · Compatibility renderer · offline, no accounts, no timers.

## Run it

    godot --path . --editor      # open in the editor
    godot --path .               # play (portrait window)

## Test it

    godot --headless --path . --script res://tests/run_tests.gd

Exit code 0 means every test passed. The runner prints one line per test.

## Where things are

| Path | What |
|---|---|
| `GDD.md` | The design document. Source of truth for behaviour. |
| `ARCHITECTURE.md` | Layer boundaries, interfaces, data schemas, the rules subsystem agents follow. |
| `data/` | All content: rooms, tenants, events, names, economy, timeline. JSON only. |
| `src/core/` | Clock, RNG, state store, event bus, save/load, the `Game` composition root. |
| `src/sim/` | Tenant state machine, events, relationships, memory, ledger, archive. |
| `src/ui/` | Screens. Read state, emit intents, never mutate simulation state. |
| `tests/` | Headless test suite. |

## Rules for contributors

Read `ARCHITECTURE.md` first. Short version: no content in code, no god scripts, screens emit intents, only the simulation mutates state, and every year must be replayable from its seed.
