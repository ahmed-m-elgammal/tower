extends Node
## Composition root. Owns the one registry, the one state store and the one
## simulation, forwards bus intents to the simulation, and autosaves on every
## accepted action. No game rules live here.

var registry: DataRegistry
var state: StateStore
var sim: Simulation
var save_path: String = "user://tower_save.json"
var boot_error: String = ""
## Whether a save file existed before boot created anything: the title screen's
## Continue door is only honest if the player really is resuming.
var resumed_from_save: bool = false


func _ready() -> void:
    registry = DataRegistry.new()
    var load_result := registry.load_all()
    var problems := registry.validate()
    if load_result != OK or not problems.is_empty():
        boot_error = "Data problem: " + ", ".join(problems)
        push_error("THE TOWER: " + boot_error)
        return
    var save_data: Dictionary = registry.economy.get("save", {})
    save_path = str(save_data.get("file", save_path))
    Bus.intent_emitted.connect(_on_intent)
    resumed_from_save = SaveManager.has_save(save_path)
    _load_or_new()


## Language is a runtime switch: the registry overlays its strings file, the UI
## flips its layout direction, and Godot's own locale follows.
func set_locale(code: String) -> void:
    registry.set_locale(code)
    UIDir.set_language(code)
    TranslationServer.set_locale("ar" if code.begins_with("ar") else "en")


func _load_or_new() -> void:
    if SaveManager.has_save(save_path):
        var loaded := SaveManager.load_state(save_path)
        if bool(loaded.get("ok", false)):
            _adopt(loaded["state"])
            return
    new_game(0)


## The title screen's Continue: read the save again, or start fresh if the file
## is gone. Same path boot takes.
func reload() -> void:
    resumed_from_save = SaveManager.has_save(save_path)
    _load_or_new()


func new_game(p_seed: int = 0) -> void:
    var seed_value := p_seed
    if seed_value == 0:
        seed_value = int(Time.get_unix_time_from_system()) & 0x7FFFFFFF
    _adopt(StateStore.create_new(registry, seed_value))


func _adopt(new_state: StateStore) -> void:
    state = new_state
    sim = Simulation.new(state, registry)
    sim.state_changed.connect(_on_state_changed)
    sim.notice.connect(_on_notice)
    if state.tenants.is_empty():
        sim.populate()
        SaveManager.save_state(state, save_path)
    Bus.state_changed.emit(&"boot")


func _on_intent(intent: StringName, payload: Dictionary) -> void:
    if sim == null:
        return
    if intent == &"new_game":
        new_game(int(payload.get("seed", 0)))
        Bus.state_changed.emit(&"new_game")
        return
    sim.resolve(intent, payload)


func _on_state_changed(reason: StringName) -> void:
    var result := SaveManager.save_state(state, save_path)
    if result != OK:
        Bus.notice.emit(registry.fmt("notices.save_failed"))
    Bus.state_changed.emit(reason)
    if state.game_over:
        Bus.notice.emit(state.game_over_reason)


func _on_notice(text: String) -> void:
    Bus.notice.emit(text)
