# Subsystem briefs for parallel agents

Six work packages that can run at the same time against `ARCHITECTURE.md`. Each brief names what the agent owns, what it may read, what it must not touch, and the test that proves it is done. The contract is fixed: if a brief needs a new intent, an effect op or a schema field, that agent edits `ARCHITECTURE.md` in the same commit and says so in the PR.

Rules for every agent, without exception:

1. Content is data. No room, price, year, name, event line or player-facing label in a `.gd` file.
2. No file over ~250 lines. If a script is doing two jobs, split it.
3. `src/ui/` never mutates state; `src/sim/` never touches nodes, files or `user://`.
4. Randomness only through `GameRng`; time only through `Clock`. The determinism test must stay green.
5. Every package ships headless tests in `tests/` and keeps `godot --headless --path . --script res://tests/run_tests.gd` at zero failures.

---

## 1. Architecture and platform

**Owns:** `project.godot`, `src/core/`, `.github/workflows/`, export configuration, save migration.

**Scope now:** export presets for Android (AAB, min SDK 24, target 36) and iOS (project files only, signing left to the machine that has the certificates); a save migration path when `StateStore.to_dict()` changes; a second save slot behind the same `SaveManager`; frame-budget checks on a low-end profile.

**Must not touch:** `data/` schemas without a migration note, or the intent list.

**Done when:** a release build opens on a device or emulator at 60 fps on the tower screen, a v1 save loads into a v2 build, and CI still runs the suite.

---

## 2. Simulation and economy

**Owns:** `src/sim/simulation.gd`, `src/sim/ledger.gd`, `src/sim/effects.gd`, the `economy.json` numbers.

**Scope now:** the lift as a real system (a lift room that raises rents on floors above it, wears out, and fails); the day ledger reading in plain words; the failure reason naming its cause; rent index by era already exists and should drive shop rents differently from flats.

**Must not touch:** event text, tenant names, or UI layout.

**Done when:** headless tests prove a lift changes rent on floors above it, a broken lift is visible in the ledger line, and a run driven into the ground produces a reason string that names a real cause.

---

## 3. Tenants and memory

**Owns:** `src/sim/tenant.gd`, `src/sim/tenant_factory.gd`, `src/sim/roster.gd`, `data/tenant_archetypes.json`, `data/names.json`.

**Scope now:** the kill-test system. Memories that are raised years later in words chosen by what happened; relationships that form from shared floors and events; children of the building applying later; deaths and departures that close an entry with a line that reads like a life, not a log.

**Must not touch:** the intent list or the ledger.

**Done when:** a headless test simulates twenty years and finds at least one tenant whose record contains a memory older than ten years that is referenced again, and the archive entry for a departed tenant contains a closing line plus at least three dated history lines.

---

## 4. Mobile UI and UX

**Owns:** `src/ui/`, `src/main.tscn`.

**Scope now:** the build gesture (drag a room from the tray into a floor, with the tap-tap path kept as the fallback), the event card queue when more than one problem is live, the archive as a readable family history, the game-over card, and a first-run moment that gets to a real choice inside 60 seconds.

**Must not touch:** `StateStore`, `Simulation`, or any number the simulation computes.

**Done when:** every screen at 1080x2340 passes the rules in `GDD.md` section 4, and a screenshot of each state is committed under `docs/screenshots/`.

---

## 5. World and art direction

**Owns:** `src/ui/ui_theme.gd`, `assets/`, room tints in `data/rooms.json`.

**Scope now:** move the flat coded look toward the reference sheets: warmer light, plants and furniture silhouettes inside rooms, a street level under floor 1, a roof that changes with the era. Painted or generated art drops in through the theme and room tints, never through layout code.

**Must not touch:** layout constants in the screens, or any simulation file.

**Done when:** the tower screen reads as a building at a glance without labels, the 1972 and 2002 states are distinguishable by art alone, and every asset has its licence recorded in `assets/`.

---

## 6. Testing and quality

**Owns:** `tests/`, `.github/workflows/tests.yml`.

**Scope now:** the rule-level tests already in place, plus a twenty-year soak test, a save-corruption test, a data-validation test that fails on a broken reference, and a determinism test that compares two runs across a save/load boundary.

**Must not touch:** production code, except to report a failing rule to its owner.

**Done when:** the suite runs in under 30 seconds headless, covers every rule in `GDD.md` sections 3-7, and CI is green on every push.
