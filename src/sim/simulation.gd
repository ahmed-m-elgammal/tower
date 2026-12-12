class_name Simulation
extends RefCounted
## The only code allowed to mutate StateStore. Resolves intents, advances time,
## and hands the actual effects to Effects and Roster. No nodes, no files, no UI.

signal state_changed(reason: StringName)
signal notice(text: String)

var state: StateStore
var registry: DataRegistry
var rng: GameRng
var factory: TenantFactory
var events: EventEngine
var ledger: Ledger
var archive: Archive
var roster: Roster
var effects: Effects


func _init(p_state: StateStore, p_registry: DataRegistry) -> void:
    state = p_state
    registry = p_registry
    rng = GameRng.new(state.seed_value, state.rng_state)
    factory = TenantFactory.new(registry, rng)
    events = EventEngine.new(registry, rng)
    ledger = Ledger.new(registry)
    archive = Archive.new(registry)
    roster = Roster.new(state, registry, rng, factory, archive)
    effects = Effects.new(state, registry, rng, roster)
    roster.notice.connect(func(text: String) -> void: notice.emit(text))
    effects.notice.connect(func(text: String) -> void: notice.emit(text))


## Fills the starting building: a shop at street level, flats above it, and the
## first two problems already waiting. Idempotent.
func populate() -> void:
    if not state.tenants.is_empty():
        return
    var let_floors := int((registry.economy.get("building", {}) as Dictionary).get("start_let_floors", 6))
    for floor in state.building.floors:
        if floor.number < 1:
            # The ground floor is the building's own: built, worn, never let.
            floor.room_id = "lobby"
            floor.rent = 0
            floor.condition = 100
            continue
        if floor.number > let_floors:
            break
        floor.room_id = "shop" if floor.number == 1 else "studio"
        floor.rent = rent_for(floor.room_id, floor.number, 100)
        floor.condition = 100
        var tenant := factory.make_applicant(state, floor)
        if tenant != null:
            roster.move_in(tenant, floor)
    var target := int((registry.economy.get("events", {}) as Dictionary).get("target_live", 2))
    events.open_events(state, target)


## Two people at the door for one empty floor, not one person who was already
## moving in. They differ in what the player can see standing there (job, age,
## household, the rent they offer) and in what is only learned afterwards
## (tenant.hidden), so choosing is a decision and not a formality. Two
## applicants who differ in nothing must not be returned.
func roll_applicants(state: StateStore, floor: Floor, count: int = 2) -> Array:
    var out: Array = []
    var archetypes: Array = []
    var attempts := 0
    while out.size() < count and attempts < count * 12:
        attempts += 1
        var applicant := factory.make_applicant(state, floor)
        if applicant == null:
            break
        if archetypes.has(applicant.archetype_id):
            continue
        archetypes.append(applicant.archetype_id)
        var archetype: Dictionary = registry.archetypes.get(applicant.archetype_id, {})
        # What they can put down each year, against what the room asks. The
        # offer is what they say at the door; the floor's rent stays the floor's.
        var income: Array = archetype.get("income", [floor.rent, floor.rent])
        var affordable := int(round((float(income[0]) + float(income[1])) * 0.5))
        var willingness := factory.rng.range_i(85, 115)
        var offer := int(round(float(mini(affordable, floor.rent)) * float(willingness) / 100.0))
        applicant.offer_rent = maxi(1, offer)
        var trouble := str(archetype.get("money_trouble", ""))
        if trouble != "":
            applicant.hidden.append({"kind": "money_trouble", "text": trouble})
        applicant.hidden.append({"kind": "mood", "value": applicant.mood})
        out.append(applicant)
    # Two people at one door must not be the same silhouette, and whichever
    # figure each ends up with is written down now, so the door and the archive
    # cannot disagree later.
    var taken := {}
    for person in out:
        var applicant: Tenant = person
        if taken.has(applicant.figure):
            applicant.figure = registry.door_figure_next(applicant.figure, applicant.gender)
        taken[applicant.figure] = true
    return out


func rent_for(room_id: String, floor_number: int = 0, condition: int = 100) -> int:
    return Rent.for_room(registry, state, room_id, floor_number, condition)


## Rents are a derived value, never a stored decision: recompute after anything
## that changes the era, the lift or a floor's condition.
func recompute_rents() -> void:
    for floor in state.building.floors:
        if floor.is_built():
            floor.rent = Rent.for_room(registry, state, floor.room_id, floor.number, floor.condition)


