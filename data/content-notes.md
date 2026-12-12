# Content notes

Everything in this directory is data. No script in `src/` may need to change to add a room, an event, an archetype, a name, an era or a string.

## What is here

| File | Holds |
|---|---|
| `economy.json` | Start year, money, pacing, failure thresholds (owned by the simulation agent) |
| `rooms.json` | Four room types, their tints, tags and Arabic labels |
| `tenant_archetypes.json` | 39 jobs from a Cairo building, 1972 onwards |
| `names.json` | 64 male, 64 female, 78 family names |
| `events.json` | 137 tenant events across six eras |
| `timeline.json` | Seven eras from 1972 to 2028: rent index, neighbourhood pressure, event tags |
| `strings.json` | Every player-facing string that is not event text |
| `strings.ar.json` | The Arabic mirror of `strings.json`, same keys, same placeholders |

`tests/content_check.gd` proves the shape of all of it. Run it with:

```
godot --headless --path . --script res://tests/content_check.gd
```

It is a separate script on purpose: the rule suite in `run_tests.gd` belongs to the testing agent, and folding these checks into it is that agent's call.

## Events

Each event is a small human situation, not a generic mishap. The rules the content follows:

- **Every event with a tenant leaves a memory.** The memory is what the tenant card and the archive show years later, and it is what the callback events quote. Memory text is written to be read alone, on a card, with no context: "The rent waited the year nobody went to work."
- **Memory kinds** are `favour`, `grudge`, `loss`, `promise`, `shame`, `pride`, `family`, `work`, `neighbour`, plus `move_in` and `return`, which the tenant factory writes itself. A callback event that wants a kind the factory never writes will never fire.
- **Era gating is the rotation.** `min_calendar_year` and `max_calendar_year` keep an event out of the decades it does not belong to, so the pool changes under the player instead of repeating. A 1973 blackout event cannot appear in 2019.
- **Costs scale with the era.** A repair in 1975 costs tens of pounds; the same repair in 2025 costs hundreds. `rent_index` in `timeline.json` is the scale to follow.
- **A choice that spends money puts the price in `cost`, never in a `money` effect.** `cost` is checked against the purse before the choice is accepted. A `money` effect is for money that moves without being a price: a fine received, a share paid in.
- **Vacancy events have no tenant**, so `memory`, `history`, `mood`, `relation` and `rent_owed` effects do nothing on them, and `{name}` renders empty. Use `convert_room`, `money`, `building`, `let_returning_tenant` and `notice` instead.
- **`{name}`, `{floor}`, `{year}`, `{memory}`, `{memory_year}`** are the only placeholders. Anything else is a content bug and `content_check.gd` fails on it.

### Callback events

An event can be aimed at a tenant's own record, which is how a decision comes back years later:

```json
"requires": {"tenant": true, "memory_kind": ["favour"], "memory_min_age": 4}
"body": "{name} on floor {floor} has not forgotten {memory_year}: {memory} ..."
```

`memory_kind` accepts a list; `memory_min_age` is the minimum age of the memory in years, and 2 or more is the useful range. The engine passes the most recent qualifying memory to `{memory}` and its year to `{memory_year}`. Twelve such events are in `events.json`, one for each kind the game writes.

## Arabic

`strings.ar.json` carries the whole chrome: notices, archive closing lines and screen labels, in Egyptian Arabic rather than a word-for-word translation of the English. `rooms.json`, `tenant_archetypes.json` (as `job_ar`) and `timeline.json` (as `label_ar`, `note_ar`) carry their own short Arabic fields inline.

Not translated yet, deliberately:

- **Event text.** 137 events × four strings is a translation pass of its own, and the game ships in English first (GDD section 11 excludes Arabic from this build). The shape is settled: `events.ar.json` keyed by event id, each value `{title, body, choices: [{label, outcome}]}` with the same placeholders and the same number of choices as the English. `content_check.gd` should then assert that the two files cover the same ids and the same choice counts.
- **Memories.** A memory is written into the save as prose, so an Arabic body quoting `{memory}` would quote an English sentence. Localising memories needs the record to carry a key alongside its text (`{year, kind, key}`), and the card and archive to resolve the key. That is a `src/sim/tenant.gd` and save-format change, not a data one.

