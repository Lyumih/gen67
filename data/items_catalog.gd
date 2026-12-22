class_name ItemsCatalog
extends RefCounted
## Каталог предметов (ItemTemplate). Портировано с gen-sp/content/itemTemplates.ts.
## Шаблоны — Dictionary (ADR-006). Слоты: weapon | armor | accessory.

const EQUIPMENT_SLOTS: Array[String] = ["weapon", "armor", "accessory"]

const ITEM_TEMPLATES: Array[Dictionary] = [
	{"id": "wooden_sword", "slot": "weapon", "shop_price": 10, "hp_pct_per_level": 0, "damage_pct_per_level": 1, "label": "Деревянный меч", "tags": ["weapon", "attack", "melee"]},
	{"id": "leather_armor", "slot": "armor", "shop_price": 15, "hp_pct_per_level": 2, "damage_pct_per_level": 0, "label": "Кожаная броня", "tags": ["armor", "defense"]},
	{"id": "copper_ring", "slot": "accessory", "shop_price": 20, "hp_pct_per_level": 1, "damage_pct_per_level": 1, "label": "Медное кольцо", "tags": ["accessory"]},
	{"id": "warrior_blade", "slot": "weapon", "shop_price": 35, "hp_pct_per_level": 0, "damage_pct_per_level": 1, "label": "Клинок воина", "tags": ["weapon", "attack", "melee"], "recommended_class_id": "warrior", "mod_affinity": ["mod-weapon-damage", "mod-crit-chance", "mod-double-strike"]},
	{"id": "warrior_plate", "slot": "armor", "shop_price": 40, "hp_pct_per_level": 3, "damage_pct_per_level": 0, "label": "Латы", "tags": ["armor", "defense"], "recommended_class_id": "warrior", "mod_affinity": ["mod-armor-bonus", "mod-hp-bonus-armor", "mod-thorns"]},
	{"id": "warrior_signet", "slot": "accessory", "shop_price": 30, "hp_pct_per_level": 2, "damage_pct_per_level": 1, "label": "Печатка воина", "tags": ["accessory"], "recommended_class_id": "warrior", "mod_affinity": ["mod-initiative", "mod-hp-bonus-accessory"]},
	{"id": "mage_staff", "slot": "weapon", "shop_price": 40, "hp_pct_per_level": 0, "damage_pct_per_level": 1, "label": "Посох мага", "tags": ["weapon", "attack", "ranged"], "recommended_class_id": "mage", "mod_affinity": ["mod-damage-up", "mod-mana-save"]},
	{"id": "mage_robe", "slot": "armor", "shop_price": 30, "hp_pct_per_level": 3, "damage_pct_per_level": 0, "label": "Мантия мага", "tags": ["armor", "defense"], "recommended_class_id": "mage", "mod_affinity": ["mod-armor-bonus", "mod-hp-bonus-armor"]},
	{"id": "ranger_bow", "slot": "weapon", "shop_price": 35, "hp_pct_per_level": 0, "damage_pct_per_level": 1, "label": "Лук лучника", "tags": ["weapon", "attack", "ranged"], "recommended_class_id": "ranger", "mod_affinity": ["mod-range-up", "mod-crit-chance"]},
]


static func all_items() -> Array[Dictionary]:
	return ITEM_TEMPLATES


static func get_item(id: String) -> Dictionary:
	for it in ITEM_TEMPLATES:
		if String(it.get("id", "")) == id:
			return it
	return {}


## Предметы, которые можно надеть в слот.
static func items_for_slot(slot: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in ITEM_TEMPLATES:
		if String(it.get("slot", "")) == slot:
			out.append(it)
	return out


static func is_valid_slot(slot: String) -> bool:
	return EQUIPMENT_SLOTS.has(slot)
