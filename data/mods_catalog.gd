class_name ModsCatalog
extends RefCounted
## Каталог модов (ModTemplate). Портировано с gen-sp/content/modTemplates.ts.
## Аддитивный срез: MVP-моды (enabled!=false — в оффер-пул).
## Шаблоны — Dictionary (ADR-006). Доступ: ModsCatalog.get_mod_template(id).

## MVP-моды (как в gen-sp). Описание (descriptionLines) — коротко, опционально.
const MVP_MODS: Array[Dictionary] = [
	{"id": "mod-damage-up", "label": "Усиление урона", "group": "damage", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "damage_mult", "base": 0.5, "scaleMode": "percent"}]},
	{"id": "mod-heal-up", "label": "Усиление лечения", "group": "survival", "tags": ["heal"], "requires": ["heal"], "ops": [{"kind": "heal_mult", "base": 0.5, "scaleMode": "percent"}]},
	{"id": "mod-range-up", "label": "Дальнобойность", "group": "utility", "tags": ["ranged"], "requires": ["ranged"], "ops": [{"kind": "range_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-aoe-range-up", "label": "Дальняя волна", "group": "utility", "tags": ["aoe"], "requires": ["aoe"], "ops": [{"kind": "range_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-melee-reach", "label": "Длинная рука", "group": "utility", "tags": ["melee"], "requires": ["melee"], "ops": [{"kind": "range_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-cooldown-down", "label": "Быстрая перезарядка", "group": "utility", "tags": ["skill"], "requires": ["skill"], "ops": [{"kind": "cooldown_add", "base": -1, "scaleMode": "flat"}]},
	{"id": "mod-aoe-size", "label": "Широкий охват", "group": "utility", "tags": ["aoe"], "requires": ["aoe"], "ops": [{"kind": "aoe_size_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-crit-chance", "label": "Критический удар", "group": "damage", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "crit_chance_add", "base": 0.15, "scaleMode": "percent"}]},
	{"id": "mod-hp-bonus-armor", "label": "Запас прочности", "group": "defense", "tags": ["armor"], "requires": ["armor"], "ops": [{"kind": "carrier_hp_add", "base": 3, "scaleMode": "flat"}]},
	{"id": "mod-hp-bonus-accessory", "label": "Живучесть", "group": "defense", "tags": ["accessory"], "requires": ["accessory"], "ops": [{"kind": "carrier_hp_add", "base": 3, "scaleMode": "flat"}]},
	{"id": "mod-armor-bonus", "label": "Укрепление", "group": "defense", "tags": ["armor"], "requires": ["armor"], "ops": [{"kind": "defense_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-weapon-damage", "label": "Острая сталь", "group": "damage", "tags": ["weapon", "attack"], "requires": ["weapon"], "ops": [{"kind": "damage_mult", "base": 0.4, "scaleMode": "percent"}]},
	{"id": "mod-mana-save", "label": "Экономия маны", "group": "utility", "tags": ["skill"], "requires": ["skill"], "enabled": true, "ops": [{"kind": "mana_cost_mult", "base": -0.2, "scaleMode": "percent"}]},
	{"id": "mod-initiative", "label": "Рывок", "group": "utility", "tags": ["accessory"], "requires": ["accessory"], "ops": [{"kind": "initiative_add", "base": 2, "scaleMode": "flat"}]},
	{"id": "mod-self-heal-on-use", "label": "Жизненная сила", "group": "survival", "tags": ["skill"], "requires": ["skill"], "ops": [{"kind": "self_heal_on_use", "base": 5, "scaleMode": "percent"}]},
	{"id": "mod-self-heal-on-attack", "label": "Кровожадность", "group": "survival", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "self_heal_on_use", "base": 5, "scaleMode": "percent"}]},
	{"id": "mod-lifesteal", "label": "Вампиризм", "group": "survival", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "lifesteal_pct", "base": 0.2, "scaleMode": "percent"}]},
	{"id": "mod-double-strike", "label": "Двойной удар", "group": "damage", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "proc_extra_hit", "baseChance": 0.25, "hits": 1}]},
	{"id": "mod-triple-strike", "label": "Тройной удар", "group": "damage", "tags": ["attack"], "requires": ["attack"], "ops": [{"kind": "proc_extra_hit", "baseChance": 0.1, "hits": 2}]},
	{"id": "mod-thorns", "label": "Шипы", "group": "defense", "tags": ["armor"], "requires": ["armor"], "ops": [{"kind": "reflect_on_hit", "base": 3, "scaleMode": "percent"}]},
	{"id": "mod-heal-on-hit-taken", "label": "Регенерация", "group": "survival", "tags": ["armor"], "requires": ["armor"], "ops": [{"kind": "self_heal_on_damaged", "base": 3, "scaleMode": "percent"}]},
	{"id": "mod-accessory-regen", "label": "Ободок стойкости", "group": "survival", "tags": ["accessory"], "requires": ["accessory"], "ops": [{"kind": "self_heal_on_damaged", "base": 3, "scaleMode": "percent"}]},
	{"id": "mod-aoe-center-bonus", "label": "Центр взрыва", "group": "damage", "tags": ["aoe"], "requires": ["aoe"], "ops": [{"kind": "aoe_center_damage_mult", "base": 1, "scaleMode": "percent"}]},
	{"id": "mod-ally-heal-splash", "label": "Окружение светом", "group": "survival", "tags": ["heal"], "requires": ["heal"], "ops": [{"kind": "heal_splash", "splashRatio": 0.5, "scaleMode": "percent"}]},
	{"id": "mod-poison-up", "label": "Концентрированный яд", "group": "damage", "tags": ["dot"], "requires": ["dot"], "enabled": false, "ops": [{"kind": "damage_mult", "base": 0.5, "scaleMode": "percent"}]},
	{"id": "mod-regen-up", "label": "Усиленная регенерация", "group": "survival", "tags": ["regen"], "requires": ["regen"], "enabled": false, "ops": [{"kind": "heal_mult", "base": 0.5, "scaleMode": "percent"}]},
	{"id": "mod-buff-duration", "label": "Длительный эффект", "group": "utility", "tags": ["buff"], "requires": ["buff"], "enabled": false, "ops": [{"kind": "cooldown_add", "base": 1, "scaleMode": "flat"}]},
	{"id": "mod-resurrect-hp", "label": "Возвращение к жизни", "group": "survival", "tags": ["resurrect"], "requires": ["resurrect"], "enabled": false, "ops": [{"kind": "heal_mult", "base": 0.1, "scaleMode": "percent"}]},
	{"id": "mod-debuff-range", "label": "Широкий дебафф", "group": "utility", "tags": ["debuff"], "requires": ["debuff"], "enabled": false, "ops": [{"kind": "range_add", "base": 1, "scaleMode": "flat"}]},
]


static func get_mod_template(id: String) -> Dictionary:
	for m in MVP_MODS:
		if String(m.get("id", "")) == id:
			return m
	return {}


## Пул для оффера: только enabled != false.
static func offer_pool() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in MVP_MODS:
		if m.get("enabled", true) != false:
			out.append(m)
	return out
