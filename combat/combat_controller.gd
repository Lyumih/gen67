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


## Срез 12: старт боя по текущему сценарию экспедиции (с учётом персонажей кампании).
## Возвращает true, если бой начат. scenario — сценарий, подобранный цепочкой.
func start_expedition_battle(expedition: Expedition, campaign: CampaignState) -> bool:
	if expedition == null:
		return false
	var scenario_id := expedition.current_scenario_id()
	if scenario_id == "":
		return false
	var new_state := CharacterBattleStats.build_battle_with_campaign(campaign, scenario_id)
	if new_state == null:
		return false
	state = new_state
	Events.battle_started.emit(state)
	Events.turn_advanced.emit(CombatRules.current_actor_id(state), state.round_number)
	return true


## Срез 12: бой завершён победой — синхронизировать прогресс экспедиции.
## Возвращает true, если цепочка завершена (все бои пройдены).
func finish_expedition_battle(expedition: Expedition) -> bool:
	if expedition == null:
		return false
	return expedition.advance_to_next()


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
	var total := _apply_attack(attacker, target, damage)
	# Срез 11: proc-моды (extra hits) — отдельные удары с тем же уроном.
	for res in ModPipeline.roll_proc_extra_hits(_unit_mod_slots(attacker), rng):
		Events.proc_triggered.emit(attacker.id, "proc_extra_hit",
			"мод %s: +%d удар(а)" % [String(res.get("label", res.get("modTemplateId", ""))), int(res.get("extra_hits", 0))])
		for _i in range(int(res.get("extra_hits", 0))):
			if not target.is_alive():
				break
			total += _apply_attack(attacker, target, damage)
	return total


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
	# Срез 12 (баланс): кулдаун дальней атаки героя (канон heroRangedCooldown).
	if not is_ranged_ready(attacker.id):
		return 0
	var base_damage := CombatTypes.HERO_BASIC_RANGED_DAMAGE
	var damage := ModPipeline.apply_damage_mods(float(base_damage), _unit_mod_slots(attacker))
	var total := _apply_attack(attacker, target, damage)
	for res in ModPipeline.roll_proc_extra_hits(_unit_mod_slots(attacker), rng):
		Events.proc_triggered.emit(attacker.id, "proc_extra_hit",
			"мод %s: +%d удар(а)" % [String(res.get("label", res.get("modTemplateId", ""))), int(res.get("extra_hits", 0))])
		for _i in range(int(res.get("extra_hits", 0))):
			if not target.is_alive():
				break
			total += _apply_attack(attacker, target, damage)
	# Срез 12: после выстрела героя — кулдаун дальней атаки.
	_set_ranged_cooldown(attacker.id)
	return total


## Кулдаун дальней атаки героя: готов ли отстрелиться (<= 0).
func is_ranged_ready(unit_id: String) -> bool:
	if state == null:
		return true
	return int(state.hero_ranged_cooldown.get(unit_id, 0)) <= 0


func _set_ranged_cooldown(unit_id: String) -> void:
	if state == null:
		return
	var unit := state.get_unit(unit_id)
	if unit == null or unit.side != CombatTypes.Side.PLAYER:
		return
	var cd := CombatTypes.HERO_BASIC_RANGED_COOLDOWN_TURNS
	if cd <= 0:
		return
	state.hero_ranged_cooldown[unit_id] = cd
	state.skip_hero_cooldown_tick = true


## Срез 12: тик кулдауна в начале/конце хода актора (канон tickHeroRangedCooldown).
func _tick_ranged_cooldown(actor_id: String) -> void:
	if state == null or actor_id == "":
		return
	var cur := int(state.hero_ranged_cooldown.get(actor_id, 0))
	if cur <= 0:
		return
	var nxt := cur - 1
	if nxt <= 0:
		state.hero_ranged_cooldown.erase(actor_id)
	else:
		state.hero_ranged_cooldown[actor_id] = nxt


func _apply_attack(attacker: CombatUnit, target: CombatUnit, damage: int) -> int:
	# Срез 8: бонусы экипировки/пассивок — атака и защита (мин. 1 урон).
	var raw := damage + attacker.bonus_attack + _trigger_bonus(attacker, "on_strike")
	# Срез 13: крит-урон по critChance (канон rollPassiveCritDamage: ×1.5).
	var crit := _roll_crit_multiplier(attacker)
	if crit > 1.0:
		raw = int(round(float(raw) * crit))
		Events.proc_triggered.emit(attacker.id, "crit", "крит x%.1f" % crit)
	# Срез 13: defence-фактор (канон defenseMitigationFactor: босс игнорирует 50% брони).
	var def_factor := _defense_mitigation_factor(attacker, target)
	var dmg := maxi(1, raw - int(round(float(target.bonus_defense) * def_factor)) - _trigger_bonus(target, "on_damaged"))
	var was_alive := target.is_alive()
	CombatRules.with_damage(target, dmg)
	Events.unit_attacked.emit(attacker.id, target.id, dmg)
	if was_alive and not target.is_alive():
		Events.unit_died.emit(target.id)
		_on_unit_killed(attacker, target)
	CombatRules.check_phase(state)
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		Events.battle_finished.emit(state.phase)
	return dmg


