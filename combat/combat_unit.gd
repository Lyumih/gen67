class_name CombatUnit
extends RefCounted
## Юнит на поле боя (данные-экземпляр). См. ADR-007 (RefCounted с to_dict/from_dict).
## Соответствует Unit из gen-sp/types.ts (подмножество под Срез 1).

var id: String = ""
var side: int = CombatTypes.Side.PLAYER # CombatTypes.Side
var x: int = 0
var y: int = 0
var hp: int = 1
var max_hp: int = 1
var unit_level: int = 1
var initiative_base: int = CombatTypes.DEFAULT_INITIATIVE
var display_name: String = ""
## Идентификатор архетипа (для врагов) — ссылка на реестр контента.
var archetype_id: String = ""
## Идентификатор расы (для врагов) — см. enemyRaces (позже).
var race_id: String = ""
## Карта-носитель Memento (для героев; у врагов можно null). См. CardInstance.
var card: CardInstance = null
## Срез 8: бонусы статов от экипировки/пассивок (применяются к бою).
var bonus_initiative: int = 0
var bonus_attack: int = 0
var bonus_defense: int = 0
## Срез 11: пассивки персонажа (для триггерных эффектов в бою).
var passives: Array[PassiveInstance] = []
var passive_equip: Array[String] = []
## Базовые статы персонажа (для %-пассивок). Пусто — не считаем.
var base_stats: Dictionary = {}

func is_alive() -> bool:
	return hp > 0

func to_dict() -> Dictionary:
	var passives_arr: Array = []
	for p in passives:
		passives_arr.append(p.to_dict())
	return {
		"id": id,
		"side": CombatTypes.side_to_string(side),
		"x": x,
		"y": y,
		"hp": hp,
		"max_hp": max_hp,
		"unit_level": unit_level,
		"initiative_base": initiative_base,
		"display_name": display_name,
		"archetype_id": archetype_id,
		"race_id": race_id,
		"card": (card.to_dict() if card != null else null),
		"bonus_initiative": bonus_initiative,
		"bonus_attack": bonus_attack,
		"bonus_defense": bonus_defense,
		"passives": passives_arr,
		"passive_equip": passive_equip.duplicate(),
		"base_stats": base_stats.duplicate(true),
	}

static func from_dict(d: Dictionary) -> CombatUnit:
	var u := CombatUnit.new()
	u.id = String(d.get("id", ""))
	u.side = CombatTypes.side_from_string(String(d.get("side", "player")))
	u.x = int(d.get("x", 0))
	u.y = int(d.get("y", 0))
	u.hp = int(d.get("hp", 1))
	u.max_hp = int(d.get("max_hp", 1))
	u.unit_level = int(d.get("unit_level", 1))
	u.initiative_base = int(d.get("initiative_base", CombatTypes.DEFAULT_INITIATIVE))
	u.display_name = String(d.get("display_name", ""))
	u.archetype_id = String(d.get("archetype_id", ""))
	u.race_id = String(d.get("race_id", ""))
	u.bonus_initiative = int(d.get("bonus_initiative", 0))
	u.bonus_attack = int(d.get("bonus_attack", 0))
	u.bonus_defense = int(d.get("bonus_defense", 0))
	var card_data = d.get("card", null)
	if card_data is Dictionary and not card_data.is_empty():
		u.card = CardInstance.from_dict(card_data)
	for pd in d.get("passives", []):
		if pd is Dictionary:
			u.passives.append(PassiveInstance.from_dict(pd))
	for pe in d.get("passive_equip", []):
		u.passive_equip.append(String(pe))
	var bs = d.get("base_stats", {})
	if bs is Dictionary:
		u.base_stats = bs.duplicate(true)
	return u
