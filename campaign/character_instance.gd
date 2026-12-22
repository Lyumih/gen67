class_name CharacterInstance
extends RefCounted
## Персонаж кампании (данные-экземпляр). См. gen-sp/types.ts Character (подмножество MVP).
## Хранит ссылку на шаблон (template_id из UnitsCatalog), уровень и карту-носитель.

var id: String = ""
## Ссылка на шаблон героя (UnitsCatalog.HEROES[].id).
var template_id: String = ""
var unit_level: int = 1
## Карта-носитель Memento (может быть null).
var card: CardInstance = null
## Экипировка: slot -> id ItemInstance ("" = пусто). См. Equipment.
var equipment: Dictionary = Equipment.empty_equipment()
## Предметы персонажа (массив).
var items: Array[ItemInstance] = []
## Пассивные навыки персонажа (массив).
var passives: Array[PassiveInstance] = []
## Экипированные пассивки: 5 слотов id ("" = пусто). См. PassiveEquip.
var passive_equip: Array[String] = PassiveEquip.empty_equip()


func to_dict() -> Dictionary:
	var items_arr: Array = []
	for it in items:
		items_arr.append(it.to_dict())
	var passives_arr: Array = []
	for p in passives:
		passives_arr.append(p.to_dict())
	return {
		"id": id,
		"template_id": template_id,
		"unit_level": unit_level,
		"card": (card.to_dict() if card != null else null),
		"equipment": Equipment.normalize(equipment),
		"items": items_arr,
		"passives": passives_arr,
		"passive_equip": PassiveEquip.normalize(passive_equip),
	}


static func from_dict(d: Dictionary) -> CharacterInstance:
	var c := CharacterInstance.new()
	c.id = String(d.get("id", ""))
	c.template_id = String(d.get("template_id", ""))
	c.unit_level = int(d.get("unit_level", 1))
	var card_data = d.get("card", null)
	if card_data is Dictionary and not card_data.is_empty():
		c.card = CardInstance.from_dict(card_data)
	var eq_data = d.get("equipment", null)
	if eq_data is Dictionary:
		c.equipment = Equipment.normalize(eq_data)
	c.items = []
	for itd in d.get("items", []):
		if itd is Dictionary:
			c.items.append(ItemInstance.from_dict(itd))
	c.passives = []
	for pd in d.get("passives", []):
		if pd is Dictionary:
			c.passives.append(PassiveInstance.from_dict(pd))
	var pe_data = d.get("passive_equip", null)
	if pe_data is Array:
		var pe: Array[String] = []
		for v in pe_data:
			pe.append(String(v))
		c.passive_equip = PassiveEquip.normalize(pe)
	return c
