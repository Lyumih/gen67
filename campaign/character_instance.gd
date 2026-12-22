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


func to_dict() -> Dictionary:
	return {
		"id": id,
		"template_id": template_id,
		"unit_level": unit_level,
		"card": (card.to_dict() if card != null else null),
	}


static func from_dict(d: Dictionary) -> CharacterInstance:
	var c := CharacterInstance.new()
	c.id = String(d.get("id", ""))
	c.template_id = String(d.get("template_id", ""))
	c.unit_level = int(d.get("unit_level", 1))
	var card_data = d.get("card", null)
	if card_data is Dictionary and not card_data.is_empty():
		c.card = CardInstance.from_dict(card_data)
	return c