## Standing with the city: who wants to live here, and how fast a floor fills.
func reputation_delta(key: String) -> void:
    var deltas: Dictionary = registry.reputation.get("deltas", {})
    var value := int(deltas.get(key, 0))
    if value == 0:
        return
    state.reputation = clampi(
        state.reputation + value,
        int(registry.reputation.get("min", 0)),
        int(registry.reputation.get("max", 100))
    )


## A straight move on reputation, for effects whose weight is content rather
## than a named rule. Clamped to the same bounds as a named delta.
func reputation_shift(amount: int) -> void:
    if amount == 0:
        return
    state.reputation = clampi(
        state.reputation + amount,
        int(registry.reputation.get("min", 0)),
        int(registry.reputation.get("max", 100))
    )


func let_chance() -> float:
    var base := float(registry.reputation.get("let_chance_base", 0.6))
    var per_point := float(registry.reputation.get("let_chance_per_point", 0.01))
    var floor_chance := float(registry.reputation.get("let_chance_floor", 0.02))
    return maxf(floor_chance, base + float(state.reputation - 50) * per_point)


func _day_index() -> int:
    return state.clock.year * maxi(1, state.clock.days_per_year) + state.clock.day


## The one write path. Returns false when the intent is refused.
func resolve(intent: StringName, payload: Dictionary) -> bool:
    var accepted := false
    match intent:
        &"build_room":
            accepted = _intent_build_room(payload)
        &"resolve_event":
            accepted = _intent_resolve_event(payload)
        &"collect_rent":
            accepted = _intent_collect_rent(payload)
        &"end_day":
            accepted = _intent_end_day()
        &"answer_post":
            accepted = _intent_answer_post(payload)
        &"ignore_post":
            accepted = _intent_ignore_post(payload)
        &"admit_tenant":
            accepted = _intent_admit_tenant(payload)
        &"add_floor":
            accepted = _intent_add_floor()
        _:
            accepted = false
    if accepted:
        state.rng_state = rng.get_state()
        state_changed.emit(intent)
    return accepted


func _intent_build_room(payload: Dictionary) -> bool:
    var floor := state.floor(int(payload.get("floor", 0)))
    var room_id := str(payload.get("room_id", ""))
    if floor == null:
        return false
    if floor.is_built():
        notice.emit(registry.fmt("notices.occupied"))
        return false
    var room := registry.room(room_id)
    if room.is_empty():
        return false
    var cost := int(room.get("cost", 0))
    if state.money < cost:
        notice.emit(registry.fmt("notices.no_money"))
        return false
    state.money -= cost
    floor.room_id = room_id
    floor.rent = rent_for(room_id, floor.number, 100)
    floor.condition = 100
    notice.emit(registry.fmt("notices.built", {"floor": floor.number, "room": str(room.get("label", ""))}))
    if bool(room.get("let", false)):
        _call_applicants(floor)
    else:
        recompute_rents()
    return true


## People turn up at the street door. Nobody moves in until the player lets
## one in at that door, so an empty floor is a decision waiting and not a delay.
func _call_applicants(floor: Floor) -> void:
    var people := roll_applicants(state, floor)
    if people.is_empty():
        return
    var stored: Array = []
    for person in people:
        stored.append((person as Tenant).to_dict())
    state.pending[floor.number] = stored
    notice.emit(registry.fmt("notices.applicants_at_door", {
        "count": people.size(), "floor": floor.number,
    }))


func _intent_admit_tenant(payload: Dictionary) -> bool:
    var number := int(payload.get("floor", 0))
    var index := int(payload.get("index", -1))
    var waiting: Array = state.pending.get(number, [])
    if index < 0 or index >= waiting.size():
        return false
    var floor := state.floor(number)
    if floor == null or not floor.is_built():
        return false
    var tenant := Tenant.from_dict(waiting[index])
    waiting.remove_at(index)
    if waiting.is_empty():
        state.pending.erase(number)
    else:
        state.pending[number] = waiting
    tenant.offer_rent = 0
    tenant.floor_number = number
    roster.move_in(tenant, floor)
    # What was only visible once the door opened.
    for fact in tenant.hidden:
        if str(fact.get("kind", "")) == "money_trouble":
            tenant.remember(state.calendar_year(), "learned", str(fact.get("text", "")))
    return true


