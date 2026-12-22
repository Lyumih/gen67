class_name CharacterBattleStats
extends RefCounted
## Применение эффективных статов персонажа (экипировка + пассивки + карта) к юниту боя.
## Канон: unitBattleEffectiveStats.ts (композиция бонусов), passives/passiveStatBonuses.ts.
## Чистые функции; мутирует unit (бонусы) — вызывается при переносе персонажа в бой.

## Базовые статы персонажа-героя (из шаблона UnitsCatalog) для расчёта %-пассивок.
static func base_stats_for_character(character: CharacterInstance) -> Dictionary:
	var hero := UnitsCatalog.get_hero(character.template_id)
	if hero.is_empty():
		return {}
	return {
		"health": int(hero.get("max_hp", 1)),
		"defense": 0,
		"attack": int(hero.get("base_melee_damage", CombatTypes.HERO_BASIC_MELEE_DAMAGE)),
		"initiative": int(hero.get("initiative", CombatTypes.DEFAULT_INITIATIVE)),
	}


## Все бонусы персонажа (экипировка + карта + пассивки) в виде Dictionary.
static func bonuses_for_character(character: CharacterInstance) -> Dictionary:
	if character == null:
		return {}
	var base := base_stats_for_character(character)
	return StatsEffective.all_passive_bonuses(character, base)


## Нанести бонусы персонажа на юнита боя (инициатива/атака/защита).
## Срез 11: также переносит пассивки персонажа и базовые статы для триггеров.
static func apply_to_unit(character: CharacterInstance, unit: CombatUnit) -> void:
	if character == null or unit == null:
		return
	var b := bonuses_for_character(character)
	unit.bonus_initiative += int(b.get("initiative", 0))
	unit.bonus_attack += int(b.get("attack", 0))
	unit.bonus_defense += int(b.get("defense", 0))
	unit.passives = character.passives.duplicate()
	unit.passive_equip = character.passive_equip.duplicate()
	# Срез 13: сохраняем крит-шанс из шаблона (или из base_stats юнита).
	var crit := int(unit.base_stats.get("critChance", 0))
	var base := base_stats_for_character(character).duplicate()
	if crit > 0:
		base["critChance"] = crit
	unit.base_stats = base


## Создать бой из сценария с учётом персонажей отряда кампании
## (по совпадению template_id героя). Возвращает CombatState.
static func build_battle_with_campaign(campaign: CampaignState, scenario_id: String) -> CombatState:
	var scenario := ContentDB.get_scenario(scenario_id)
	if scenario.is_empty():
		return null
	var state := Scenarios.build_state(scenario)
	if campaign == null:
		return state
	# Сопоставим героев боя персонажам кампании по template_id (порядок — по списку).
	var used := {}
	for u in state.units:
		if u.side != CombatTypes.Side.PLAYER:
			continue
		var ch := _find_character_by_template(campaign, u.archetype_id, used)
		if ch != null:
			used[ch.id] = true
			apply_to_unit(ch, u)
	return state


static func _find_character_by_template(
	campaign: CampaignState, template_id: String, used: Dictionary
) -> CharacterInstance:
	for ch in campaign.characters:
		if ch.template_id == template_id and not used.has(ch.id):
			return ch
	return null
