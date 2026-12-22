extends Node2D
## Тонкая сцена-заглушка Среза 1: рисует сетку, стены и юнитов через _draw().
## Логика — в CombatController (дочерний узел). UI вторичен (AGENTS.md).

const CELL := 64

@onready var controller: CombatController = $CombatController

var _state: CombatState


func _ready() -> void:
	# Подписываемся на шину (связь систем через Events).
	Events.battle_started.connect(_on_battle_started)
	Events.turn_advanced.connect(_on_turn_advanced)
	Events.unit_attacked.connect(_on_unit_attacked)
	Events.battle_finished.connect(_on_battle_finished)
	# Запускаем стартовый сценарий.
	controller.start_scenario("scenario_first_blood")


func _on_battle_started(state: CombatState) -> void:
	_state = state
	queue_redraw()


func _on_turn_advanced(_actor_id: String, _round_number: int) -> void:
	queue_redraw()


func _on_unit_attacked(_attacker_id: String, _target_id: String, _damage: int) -> void:
	queue_redraw()


func _on_battle_finished(_phase: int) -> void:
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	var w := _state.width
	var h := _state.height
	# Сетка.
	for x in range(w + 1):
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, h * CELL), Color(0.3, 0.3, 0.3, 0.5), 1.0)
	for y in range(h + 1):
		draw_line(Vector2(0, y * CELL), Vector2(w * CELL, y * CELL), Color(0.3, 0.3, 0.3, 0.5), 1.0)
	# Стены.
	for k in _state.walls.keys():
		var parts := String(k).split(",")
		if parts.size() != 2:
			continue
		var cx := int(parts[0])
		var cy := int(parts[1])
		draw_rect(Rect2(cx * CELL, cy * CELL, CELL, CELL), Color(0.2, 0.2, 0.2, 1.0))
	# Юниты.
	for u in _state.units:
		if not u.is_alive():
			continue
		var col := Color(0.3, 0.6, 1.0) if u.side == CombatTypes.Side.PLAYER else Color(1.0, 0.3, 0.3)
		draw_circle(Vector2(u.x * CELL + CELL * 0.5, u.y * CELL + CELL * 0.5), CELL * 0.35, col)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		controller.end_turn()
		queue_redraw()
