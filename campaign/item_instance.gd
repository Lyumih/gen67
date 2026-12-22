class_name ItemInstance
extends RefCounted
## Экземпляр предмета (экипировка). См. gen-sp/types.ts ItemInstance:
##   { id, templateId, itemLevel, modSlots: ModSlotState[] }
## Предмет — носитель модов (как карта), растёт L предмета (item_level).

var id: String = ""
var template_id: String = ""
## Уровень предмета (item_level).
var item_level: int = 1
var mod_slots: Array[ModSlotState] = []


func to_dict() -> Dictionary:
	var slots: Array = []
	for s in mod_slots:
		slots.append(s.to_dict())
	return {
		"id": id,
		"template_id": template_id,
		"item_level": item_level,
		"mod_slots": slots,
	}


static func from_dict(d: Dictionary) -> ItemInstance:
	var it := ItemInstance.new()
	it.id = String(d.get("id", ""))
	it.template_id = String(d.get("template_id", ""))
	it.item_level = int(d.get("item_level", 1))
	it.mod_slots = []
	for sd in d.get("mod_slots", []):
		it.mod_slots.append(ModSlotState.from_dict(sd))
	return it


## Шаблон предмета (для слота/цены/тегов).
func template() -> Dictionary:
	return ItemsCatalog.get_item(template_id)


## Слот предмета ('weapon'/'armor'/'accessory') или "".
func slot() -> String:
	return String(template().get("slot", ""))
