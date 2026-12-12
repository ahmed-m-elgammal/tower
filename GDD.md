# THE TOWER — Game Design Document

Version 0.1 · 12 December 2026
Engine: Godot 4.7.2 (GDScript, Compatibility renderer) · Platforms: Android, iOS · Orientation: portrait
Source: derived from "NEXT STARDEW VALLEY, MOBILE" (the strategy report, 12 Dec 2026), sections 1-14, plus the two visual reference sheets. Where this document and the report disagree, this document wins for implementation and the disagreement is recorded in section 13.

---

## 1. What the game is

You do not play the people. You play the building.

One skyscraper, 14 Kamel Street, as a single vertical column of floors, basement to roof, across sixty in-game years from 1972. Tenants move in, take jobs, fall out with neighbours, have children, grow old and die. The player decides what gets built, who gets in, what the rent is and what the house rules are. The building remembers all of them.

**The hook, one breath:** one column, one thumb, sixty years, and every floor has a life in it.

**The mechanical hook underneath:** every decision costs either money or a floor, never both. That is what makes a management sim readable on six inches: there is one number to weigh per action.

Genre position: the space between SimTower (1994, the vertical sim nobody has replaced), Project Highrise (a desktop interface on a phone), and Tiny Tower (a free-to-play timer machine with no simulation under it). Mobile-first, premium, no ads, no timers, no energy, no accounts, no server.

---

## 2. Player fantasy

You are the landlord, the architect and the historian of one address.

The fantasy is not power. It is **custody**: you are the only continuous consciousness in a building where everybody else passes through. A family grows up in 4B; twenty years later their daughter applies for 9A, and you remember her mother's name, the rent she could not pay in year eleven, and that you let it slide.

Not "I built this". "I kept this." What accumulates is not currency, it is memory, and memory does not run out.

---

## 3. The loop

**Minute to minute.** A floor is empty, or a tenant has a problem. Drag a room from the bottom tray into the gap (studio, shop, workshop, lift), or resolve a complaint with one of two real choices. Rent is due. The lift is failing. Two tenants have stopped speaking.

**A day.** One in-game day: two to eight small decisions, then the day closes and the ledger runs. Rent in, upkeep out, one or two tenant events queued for tomorrow. A three-minute session that is complete in itself.

**A decade.** The building ages, systems wear out, the neighbourhood outside changes. Rents rise. You retrofit or knock through. Tenants' children become tenants. Someone who left in year 8 comes back in year 40 with money and a grudge.

**Time model (implementation).** The clock counts days. `days_per_year` (default 12) days make one in-game year. Year 1 is 1972. The HUD reads `1972 · Day 4`. Pacing constants live in `data/economy.json`, never in scripts.

---

## 4. Mobile UX rules (non-negotiable)

These constrain every screen. A screen that breaks one is wrong even if it looks good.

1. **Portrait only.** The game is a column; the phone's long axis is the game's axis.
2. **The tower is the map and the menu.** There is one screen. Tapping a floor opens a card *over the building*, never a new scene.
3. **One number per floor.** A floor shows one figure: its rent. Not rent plus condition plus occupancy plus mood.
4. **Never more than three live problems on screen.** The simulation queues the rest; the player is never shown a wall of red.
5. **Every visible number is actionable today.** No number on screen that the player cannot act on in this session.
6. **The bottom 20 percent is the thumb arc.** The build tray and the ledger live there. No control above comfortable thumb reach, no long-press menus, no nested screens, no drag beyond reach.
7. **Session shape.** Three minutes is a complete session. Sixty minutes is a complete session. Neither is a truncated version of the other.
8. **Interruption safety.** Autosave on every resolved action. A phone call must never cost a decision.
9. **Onboarding.** First meaningful choice inside 60 seconds, full loop inside five minutes. No tutorial wall.
10. **No timers, no notifications, no streaks, no energy.** Nothing expires while the game is closed. The game never asks to be opened at a time.

Explicitly rejected from the visual reference sheets, which are concept art: the bottom tab bar (Building / Residents / Upgrades / Archive), the coin, heart, crown and happiness-icon economy, and the daily challenge button. The tower itself is the navigation; the only resource is money.

---

## 5. World and tenants

One building, one street, sixty years. The world outside is background pressure, not a map: the neighbourhood changes and the tower has to answer it.

The cast is generated, not authored, and that is the point. Around 120 tenants live in the building at once at full size, drawn from archetype pools with needs, jobs, relationships, grudges and money trouble. They are not dialogue trees. They are a state machine with memory: who they know, what they owe, what they were promised, what they did in year twelve.

**Three things make a generated tenant a person:**

- **A record they reference.** A tenant remembers the eviction, the favour, the noise complaint, and raises it years later in words chosen by what actually happened. Memories are `{year, kind, text}` records attached to the tenant, written by the simulation when something happens to them.
- **A visible relationship.** Relations are a numeric score per tenant pair, shown in the archive, so the social fabric is readable rather than guessed.
- **An ending.** Tenants age, leave, die, and the archive closes their entry with a line. Nothing is deleted: a closed entry stays readable forever.

**The building is a character too.** Floor condition decays. The lift is a real thing that can be upgraded and can fail. The roof leaks. The basement exists.

**Tenant state machine:** `applicant -> active -> (left | evicted | deceased)`. `born_here` tenants can enter later as `returning`. Transitions are resolved only by the simulation, never by a screen.

---

## 6. Progression

Four layers, deliberately not levels. No experience points, no unlock trees, no currencies beyond money.

