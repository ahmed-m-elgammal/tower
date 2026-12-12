class_name Clock
extends RefCounted
## Game time. Days are sessions; days_per_year of them make a year.
## Year 1 is the calendar year in economy.start_calendar_year.

var year: int = 1
var day: int = 1
var days_per_year: int = 12


func _init(p_days_per_year: int = 12) -> void:
    days_per_year = maxi(1, p_days_per_year)


## Returns true when the year rolls over.
func advance_day() -> bool:
    day += 1
    if day > days_per_year:
        day = 1
        year += 1
        return true
    return false


func to_dict() -> Dictionary:
    return {"year": year, "day": day, "days_per_year": days_per_year}


func from_dict(data: Dictionary) -> void:
    year = int(data.get("year", 1))
    day = int(data.get("day", 1))
    days_per_year = int(data.get("days_per_year", 12))
