class_name UnitsCatalog
extends RefCounted
## Каталог юнитов (массив записей-Dictionary). См. ADR-006.
## Минимум под Срез 1: 2–3 героя, 2–3 врага, 1 босс — «массив, а не одиночка».
## Шаблоны — чистые данные; экземпляры юнитов создаются из них (CombatUnit).

## Герои (классы). Поля: id, label, max_hp, initiative, hire_price, side.
## hire_price — цена найма в таверне (канон gen-sp/content/characterClasses.ts).
const HEROES: Array[Dictionary] = [
	{
		"id": "hero_warrior",
		"label": "Воин",
		"max_hp": 20,
		"initiative": 10,
		"hire_price": 25,
		"base_melee_damage": CombatTypes.HERO_BASIC_MELEE_DAMAGE,
		"base_ranged_damage": CombatTypes.HERO_BASIC_RANGED_DAMAGE,
		"ranged_max_range": CombatTypes.HERO_BASIC_RANGED_MAX_RANGE,
		# Срез 13 (канон STARTER_HERO_BASE_STATS): defense/attack/critChance для крита/брони.
		"defense": 2,
		"attack": 3,
		"crit_chance": 3,
	},
	{
		"id": "hero_mage",
		"label": "Маг",
		"max_hp": 12,
		"initiative": 12,
		"hire_price": 35,
		"base_melee_damage": CombatTypes.HERO_BASIC_MELEE_DAMAGE,
		"base_ranged_damage": CombatTypes.HERO_BASIC_RANGED_DAMAGE,
		"ranged_max_range": CombatTypes.HERO_BASIC_RANGED_MAX_RANGE,
		"defense": 0,
		"attack": 2,
		"crit_chance": 8,
	},
	{
		"id": "hero_ranger",
		"label": "Лучник",
		"max_hp": 14,
		"initiative": 13,
		"hire_price": 30,
		"base_melee_damage": CombatTypes.HERO_BASIC_MELEE_DAMAGE,
		"base_ranged_damage": CombatTypes.HERO_BASIC_RANGED_DAMAGE,
		"ranged_max_range": CombatTypes.HERO_BASIC_RANGED_MAX_RANGE,
		"defense": 1,
		"attack": 3,
		"crit_chance": 5,
	},
	{
		"id": "hero_healer",
		"label": "Целитель",
		"max_hp": 13,
		"initiative": 11,
		"hire_price": 32,
		"base_melee_damage": CombatTypes.HERO_BASIC_MELEE_DAMAGE,
		"base_ranged_damage": CombatTypes.HERO_BASIC_RANGED_DAMAGE,
		"ranged_max_range": CombatTypes.HERO_BASIC_RANGED_MAX_RANGE,
		"defense": 2,
		"attack": 1,
		"crit_chance": 3,
	},
	{
		"id": "hero_rogue",
		"label": "Разбойник",
		"max_hp": 15,
		"initiative": 14,
		"hire_price": 28,
		"base_melee_damage": CombatTypes.HERO_BASIC_MELEE_DAMAGE,
		"base_ranged_damage": CombatTypes.HERO_BASIC_RANGED_DAMAGE,
		"ranged_max_range": CombatTypes.HERO_BASIC_RANGED_MAX_RANGE,
		"defense": 1,
		"attack": 3,
		"crit_chance": 12,
	},
]

## Враги (архетипы). Поля: id, label, race_id, hp, initiative, damage.
const ENEMIES: Array[Dictionary] = [
	{
		"id": "enemy_goblin",
		"label": "Гоблин",
		"race_id": "beast",
		"max_hp": 8,
		"initiative": 11,
		"damage": 3,
	},
	{
		"id": "enemy_skeleton",
		"label": "Скелет",
		"race_id": "undead",
		"max_hp": 10,
		"initiative": 9,
		"damage": 4,
	},
	{
		"id": "enemy_wolf",
		"label": "Волк",
		"race_id": "beast",
		"max_hp": 7,
		"initiative": 12,
		"damage": 3,
	},
]

## Босс.
const BOSSES: Array[Dictionary] = [
	{
		"id": "boss_ogre",
		"label": "Огр",
		"race_id": "orc",
		"max_hp": 30,
		"initiative": 7,
		"damage": 6,
	},
]


static func all_heroes() -> Array[Dictionary]:
	return HEROES


static func get_hero(id: String) -> Dictionary:
	for h in HEROES:
		if h.get("id", "") == id:
			return h
	return {}


static func get_enemy(id: String) -> Dictionary:
	for e in ENEMIES:
		if e.get("id", "") == id:
			return e
	for b in BOSSES:
		if b.get("id", "") == id:
			return b
	return {}


## Создаёт CombatUnit-экземпляр героя из шаблона (поля hp/level задаёт сценарий).
static func make_unit(template: Dictionary, side: int, x: int, y: int, unit_level: int = 1) -> CombatUnit:
	var u := CombatUnit.new()
	u.id = String(template.get("id", "")) + "_%d_%d" % [x, y]
	u.side = side
	u.x = x
	u.y = y
	u.unit_level = unit_level
	u.max_hp = int(template.get("max_hp", 1))
	u.hp = u.max_hp
	u.initiative_base = int(template.get("initiative", CombatTypes.DEFAULT_INITIATIVE))
	u.display_name = String(template.get("label", ""))
	u.archetype_id = String(template.get("id", ""))
	u.race_id = String(template.get("race_id", ""))
	# Срез 13: базовые статы юнита (для крита/защиты и %-пассивок).
	if template.has("defense") or template.has("attack") or template.has("crit_chance"):
		u.base_stats = {
			"defense": int(template.get("defense", 0)),
			"attack": int(template.get("attack", 0)),
			"critChance": int(template.get("crit_chance", 0)),
			"health": int(template.get("max_hp", u.max_hp)),
			"initiative": int(template.get("initiative", u.initiative_base)),
		}
	return u
