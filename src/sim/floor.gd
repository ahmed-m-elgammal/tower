class_name Floor
extends RefCounted
## One floor plate. Either empty, a room with no tenant, or a room with a tenant.

var number: int = 1
var room_id: String = ""
var tenant_id: String = ""
var rent: int = 0
var condition: int = 100
var issue: String = ""


func is_let() -> bool:
    return tenant_id != ""


func is_built() -> bool:
    return room_id != ""


func to_dict() -> Dictionary:
    return {
        "number": number,
        "room_id": room_id,
        "tenant_id": tenant_id,
        "rent": rent,
        "condition": condition,
        "issue": issue,
    }


static func from_dict(data: Dictionary) -> Floor:
    var f := Floor.new()
    f.number = int(data.get("number", 1))
    f.room_id = str(data.get("room_id", ""))
    f.tenant_id = str(data.get("tenant_id", ""))
    f.rent = int(data.get("rent", 0))
    f.condition = int(data.get("condition", 100))
    f.issue = str(data.get("issue", ""))
    return f
