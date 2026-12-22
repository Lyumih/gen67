class_name StatsEffective
extends RefCounted
## Эффективные статы юнита: база * (1 + 1%*level + 1%*worldPower) + бонусы экипировки/пассивок.
## Канон gen-sp: balance.ts (computeUnitStat), stats/effectiveStats.ts,
##   passives/passiveBonus.ts (tier-mult), passives/passiveStatBonuses.ts.
## Чистые функции, детерминированы.

const PER_LEVEL_RATE: float = 0.01
const UNIT_STAT_LEVEL_COEFF: float = 0.01
const UNIT_STAT_WORLD_POWER_COEFF: float = 0.01


## Множитель тира пассивки: 1 + 0.5 * floor(level / 100).
static func passive_tier_mult(level: int) -> float:
	var tier := int(floor(float(level) / 100.0))
	return 1.0 + 0.5 * float(tier)


## Плоский бонус пассивки с учётом тира.
static func compute_passive_flat_bonus(base_flat: int, level: int) -> int:
	return int(round(float(base_flat) * passive_tier_mult(level)))


## Процентный бонус пассивки: round(baseStat * basePct / 100 * tier).
static func compute_passive_pct_bonus(base_stat: int, base_pct: float, level: int) -> int:
	return int(round(float(base_stat) * base_pct / 100.0 * passive_tier_mult(level)))


## Масштаб стата от уровня и worldPower (канон computeUnitStat).
static func compute_unit_stat(base_stat: int, unit_level: int, world_power: int) -> int:
	return int(round(float(base_stat) * (1.0 + UNIT_STAT_LEVEL_COEFF * float(unit_level) + UNIT_STAT_WORLD_POWER_COEFF * float(world_power))))


## Эффективный стат: масштаб + бонусы (экипировка + пассивки).
static func compute_effective_stat(base_stat: int, unit_level: int, world_power: int, bonus: int = 0) -> int:
	return compute_unit_stat(base_stat, unit_level, world_power) + bonus


## Пассивные бонусы статов от надетых пассивок (stat_flat / stat_pct).
## base_stats — базовые статы персонажа (Dictionary stat_id -> int).
## Возвращает Dictionary stat_id -> int.
static func aggregate_passive_stat_bonuses(
	passives: Array[PassiveInstance],
	passive_equip: Array[String],
	base_stats: Dictionary
) -> Dictionary:
	var out := {}
	for pid in passive_equip:
		if pid == "":
			continue
		var p := _find_passive(passives, pid)
		if p == null:
			continue
		var tmpl := p.template()
		if tmpl.is_empty():
			continue
		var kind := String(tmpl.get("effect_kind", ""))
		var stat_id := String(tmpl.get("stat_id", ""))
		if stat_id == "":
			continue
		if kind == "stat_flat" and tmpl.has("base_flat"):
			var flat := compute_passive_flat_bonus(int(tmpl["base_flat"]), p.global_level)
			out[stat_id] = int(out.get(stat_id, 0)) + flat
		elif kind == "stat_pct" and tmpl.has("base_pct"):
			var base_val := int(base_stats.get(stat_id, 0))
			var pct := compute_passive_pct_bonus(base_val, float(tmpl["base_pct"]), p.global_level)
			out[stat_id] = int(out.get(stat_id, 0)) + pct
	return out


## Бонусы статов от надетой экипировки (моды предметов: health/defense/initiative).
static func aggregate_gear_stat_bonuses(character: CharacterInstance) -> Dictionary:
	if character == null:
		return {}
	var total := {"health": 0, "defense": 0, "initiative": 0}
	for item in Equipment.equipped_items(character):
		var agg := ModPipeline.aggregate_passive_mod_bonuses(item.mod_slots)
		total["health"] += int(agg.get("health", 0))
		total["defense"] += int(agg.get("defense", 0))
		total["initiative"] += int(agg.get("initiative", 0))
	return total


## Бонусы статов от модов карты-носителя (carrier: health/defense/initiative).
static func aggregate_card_stat_bonuses(character: CharacterInstance) -> Dictionary:
	if character == null or character.card == null:
		return {}
	return ModPipeline.aggregate_passive_mod_bonuses(character.card.mod_slots)


## Полные пассивные бонусы персонажа: экипировка + карта + пассивки.
## base_stats — базовые статы персонажа.
static func all_passive_bonuses(character: CharacterInstance, base_stats: Dictionary) -> Dictionary:
	var out := {}
	for src in [aggregate_gear_stat_bonuses(character), aggregate_card_stat_bonuses(character),
			aggregate_passive_stat_bonuses(character.passives, character.passive_equip, base_stats)]:
		for k in src.keys():
			out[k] = int(out.get(k, 0)) + int(src[k])
	return out


static func _find_passive(passives: Array[PassiveInstance], pid: String) -> PassiveInstance:
	for p in passives:
		if p.id == pid:
			return p
	return null