1. **Building.** Floors, rooms, systems, capacity. The visible curve.
2. **Social.** Reputation with the city, which decides who applies. A well-run building attracts better tenants and harder problems.
3. **Narrative.** The tenant archive: every resident, their years, jobs, feuds, children. Readable as a family history. This is the artifact the player keeps, the equivalent of a Stardew save file.
4. **Mastery.** Challenge buildings on fixed budgets and seeds, scored on tenant happiness per floor per decade. Out of scope for this build, but the seed plus fixed-budget entry point is designed for in `StateStore.new(seed)`.

---

## 7. Failure

Runs can fail, and the failure is attributable. The ledger names the cause in plain words ("Two years in the red: the lift broke in 1981 and never came back") and the archive keeps what happened. A building that goes bankrupt in year 34 still leaves a readable history. Loss that pays out is what keeps the loop honest.

---

## 8. Data model

Everything the player can see or build is data. No content strings, prices, names, event text or timelines in `.gd` files. Schemas are specified in `ARCHITECTURE.md` and the files live in `data/`:

| File | Holds |
|---|---|
| `data/economy.json` | Start year, money, day/year pacing, upkeep, rent index curve, failure thresholds |
| `data/rooms.json` | Room types: studio, shop, workshop, lift; cost, rent, upkeep, capacity, requirements |
| `data/tenant_archetypes.json` | Jobs, age bands, income bands, needs, tags, weights |
| `data/names.json` | First and family name pools (1972 Cairo register) |
| `data/events.json` | Tenant events: conditions, weight, body text, two choices, effects, outcomes |
| `data/timeline.json` | Era markers: rent index, event tags, the neighbourhood's pressure per decade |

---

## 9. Art direction

Target, taken from the two reference sheets: **warm dusk over a brick tower, lit windows, plants on balconies, cream paper UI with rounded corners and gold accents.** The mood is "somebody lives here", not "a spreadsheet with a nice header".

For this build the art is **flat, coded, and swappable**:

- Palette (see `src/ui/ui_theme.gd`, the single source): cream `#F4E9D7`, ink `#2B2521`, soft ink `#6B5F53`, brick `#B2653F`, clay `#D9A66C`, teal `#3E5F5B`, gold `#C08A2E`, olive `#7A7A4E`, panel `#FBF4E7`, alert `#A6402F`, ok `#4E7A55`.
- Flat 2D, architectural elevation: the building is drawn as a stack of floor plates, each room a coloured block with a window grid and a tenant silhouette.
- Chunky readable numerals for rent, money and floor numbers. Type is real type, never an image.
- Generous spacing; nothing smaller than 24 px at 1080 wide.
- Room interiors are tinted by room type, so the building reads at a glance without labels.

The painted look from the reference sheets is the target for key art and the store page later, and drops in over this without a rewrite: art is referenced through theme constants and room tint data, never baked into layout code.

---

## 10. Technical plan

- **Godot 4.7.2**, GDScript only (C# stays out: still experimental on iOS).
- **Compatibility (OpenGL) renderer only**: widest hardware support, right for 2D, the only renderer the iOS simulator supports.
- **Portrait**, 1080 x 2340 reference viewport, `canvas_items` stretch with `expand` aspect.
- **Fully offline**, saves to `user://` as JSON. No server, no accounts.
- **Deterministic simulation**: one seeded `RandomNumberGenerator` per save, its state stored in the save file, so a year can be replayed and tested.
- **Localisation**: English now, Arabic later with an RTL pass. All player-facing strings come from data or a single strings file, so the RTL pass is a data and layout job, not a code rewrite.
- **Targets**: 60 fps on a 2020-era low-end Android phone; install size sane; crash rate under 1% at launch.

---

## 11. Scope of this build (vertical slice)

One building, one column, nine floors at start (growable to thirteen), four room types, one resource, the ledger, the archive. Flat coded art: real type, one colour system, no painted assets.

It must demonstrate, in order:

1. The first meaningful choice arrives inside 60 seconds.
2. A full day closes in under three minutes and leaves the player wanting the next one.
3. A tenant has a name the player can recall unprompted after twenty in-game years. **This is the kill-test.**
4. A failure is readable: run the building into the ground and the ledger says why in plain words.
5. The archive reads as a story, not a log.

Excluded from this build, deliberately: painted art, sound, Arabic, challenge mode, more than one save slot, any store integration, any network.

---

## 12. Anti-manipulation rules

Nothing expires. No login streaks, no limited events, no energy, no push notifications, no rewarded ads, no dark patterns. One price, no ads, no subscriptions. If a feature only works by making the player afraid to stop, it does not ship.

---

## 13. Interpretation log

Decisions taken while turning the report into an implementable document:

1. **Slice size.** The report's section 12 says "40 rooms, 120 tenants"; section 14 says "twelve floors, 40 tenants, four room types". The mockups already shown to Ahmed show nine floors in 1972 and thirteen in 2002. This build uses **nine floors at start, four room types**, with `building.start_floors` in data so the number is a data change, not a code change.
2. **Time compression.** The report describes days and decades but never fixes a ratio. Twelve days per year is chosen so a decade is a few hours of play; it is data (`economy.days_per_year`).
3. **Happiness.** The reference sheets show a single happiness percentage. The report's mastery layer scores "tenant happiness per floor per decade". Happiness is therefore stored per tenant as `mood` and aggregated, not as a global meter in the HUD.
4. **Rent.** The report says "one number per floor"; rent is yearly and paid in daily twelfths so the ledger moves every session while the floor card still shows one legible yearly figure.
5. **The reference sheets' bottom tab bar and currency icons are concept art**, not the shipping UI. See section 4.
6. **Tenant count.** "About 120 at once" is a full-game target; this build starts smaller and is capacity-limited by floors, which is what the report's slice scope asks for.