func _intent_resolve_event(payload: Dictionary) -> bool:
    var event_id := str(payload.get("event_id", ""))
    var index := -1
    for i in range(state.active_events.size()):
        if str(state.active_events[i].get("id", "")) == event_id:
            index = i
            break
    if index < 0:
        return false
    var instance: Dictionary = state.active_events[index]
    var result := events.resolve(state, instance, int(payload.get("choice_index", -1)))
    if not bool(result.get("ok", false)):
        return false
    var cost := int(result.get("cost", 0))
    if cost > 0 and state.money < cost:
        notice.emit(registry.fmt("notices.no_money"))
        return false
    if cost > 0:
        state.money -= cost
        reputation_delta("paid_for_a_problem")
    var choice: Dictionary = result["choice"]
    var tenant := state.tenant(str(instance.get("tenant_id", "")))
    var floor := state.floor(int(instance.get("floor", 0)))
    var refused := cost == 0 and _turns_them_down(choice)
    for effect in choice.get("effects", []):
        effects.apply(effect, tenant, floor)
    if refused:
        reputation_delta("refused_a_problem")
    recompute_rents()
    # Remove by id, not by the index we captured before the effects ran: an effect
    # can close a tenant, and Roster.close prunes that tenant's events out of the
    # array, which makes any earlier index stale.
    var remaining: Array = []
    for other in state.active_events:
        if str(other.get("id", "")) != event_id:
            remaining.append(other)
    state.active_events = remaining
    notice.emit(str(result.get("outcome", "")))
    return true


func floor_cost() -> int:
    var cfg: Dictionary = registry.economy.get("building", {})
    var base := int(cfg.get("floor_cost", 2400))
    var step := int(cfg.get("floor_cost_step", 400))
    var extra := maxi(0, state.building.floors.size() - int(cfg.get("start_floors", 9)) - 1)
    return base + step * extra


func _intent_add_floor() -> bool:
    var cfg: Dictionary = registry.economy.get("building", {})
    var max_floors := int(cfg.get("max_floors", 13))
    if state.building.floors.size() >= max_floors:
        notice.emit(registry.fmt("notices.no_more_floors"))
        return false
    var cost := floor_cost()
    if state.money < cost:
        notice.emit(registry.fmt("notices.no_money"))
        return false
    state.money -= cost
    # Floors run 0..N, so the next one is the current count.
    var number := state.building.floors.size()
    state.building.add_floor(number)
    notice.emit(registry.fmt("notices.floor_added", {"floor": number, "cost": cost}))
    return true


func _intent_collect_rent(payload: Dictionary) -> bool:
    var floor := state.floor(int(payload.get("floor", 0)))
    if floor == null or not floor.is_let():
        return false
    var tenant := state.tenant(floor.tenant_id)
    if tenant == null or tenant.rent_owed <= 0:
        notice.emit(registry.fmt("notices.nothing_to_collect"))
        return false
    var amount := tenant.rent_owed
    state.money += amount
    reputation_delta("rent_collected")
    tenant.rent_owed = 0
    tenant.mood = clampi(tenant.mood - 8, 0, 100)
    tenant.note(state.calendar_year(), registry.fmt("archive.arrears_collected"))
    notice.emit(registry.fmt("notices.rent_collected", {"name": registry.name_text(tenant.name), "amount": amount}))
    return true


func _intent_end_day() -> bool:
    if state.game_over:
        return false
    state.building.step_lift()
    var rolled := state.clock.advance_day()
    ledger.run_day(state)
    _wear_building()
    if rolled:
        _advance_year()
    _maybe_open_events()
    _post_step()
    return true


