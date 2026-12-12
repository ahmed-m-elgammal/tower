class_name Building
extends RefCounted
## The column. A list of floor plates plus the systems the building owns.

var name: String = ""
var floors: Array[Floor] = []
var lift_condition: int = 100
var roof_condition: int = 100
## Where the car is, and where it was last called. The car travels one floor a
## day, so the lobby can show it arriving rather than only reporting a number.
var lift_floor: int = 0
var lift_target: int = 0


func floor(number: int) -> Floor:
    for f in floors:
        if f.number == number:
            return f
    return null


func let_floors() -> Array[Floor]:
    var out: Array[Floor] = []
    for f in floors:
        if f.is_let():
            out.append(f)
    return out


func vacant_floors() -> Array[Floor]:
    var out: Array[Floor] = []
    for f in floors:
        if not f.is_built():
            out.append(f)
    return out


func add_floor(number: int) -> Floor:
    var f := Floor.new()
    f.number = number
    floors.append(f)
    floors.sort_custom(func(a: Floor, b: Floor) -> bool: return a.number < b.number)
    return f


## Somebody called the car to this floor: a move in, a move out, a repair.
func call_lift(number: int) -> void:
    lift_target = maxi(0, number)


## One day of travel: the car moves a floor toward where it was called.
func step_lift() -> void:
    if lift_floor == lift_target:
        return
    lift_floor += 1 if lift_target > lift_floor else -1


func system(name_key: String) -> int:
    match name_key:
        "lift_condition":
            return lift_condition
        "roof_condition":
            return roof_condition
        _:
            return 0


func set_system(name_key: String, value: int) -> void:
    var clamped := clampi(value, 0, 100)
    match name_key:
        "lift_condition":
            lift_condition = clamped
        "roof_condition":
            roof_condition = clamped


func to_dict() -> Dictionary:
    var floor_data: Array = []
    for f in floors:
        floor_data.append(f.to_dict())
    return {
        "name": name,
        "floors": floor_data,
        "lift_condition": lift_condition,
        "roof_condition": roof_condition,
        "lift_floor": lift_floor,
        "lift_target": lift_target,
    }


static func from_dict(data: Dictionary) -> Building:
    var b := Building.new()
    b.name = str(data.get("name", ""))
    b.lift_condition = int(data.get("lift_condition", 100))
    b.roof_condition = int(data.get("roof_condition", 100))
    b.lift_floor = int(data.get("lift_floor", 0))
    b.lift_target = int(data.get("lift_target", 0))
    for entry in data.get("floors", []):
        b.floors.append(Floor.from_dict(entry))
    return b
