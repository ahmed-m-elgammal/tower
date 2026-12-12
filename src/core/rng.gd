class_name GameRng
extends RefCounted
## Deterministic randomness. The only source of chance in the simulation.
## Its state is saved, so a year replays identically from the same seed.

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = 1, state: int = -1) -> void:
    _rng.seed = seed_value
    if state >= 0:
        _rng.state = state


func chance(p: float) -> bool:
    return _rng.randf() < p


func pick_index(count: int) -> int:
    if count <= 1:
        return 0
    return _rng.randi_range(0, count - 1)


func pick(items: Array) -> Variant:
    if items.is_empty():
        return null
    return items[pick_index(items.size())]


func range_i(from_value: int, to_value: int) -> int:
    if to_value <= from_value:
        return from_value
    return _rng.randi_range(from_value, to_value)


func get_state() -> int:
    return _rng.state
