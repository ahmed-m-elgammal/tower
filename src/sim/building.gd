class_name Building
extends RefCounted
## The column. A list of floor plates plus the systems the building owns.

var name: String = ""
var floors: Array[Floor] = []
var lift_condition: int = 100
var roof_condition: int = 100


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
    }


static func from_dict(data: Dictionary) -> Building:
    var b := Building.new()
    b.name = str(data.get("name", ""))
    b.lift_condition = int(data.get("lift_condition", 100))
    b.roof_condition = int(data.get("roof_condition", 100))
    for entry in data.get("floors", []):
        b.floors.append(Floor.from_dict(entry))
    return b