## The post: one letter at a time, for a household that is already here. A
## letter asks for something. Answering costs money now and buys goodwill;
## ignoring it costs nothing now, which is exactly why it is easy to do, and
## the bill arrives a month later as a memory and a worse room.
func _post_step() -> void:
    var today := _day_index()
    var due: Array = []
    for consequence in state.post_due:
        if int(consequence.get("day", 0)) <= today:
            due.append(consequence)
    for consequence in due:
        state.post_due.erase(consequence)
        var floor := state.floor(int(consequence.get("floor", 0)))
        var tenant := state.tenant(str(consequence.get("tenant_id", "")))
        if floor == null or tenant == null or not tenant.is_active():
            continue
        floor.condition = clampi(floor.condition + int(consequence.get("condition", 0)), 0, 100)
        tenant.mood = clampi(tenant.mood + int(consequence.get("mood", 0)), 0, 100)
        reputation_shift(int(consequence.get("reputation", 0)))
        tenant.remember(state.calendar_year(), "unanswered", str(consequence.get("text", "")))
        notice.emit(registry.fmt("notices.post_consequence", {"name": registry.name_text(tenant.name), "text": str(consequence.get("text", ""))}))
    var cfg: Dictionary = registry.post.get("arrival", {})
    if today - state.last_post_day < int(cfg.get("min_days_between", 8)):
        return
    if today < int(cfg.get("first_letter_after_day", 2)):
        return
    if rng.range_i(1, 100) > int(round(float(cfg.get("chance_per_day", 0.35)) * 100.0)):
        return
    var candidates: Array = []
    for tenant in state.active_tenants():
        var floor := state.floor(tenant.floor_number)
        if floor == null or _post_on(floor.number) != null:
            continue
        candidates.append(tenant)
    if candidates.is_empty():
        return
    var tenant: Tenant = rng.pick(candidates)
    var kinds: Array = registry.post.get("kinds", [])
    if kinds.is_empty():
        return
    var kind: Dictionary = kinds[0]
    state.post.append({
        "floor": tenant.floor_number, "tenant_id": tenant.id, "kind": str(kind.get("id", "")),
        "opened_day": today, "year": state.calendar_year(),
    })
    # The consequence is on the calendar from the moment the letter lands, not
    # from the moment the player declines it. Ignoring has to be the thing he
    # did not do, so it cannot be an intent the UI fires.
    _schedule_post_consequence(tenant, kind, today)
    state.last_post_day = today
    notice.emit(registry.fmt("notices.post_arrived", {"floor": tenant.floor_number}))


## The letter in a floor's box, or null.
func _post_on(floor_number: int) -> Variant:
    for letter in state.post:
        if int(letter.get("floor", 0)) == floor_number:
            return letter
    return null


func _schedule_post_consequence(tenant: Tenant, kind: Dictionary, today: int) -> void:
    var ignore: Dictionary = kind.get("ignore", {})
    var floor := state.floor(tenant.floor_number)
    var room_label := ""
    if floor != null:
        room_label = str(registry.room(floor.room_id).get("label", "")).to_lower()
    state.post_due.append({
        "day": today + int(ignore.get("delay_days", 30)),
        "floor": tenant.floor_number, "tenant_id": tenant.id,
        "mood": int(ignore.get("mood", 0)), "reputation": int(ignore.get("reputation", 0)),
        "condition": int(ignore.get("condition", 0)),
        # The memory is read years later, so it is stored in the language the
        # player is playing in rather than translated at the point of reading.
        # Finished here, not at read time: a record written in 1979 should not
        # change its wording because the player switched language in 1985.
        "text": registry.localized(ignore, "text").replace("{room}", room_label),
    })


func _cancel_post_consequence(floor_number: int) -> void:
    var kept: Array = []
    for consequence in state.post_due:
        if int(consequence.get("floor", 0)) != floor_number:
            kept.append(consequence)
    state.post_due = kept


func _intent_answer_post(payload: Dictionary) -> bool:
    var number := int(payload.get("floor", 0))
    var letter: Variant = _post_on(number)
    if letter == null:
        return false
    var kind := _post_kind(str(letter.get("kind", "")))
    var chosen := _post_answer(kind, str(payload.get("answer", "")))
    if chosen.is_empty():
        return false
    var cost := int(chosen.get("cost", 0))
    if state.money < cost:
        notice.emit(registry.fmt("notices.no_money"))
        return false
    state.money -= cost
    state.post.erase(letter)
    # Answering is the only thing that takes the bill off the calendar.
    _cancel_post_consequence(number)
    var floor := state.floor(number)
    var tenant := state.tenant(str(letter.get("tenant_id", "")))
    var answer: Dictionary = chosen
    if floor != null:
        floor.condition = clampi(floor.condition + int(answer.get("condition", 0)), 0, 100)
    if tenant != null:
        tenant.mood = clampi(tenant.mood + int(answer.get("mood", 0)), 0, 100)
        tenant.remember(state.calendar_year(), "answered", registry.localized(chosen, "outcome"))
    reputation_shift(int(answer.get("reputation", 0)))
    return true


