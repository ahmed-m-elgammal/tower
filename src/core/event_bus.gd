extends Node
## The single event bus. UI emits intents here; the simulation is the only listener
## that writes state. Screens listen to state_changed and redraw.

signal intent_emitted(intent: StringName, payload: Dictionary)
signal state_changed(reason: StringName)
signal notice(text: String)
signal year_advanced(calendar_year: int)


func emit_intent(intent: StringName, payload: Dictionary = {}) -> void:
    intent_emitted.emit(intent, payload)
