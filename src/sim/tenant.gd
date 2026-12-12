class_name Tenant
extends RefCounted
## A generated person. Not a dialogue tree: a record of what happened to them.
## memories and history are what make the archive read as a story.

var id: String = ""
var name: String = ""
## Drawn with the name, from the male or female pool, so a portrait can be
## chosen without guessing from the name later.
var gender: String = ""
var age: int = 30
var job: String = ""
var archetype_id: String = ""
var floor_number: int = 0
var moved_in_year: int = 0
## Which cast figure this household wears, fixed the moment they are rolled so
## the person at the door and the person in the archive are the same one.
var figure: String = ""
var rent_owed: int = 0
var mood: int = 60
var status: String = "active"
var origin: String = "applicant"
var parent_id: String = ""
var memories: Array = []
var relations: Dictionary = {}
## The rent this person offered at the door. Zero once they live here: the
## floor's rent is the rent then, and an offer is only a thing said outside.
var offer_rent: int = 0
## What the player learns about them after the door is open, never before.
## money_trouble, an illness in the family, a job that ends in March.
var hidden: Array = []
var history: Array = []


func remember(calendar_year: int, kind: String, text: String) -> void:
    memories.append({"year": calendar_year, "kind": kind, "text": text})


func note(calendar_year: int, text: String) -> void:
    history.append({"year": calendar_year, "text": text})


func years_in_building(calendar_year: int) -> int:
    return maxi(0, calendar_year - moved_in_year)


func is_active() -> bool:
    return status == "active"


func to_dict() -> Dictionary:
    return {
        "id": id,
        "name": name,
        "gender": gender,
        "age": age,
        "job": job,
        "archetype_id": archetype_id,
        "floor_number": floor_number,
        "moved_in_year": moved_in_year,
        "figure": figure,
        "rent_owed": rent_owed,
        "mood": mood,
        "status": status,
        "origin": origin,
        "parent_id": parent_id,
        "memories": memories,
        "relations": relations,
        "offer_rent": offer_rent,
        "hidden": hidden,
        "history": history,
    }


static func from_dict(data: Dictionary) -> Tenant:
    var t := Tenant.new()
    t.id = str(data.get("id", ""))
    t.name = str(data.get("name", ""))
    t.gender = str(data.get("gender", ""))
    t.age = int(data.get("age", 30))
    t.job = str(data.get("job", ""))
    t.archetype_id = str(data.get("archetype_id", ""))
    t.floor_number = int(data.get("floor_number", 0))
    t.moved_in_year = int(data.get("moved_in_year", 0))
    t.figure = str(data.get("figure", ""))
    t.rent_owed = int(data.get("rent_owed", 0))
    t.mood = int(data.get("mood", 60))
    t.offer_rent = int(data.get("offer_rent", 0))
    t.hidden = data.get("hidden", [])
    t.status = str(data.get("status", "active"))
    t.origin = str(data.get("origin", "applicant"))
    t.parent_id = str(data.get("parent_id", ""))
    t.memories = data.get("memories", [])
    t.relations = data.get("relations", {})
    t.history = data.get("history", [])
    return t