func _intent_ignore_post(payload: Dictionary) -> bool:
    var number := int(payload.get("floor", 0))
    var letter: Variant = _post_on(number)
    if letter == null:
        return false
    # Taking the letter out of the box without answering it changes nothing:
    # the consequence was scheduled when the letter arrived, and only answering
    # cancels it. This intent exists so that clearing the paper away is a thing
    # the UI can do without inventing a decision, and it is deliberately a
    # no-op. Do not make it schedule anything: if it did, ignoring would become
    # a tap, and the whole mechanic is that it is the tap he did not make.
    state.post.erase(letter)
    return true


func _post_answer(kind: Dictionary, answer_id: String) -> Dictionary:
    for answer in kind.get("answers", []):
        if str(answer.get("id", "")) == answer_id:
            return answer
    return {}


func _post_kind(kind_id: String) -> Dictionary:
    for kind in registry.post.get("kinds", []):
        if str(kind.get("id", "")) == kind_id:
            return kind
    return {}


func _wear_building() -> void:
    var decay := int((registry.economy.get("tenant", {}) as Dictionary).get("condition_decay_per_day", 1))
    for floor in state.building.floors:
        if floor.is_built():
            floor.condition = clampi(floor.condition - decay, 0, 100)
    var grace := int(registry.reputation.get("ignored_event_days", 6))
    var today := _day_index()
    for instance in state.active_events:
        if today - int(instance.get("opened_day", today)) >= grace:
            reputation_delta("problem_ignored_per_day")
    if Rent.has_lift(registry, state):
        var before := state.building.lift_condition
        state.building.set_system("lift_condition", before - 1)
        if before >= Rent.LIFT_MIN_CONDITION and state.building.lift_condition < Rent.LIFT_MIN_CONDITION:
            recompute_rents()
            notice.emit(registry.fmt("notices.lift_broken"))
    state.building.set_system("roof_condition", state.building.roof_condition - 1)


func _advance_year() -> void:
    var cfg: Dictionary = registry.economy.get("tenant", {})
    var year := state.calendar_year()
    var ids: Array = []
    for tenant in state.active_tenants():
        ids.append(tenant.id)
    for tenant_id in ids:
        var tenant := state.tenant(str(tenant_id))
        if tenant == null or not tenant.is_active():
            continue
        tenant.age += 1
        var drift := rng.range_i(-3, 3) + int(cfg.get("mood_drift", 0))
        if tenant.rent_owed > 0:
            drift -= 1
        tenant.mood = clampi(tenant.mood + drift, 0, 100)
        var floor := state.floor(tenant.floor_number)
        var leave_owed := int(cfg.get("leave_rent_owed_years", 2)) * maxi(1, floor.rent if floor != null else 0)
        if tenant.age >= int(cfg.get("death_age", 82)):
            roster.close(tenant, floor, "deceased")
        elif tenant.mood < int(cfg.get("leave_mood", 18)) or tenant.rent_owed >= leave_owed:
            roster.close(tenant, floor, "left")
    _let_empty_floors()
    recompute_rents()
    _check_failure()
    notice.emit(registry.fmt("notices.year_closed", {"year": year}))


func _let_empty_floors() -> void:
    for floor in state.building.floors:
        if floor.is_let() or not floor.is_built():
            continue
        if not bool(registry.room(floor.room_id).get("let", false)):
            continue
        if rng.chance(let_chance()):
            var tenant := factory.make_applicant(state, floor)
            if tenant != null:
                roster.move_in(tenant, floor)


func _check_failure() -> void:
    var cfg: Dictionary = registry.economy.get("failure", {})
    if state.money <= int(cfg.get("debt_limit", -1500)):
        state.years_in_debt += 1
    else:
        state.years_in_debt = 0
    if state.years_in_debt >= int(cfg.get("years_in_debt", 2)) and not state.game_over:
        state.game_over = true
        state.game_over_reason = registry.fmt("notices.failure", {
            "year": state.calendar_year(), "money": state.money,
        })


func _maybe_open_events() -> void:
    var cfg: Dictionary = registry.economy.get("events", {})
    var live := state.active_events.size()
    var target := int(cfg.get("target_live", 2))
    var max_live := int(cfg.get("max_live", 3))
    if live >= target:
        return
    if not rng.chance(float(cfg.get("open_chance_per_day", 0.85))):
        return
    events.open_events(state, mini(target - live, max_live - live))


## A choice that tells the tenant to live with it: no price, and a real drop in mood.
func _turns_them_down(choice: Dictionary) -> bool:
    for effect in choice.get("effects", []):
        if str(effect.get("op", "")) == "mood" and int(effect.get("value", 0)) <= -8:
            return true
    return false