## Right-to-left notes for the UI

- Mirror text containers and horizontal lists, not the building. The tower, its floors and its windows stay as drawn: the column is the map, and the lift still goes up.
- Floor rows read right to left: floor number on the right, room in the middle, rent on the left.
- Punctuation is Arabic: `،` for the comma and `؟` for the question mark. No em dashes anywhere in either language.
- Digits stay Western (0-9), as on Egyptian phones and signage. Do not convert to Arabic-Indic digits.
- Money is `E£ 260` in English and `260 ج.م` in Arabic. If the layout builds the string, put the unit after the number in the Arabic pass.
- Where a line mixes Arabic with a Latin run (a name typed in Latin letters), wrap the Latin run in U+200E so it keeps its order.
- The English faces (DM Serif Display, Lato) carry no Arabic glyphs. An Arabic face under the OFL is needed: Cairo, IBM Plex Sans Arabic or Noto Naskh Arabic, recorded in `assets/fonts/README.md` like the other two.
- Arabic needs about ten percent more line height at the same size. Check the event card and the tenant card first; they are the tightest text on screen.
- In Godot, set `Control.layout_direction` to `LAYOUT_DIRECTION_RTL` on the root when the locale is `ar-EG` and set the locale through `TranslationServer`. Anchor and container layouts mirror themselves; anything placed with raw pixel offsets does not, and has to be flipped by hand.

## String keys

The UI addresses a string by its dotted path, and `DataRegistry.raw_string` walks the tree one segment at a time, so `ui.row.empty` is `strings.ui.row.empty`. Blocks are therefore nested, not flat, and adding a block needs no code.

The keys the UI asked for, with the placeholders each one takes. Anything not listed takes no placeholder and the caller passes nothing.

| Key | Placeholder |
|---|---|
| `ui.row.empty` | none |
| `ui.row.empty_hint` | none |
| `ui.row.per_year` | `{amount}` |
| `ui.row.problem` | none |
| `ui.row.to_let` | none |
| `ui.row.owes` | `{amount}` |
| `ui.row.room_empty` | none |
| `ui.hud.per_day` | `{amount}` |
| `ui.hud.year` | `{year}` |
| `ui.tray.rent_in` | `{amount}` |
| `ui.tray.upkeep` | `{amount}` |
| `ui.tray.today` | `{amount}` |
| `ui.tray.pick_floor` | none |
| `ui.room.rents` | `{amount}` |
| `ui.room.no_tenant` | none |
| `ui.card.paid_up` | none |
| `ui.card.floor_line` | `{floor}`, `{years}` |
| `ui.card.pinned` | none |
| `ui.event.later` | none |
| `ui.event.counter` | `{index}`, `{count}` |
| `ui.event.no_money` | none |
| `ui.archive.title` | none |
| `ui.archive.count` | `{here}`, `{gone}` |
| `ui.archive.rule` | none |
| `ui.game_over.title` | none |
| `ui.game_over.again` | none |

**Two keys changed shape, and one call site has to change with them.** `ui.archive` and `ui.game_over` used to be plain strings; they are blocks now so that `ui.archive.title` and `ui.game_over.again` can exist underneath them. `src/ui/tower_screen.gd` still asks for `fmt("ui.game_over")`, which now returns a dictionary rather than a sentence, so it has to ask for `ui.game_over.title`. Nothing else in `src/` reads either key. `ui.new_game` is untouched, so the button on the game-over card keeps working.

## Adding content later

1. Add the record to the file that owns it, with its Arabic field if it has one.
2. If it needs a rule the engine does not have, that is an architecture change: `ARCHITECTURE.md` first, then the simulation, then the data.
3. Run `content_check.gd`. It fails on an unknown placeholder, an unreachable event, an unknown memory kind, a missing memory, a thin era, or a name pool too small to keep names apart.
