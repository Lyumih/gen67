class_name CombatController
extends Node
## Контроллер боя: владеет CombatState, применяет действия, эмитит события через Events.
## См. ADR-008. Логика — в CombatRules (чистые функции); здесь — оркестрация и сигналы.
## Не использует get_parent(); дети сообщают наверх сигналами, родитель вызывает методы.

var state: CombatState = null


## Запуск боя из сценария (scenario = Dictionary из Scenarios).
func start_scenario(scenario_id: String) -> void:
	var scenario := ContentDB.get_scenario(scenario_id)
	if scenario.is_empty():
		push_warning("CombatController: сценарий не найден: %s" % scenario_id)
		return
	state = Scenarios.build_state(scenario)
	Events.battle_started.emit(state)
	Events.turn_advanced.emit(CombatRules.current_actor_id(state), state.round_number)


## Установить состояние напрямую (для тестов/сохранений).
func set_state(new_state: CombatState) -> void:
	state = new_state


func current_actor_id() -> String:
	if state == null:
		return ""
	return CombatRules.current_actor_id(state)


func current_actor() -> CombatUnit:
	if state == null:
		return null
	var id := CombatRules.current_actor_id(state)
	return state.get_unit(id)


## Атака в ближнем бою (соседняя клетка). Возвращает нанесённый урон (0, если нельзя).
func attack_melee(attacker_id: String, target_id: String) -> int:
	if state == null:
		return 0
	var attacker := state.get_unit(attacker_id)
	var target := state.get_unit(target_id)
	if attacker == null or target == null:
		return 0
	if not attacker.is_alive() or not target.is_alive():
		return 0
	if not CombatRules.can_melee_attack(attacker, target):
		return 0
	var damage := CombatTypes.HERO_BASIC_MELEE_DAMAGE
	_apply_attack(attacker, target, damage)
	return damage


## Атака в дальнем бою (манхэттен в [1, maxRange] + LoS).
func attack_ranged(attacker_id: String, target_id: String, max_range: int = CombatTypes.HERO_BASIC_RANGED_MAX_RANGE) -> int:
	if state == null:
		return 0
	var attacker := state.get_unit(attacker_id)
	var target := state.get_unit(target_id)
	if attacker == null or target == null:
		return 0
	if not attacker.is_alive() or not target.is_alive():
		return 0
	if not CombatRules.can_ranged_attack(attacker, target, max_range, state.walls):
		return 0
	var damage := CombatTypes.HERO_BASIC_RANGED_DAMAGE
	_apply_attack(attacker, target, damage)
	return damage


func _apply_attack(attacker: CombatUnit, target: CombatUnit, damage: int) -> void:
	var was_alive := target.is_alive()
	CombatRules.with_damage(target, damage)
	Events.unit_attacked.emit(attacker.id, target.id, damage)
	if was_alive and not target.is_alive():
		Events.unit_died.emit(target.id)
	CombatRules.check_phase(state)
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		Events.battle_finished.emit(state.phase)


## Завершить ход текущего актора (переход к следующему живому).
func end_turn() -> void:
	if state == null:
		return
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		return
	CombatRules.advance_turn(state)
	Events.turn_advanced.emit(CombatRules.current_actor_id(state), state.round_number)
