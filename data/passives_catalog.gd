class_name PassivesCatalog
extends RefCounted
## Каталог пассивных навыков (PassiveTemplate). См. gen-sp/content/passiveTemplates.ts.
## Пассивка — носитель со слотами модов (как карта), но растёт иначе (см. PassiveProgress).

const PASSIVE_TEMPLATES: Array[Dictionary] = [
	{"id": "warrior_fortitude", "label": "Стойкость воина", "class_flavor": "warrior", "effect_kind": "stat_flat", "level_trigger": "on_damaged", "stat_id": "defense", "base_flat": 2, "ops": [], "enabled": true},
	{"id": "warrior_vigor", "label": "Ярость воина", "class_flavor": "warrior", "effect_kind": "stat_pct", "level_trigger": "on_damaged", "stat_id": "attack", "base_pct": 0.05, "ops": [], "enabled": true},
	{"id": "mage_arcane_focus", "label": "Концентрация мага", "class_flavor": "mage", "effect_kind": "stat_flat", "level_trigger": "on_card_attack", "stat_id": "skill", "base_flat": 1, "ops": [], "enabled": true},
	{"id": "ranger_keen_eye", "label": "Острый глаз", "class_flavor": "ranger", "effect_kind": "stat_pct", "level_trigger": "on_strike", "stat_id": "attack", "base_pct": 0.05, "ops": [], "enabled": true},
	{"id": "healer_blessing", "label": "Благословение", "class_flavor": "healer", "effect_kind": "stat_flat", "level_trigger": "on_card_heal", "stat_id": "heal", "base_flat": 2, "ops": [], "enabled": true},
	# Закрытые (enabled = false) — как в каноне: в оффер-пул не входят.
	{"id": "rogue_venom", "label": "Яд разбойника", "class_flavor": "rogue", "effect_kind": "proc", "level_trigger": "on_strike", "stat_id": "attack", "proc_chance": 0.15, "ops": [], "enabled": false},
]


static func all_passives() -> Array[Dictionary]:
	return PASSIVE_TEMPLATES


static func get_passive(id: String) -> Dictionary:
	for p in PASSIVE_TEMPLATES:
		if String(p.get("id", "")) == id:
			return p
	return {}


## Пул для оффера: enabled != false.
static func offer_pool() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in PASSIVE_TEMPLATES:
		if p.get("enabled", true) != false:
			out.append(p)
	return out


## Число слотов пассивок, которые можно экипировать (канон: PassiveEquipLoadout — 5).
static func passive_equip_capacity() -> int:
	return 5
