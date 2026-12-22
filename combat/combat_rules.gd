class_name CombatRules
extends RefCounted
## Чистые правила боя (статические функции). См. ADR-008.
## Портировано с gen-sp: battle/initiative.ts + battle/combat.ts.

# --- Инициатива ---

static func compute_initiative(unit: CombatUnit, gear_bonus: int = 0, battle_buffs: int = 0) -> int:
	var base := unit.initiative_base if unit.initiative_base > 0 else CombatTypes.DEFAULT_INITIATIVE
	return base + gear_bonus + battle_buffs


## Порядок ходов на новый раунд: живые юниты, по убыванию инициативы,
## тай-брейк по id (лексикографически). Возвращает массив id.
## Срез 4: пассивные бонусы инициативы от модов карты-носителя (carrier) учитываются.
## Срез 8: + бонус инициативы от экипировки/пассивок персонажа (unit.char_bonus_initiative).
static func compute_initiative_with_mods(unit: CombatUnit) -> int:
	var base := compute_initiative(unit)
	if unit != null and unit.card != null:
		var agg := ModPipeline.aggregate_passive_mod_bonuses(unit.card.mod_slots)
		base += int(agg.get("initiative", 0))
	if unit != null:
		base += unit.bonus_initiative
	return base


static func build_round_turn_order(units: Array[CombatUnit]) -> Array[String]:
	var alive: Array[CombatUnit] = []
	for u in units:
		if u.is_alive():
			alive.append(u)
	alive.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
		var ia := compute_initiative_with_mods(a)
		var ib := compute_initiative_with_mods(b)
		if ia != ib:
			return ia > ib
		return a.id < b.id
	)
	var order: Array[String] = []
	for u in alive:
		order.append(u.id)
	return order


# --- Атаки ---

## Ближний бой: строго соседняя клетка (манхэттен === 1).
static func can_melee_attack(attacker: CombatUnit, target: CombatUnit) -> bool:
	return CombatGrid.manhattan(attacker.x, attacker.y, target.x, target.y) == 1


## Дальний бой: манхэттен в [1, maxRange] и прямая видимость (стены блокируют).
static func can_ranged_attack(
	attacker: CombatUnit,
	target: CombatUnit,
	max_range: int,
	walls: Dictionary
) -> bool:
	var d := CombatGrid.manhattan(attacker.x, attacker.y, target.x, target.y)
	if d < 1 or d > max_range:
		return false
	return CombatGrid.has_line_of_sight(attacker.x, attacker.y, target.x, target.y, walls)


# --- Урон / лечение ---

## Наносит урон (без вычета защиты на Срезе 1), не опуская HP ниже 0.
static func with_damage(unit: CombatUnit, damage: int) -> void:
	unit.hp = maxi(0, unit.hp - maxi(0, damage))


static func with_heal(unit: CombatUnit, amount: int) -> void:
	unit.hp = mini(unit.max_hp, unit.hp + maxi(0, amount))


# --- Ходы ---

## Указатель на текущего живого актора (индекс в turn_order), либо 0.
static func resolve_actor_pointer(state: CombatState) -> int:
	var n := state.turn_order.size()
	if n == 0:
		return 0
	for i in range(n):
		var idx := (state.current_turn_index + i) % n
		var id := state.turn_order[idx]
		var u := state.get_unit(id)
		if u != null and u.is_alive():
			return idx
	return state.current_turn_index


## Переход к следующему живому актору; при закольцовывании очереди — новый раунд
## с пересборкой порядка (инициатива). Мутирует state (детерминированно).
static func advance_turn(state: CombatState) -> void:
	var from_ptr := resolve_actor_pointer(state)
	var n := state.turn_order.size()
	if n == 0:
		return
	for step in range(1, n + 1):
		var idx := (from_ptr + step) % n
		var id := state.turn_order[idx]
		var u := state.get_unit(id)
		if u == null or not u.is_alive():
			continue
		var wrapped := idx <= from_ptr
		if wrapped:
			state.round_number += 1
			state.turn_order = build_round_turn_order(state.units)
			state.current_turn_index = 0
			return
		state.current_turn_index = idx
		return
	state.current_turn_index = (from_ptr + 1) % n


## Инициализирует порядок первого раунда (из данных состояния).
static func start_battle(state: CombatState) -> void:
	state.turn_order = build_round_turn_order(state.units)
	state.current_turn_index = 0
	state.round_number = 1
	state.phase = CombatTypes.BattlePhase.ONGOING


## Проверка результата боя по наличию живых на каждой стороне.
static func check_phase(state: CombatState) -> void:
	var has_player := false
	var has_enemy := false
	for u in state.units:
		if not u.is_alive():
			continue
		if u.side == CombatTypes.Side.PLAYER:
			has_player = true
		else:
			has_enemy = true
	if not has_player:
		state.phase = CombatTypes.BattlePhase.DEFEAT
	elif not has_enemy:
		state.phase = CombatTypes.BattlePhase.VICTORY
	else:
		state.phase = CombatTypes.BattlePhase.ONGOING


static func current_actor_id(state: CombatState) -> String:
	if state.turn_order.is_empty():
		return ""
	var idx := clampi(state.current_turn_index, 0, state.turn_order.size() - 1)
	return state.turn_order[idx]
