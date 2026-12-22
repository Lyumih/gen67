class_name CombatController
extends Node
## Контроллер боя: владеет CombatState, применяет действия, эмитит события через Events.
## См. ADR-008. Логика — в CombatRules (чистые функции); здесь — оркестрация и сигналы.
## Не использует get_parent(); дети сообщают наверх сигналами, родитель вызывает методы.
## Срез 3: моды карты-носителя влияют на урон; бросок L при использовании карты;
##         бросок Lm при победе над врагом.

var state: CombatState = null
## Детерминированный RNG (инжектируется; для тестов подменяется).
var rng: Rng = Rng.new(0)
## Seed-база для офферов модов (детерминированность).
var offer_seed_base: int = 0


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


## Задать RNG (для детерминированных тестов).
func set_rng(r: Rng) -> void:
	rng = r


func current_actor_id() -> String:
	if state == null:
		return ""
	return CombatRules.current_actor_id(state)


func current_actor() -> CombatUnit:
	if state == null:
		return null
	var id := CombatRules.current_actor_id(state)
	return state.get_unit(id)


## Моды-слоты носителя (карты) у юнита; пустой массив, если карты/слотов нет.
func _unit_mod_slots(unit: CombatUnit) -> Array[ModSlotState]:
	if unit != null and unit.card != null:
		return unit.card.mod_slots
	var empty: Array[ModSlotState] = []
	return empty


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
	var base_damage := CombatTypes.HERO_BASIC_MELEE_DAMAGE
	var damage := ModPipeline.apply_damage_mods(float(base_damage), _unit_mod_slots(attacker))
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
	var base_damage := CombatTypes.HERO_BASIC_RANGED_DAMAGE
	var damage := ModPipeline.apply_damage_mods(float(base_damage), _unit_mod_slots(attacker))
	_apply_attack(attacker, target, damage)
	return damage


func _apply_attack(attacker: CombatUnit, target: CombatUnit, damage: int) -> void:
	var was_alive := target.is_alive()
	CombatRules.with_damage(target, damage)
	Events.unit_attacked.emit(attacker.id, target.id, damage)
	if was_alive and not target.is_alive():
		Events.unit_died.emit(target.id)
		_on_unit_killed(attacker, target)
	CombatRules.check_phase(state)
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		Events.battle_finished.emit(state.phase)


## Прогресс за убийство врага (см. docs/06_progression.md):
## - бросок L за использование карты атакующего (если есть карта);
## - бросок Lm за каждого побеждённого врага по всем заполненным слотам.
func _on_unit_killed(attacker: CombatUnit, dead: CombatUnit) -> void:
	if state == null:
		return
	if dead.side != CombatTypes.Side.ENEMY:
		return
	# Победа над врагом: все герои, у которых есть карта, получают бросок Lm по слотам.
	for u in state.units:
		if u.side != CombatTypes.Side.PLAYER or u.card == null:
			continue
		_roll_lm_for_card(u)
	# Бросок L за использование — по карте убийцы (атакующего героя).
	if attacker != null and attacker.side == CombatTypes.Side.PLAYER and attacker.card != null:
		roll_card_use(attacker.card)


## Бросок Lm по всем заполненным слотам карты (за победу). Возвращает число удачных.
func _roll_lm_for_card(u: CombatUnit) -> int:
	if u.card == null:
		return 0
	var res := ModLevel.roll_all_lm_on_victory(u.card.mod_slots, rng)
	for idx in res.keys():
		if bool(res[idx]):
			Events.mod_leveled_up.emit(u.id, int(idx))
	return res.size()


## Ручной/прямой бросок L за использование карты (с синхронизацией слотов при росте).
## Возвращает true, если L вырос. carrier_tags — для синка слотов; если пусто,
## теги вычисляются по типу карты (kind) — упрощённо, через archetype_id-как-kind.
func roll_card_use(card: CardInstance, carrier_tags: Array[String] = []) -> bool:
	if card == null:
		return false
	var tags := carrier_tags
	var leveled_up := CardProgress.apply_card_use(card, rng)
	if leveled_up:
		Events.card_leveled_up.emit(card.id, card.global_level)
		if tags.is_empty():
			tags = _default_tags_for_card(card)
		if not tags.is_empty():
			card.mod_slots = CarrierLevelChange.after_carrier_level_change(
				card.id, card.template_id, card.global_level, offer_seed_base, tags,
				card.mod_slots, 3
			)
	return leveled_up


## Упрощённый вывод тегов для карты по умолчанию (melee-attack), если не переданы.
func _default_tags_for_card(card: CardInstance) -> Array[String]:
	if card.template_id.is_empty():
		return []
	return CarrierTags.resolve_for_card_kind("melee")


## Выбор мода в слот карты (через оффер). Возвращает true при успехе.
func choose_mod(card: CardInstance, slot_index: int, mod_id: String) -> bool:
	if card == null:
		return false
	if slot_index < 0 or slot_index >= card.mod_slots.size():
		return false
	return ModSlots.apply_mod_choice(card.mod_slots[slot_index], mod_id)


## Завершить ход текущего актора (переход к следующему живому).
func end_turn() -> void:
	if state == null:
		return
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		return
	CombatRules.advance_turn(state)
	Events.turn_advanced.emit(CombatRules.current_actor_id(state), state.round_number)