## Срез 13: множитель крита (1.0 или 1.5). Канон: chance = min(100, critChance)/100.
## critChance юнита берётся из base_stats (если задан), иначе 0.
func _roll_crit_multiplier(attacker: CombatUnit) -> float:
	if attacker == null:
		return 1.0
	var crit_stat := float(attacker.base_stats.get("critChance", 0))
	if crit_stat <= 0.0:
		return 1.0
	var chance: float = min(100.0, crit_stat) / 100.0
	if rng.next_float() <= chance:
		return 1.5
	return 1.0


## Срез 13: defence-фактор цели (канон defenseMitigationFactor).
## Враг с пассивкой boss_ignore_armor игнорирует 50% защиты цели.
func _defense_mitigation_factor(attacker: CombatUnit, _target: CombatUnit) -> float:
	if attacker == null or attacker.side != CombatTypes.Side.ENEMY:
		return 1.0
	for p in attacker.passives:
		if p.template_id == "boss_ignore_armor" and attacker.passive_equip.has(p.id):
			return 0.5
	return 1.0


## Срез 11: разовый бонус к удару от триггерных пассивок (on_strike / on_damaged).
## Бросает RNG 1..100 по каждой экипированной пассивке с этим триггером.
func _trigger_bonus(unit: CombatUnit, trigger: String) -> int:
	if unit == null or unit.passives.is_empty() or unit.passive_equip.is_empty():
		return 0
	var bonus := 0
	for p in PassiveProc.roll_triggered(unit.passives, unit.passive_equip, trigger, rng):
		var eff := PassiveProc.effect_bonus(p, unit.base_stats)
		var b := int(eff.get("attack", 0))
		if b != 0:
			Events.proc_triggered.emit(unit.id, trigger,
				"пассивка %s: %+d к урону" % [p.template_id, b])
		bonus += b
	return bonus


## Прогресс за убийство врага (см. docs/06_progression.md):
## - бросок L за использование карты атакующего (если есть карта);
## - бросок Lm за каждого побеждённого врага по всем заполненным слотам.
func _on_unit_killed(attacker: CombatUnit, dead: CombatUnit) -> void:
	if state == null:
		return
	if dead.side != CombatTypes.Side.ENEMY:
		return
	# Срез 5: worldPower растёт на 1 за смерть врага (канон gen-sp).
	state.world_power += CampaignRewards.world_power_gain_for_enemy_kill()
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


## Достижимые клетки юнита (BFS за HERO_MOVE_RANGE). Пустой словарь, если нельзя.
func get_reachable_for(unit_id: String) -> Dictionary:
	if state == null:
		return {}
	var u := state.get_unit(unit_id)
	if u == null or not u.is_alive():
		return {}
	var occupied := {}
	for other in state.units:
		if other.is_alive() and other.id != unit_id:
			occupied[CombatGrid.cell_key(other.x, other.y)] = true
	return CombatGrid.reachable_cells(
		u.x, u.y, CombatTypes.HERO_MOVE_RANGE, state.width, state.height, state.walls, occupied
	)


## Движение юнита в клетку (в пределах BFS-достижимости). Возвращает true при успехе.
func move_unit(unit_id: String, x: int, y: int) -> bool:
	if state == null:
		return false
	var u := state.get_unit(unit_id)
	if u == null or not u.is_alive():
		return false
	var reach := get_reachable_for(unit_id)
	if not reach.has(CombatGrid.cell_key(x, y)):
		return false
	u.x = x
	u.y = y
	Events.unit_moved.emit(unit_id, x, y)
	return true


## Враги, которых юнит может атаковать (ближний бой — сосед; дальний — в радиусе + LoS).
## Возвращает Array[String] id целей.
func attackable_enemies(unit_id: String) -> Array[String]:
	var out: Array[String] = []
	if state == null:
		return out
	var u := state.get_unit(unit_id)
	if u == null or not u.is_alive():
		return out
	for other in state.units:
		if not other.is_alive() or other.side == u.side:
			continue
		if CombatRules.can_melee_attack(u, other) \
			or CombatRules.can_ranged_attack(u, other, CombatTypes.HERO_BASIC_RANGED_MAX_RANGE, state.walls):
			out.append(other.id)
	return out


## Удобный «бой с целью»: сам выбирает ближний, если сосед, иначе дальний.
## Возвращает нанесённый урон (0, если нельзя).
func attack(attacker_id: String, target_id: String) -> int:
	if state == null:
		return 0
	var attacker := state.get_unit(attacker_id)
	var target := state.get_unit(target_id)
	if attacker == null or target == null:
		return 0
	if not attacker.is_alive() or not target.is_alive():
		return 0
	if CombatRules.can_melee_attack(attacker, target):
		return attack_melee(attacker_id, target_id)
	if CombatRules.can_ranged_attack(attacker, target, CombatTypes.HERO_BASIC_RANGED_MAX_RANGE, state.walls):
		return attack_ranged(attacker_id, target_id)
	return 0


## Завершить ход текущего актора (переход к следующему живому).
func end_turn() -> void:
	if state == null:
		return
	if state.phase != CombatTypes.BattlePhase.ONGOING:
		return
	var ending_actor := CombatRules.current_actor_id(state)
	CombatRules.advance_turn(state)
	# Срез 12: тик кулдауна дальнего боя (кроме актора, только что отстрелявшегося).
	if state.skip_hero_cooldown_tick:
		state.skip_hero_cooldown_tick = false
	else:
		_tick_ranged_cooldown(ending_actor)
	Events.turn_advanced.emit(CombatRules.current_actor_id(state), state.round_number)
