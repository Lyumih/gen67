class_name CardInstance
extends RefCounted
## Экземпляр карты умения (носитель). См. gen-sp/types.ts CardInstance.
##   { id, templateId, global_level, uses_count, modSlots: ModSlotState[] }
## global_level (L) растёт от использования; uses_count — счётчик.
## ModSlotState растут по вехам L (см. ModSlots).

var id: String = ""
var template_id: String = ""
## Уровень носителя (L). Старт 1.
var global_level: int = 1
## Количество использований.
var uses_count: int = 0
var mod_slots: Array[ModSlotState] = []


func to_dict() -> Dictionary:
	var slots: Array = []
	for s in mod_slots:
		slots.append(s.to_dict())
	return {
		"id": id,
		"template_id": template_id,
		"global_level": global_level,
		"uses_count": uses_count,
		"mod_slots": slots,
	}


static func from_dict(d: Dictionary) -> CardInstance:
	var c := CardInstance.new()
	c.id = String(d.get("id", ""))
	c.template_id = String(d.get("template_id", ""))
	c.global_level = int(d.get("global_level", 1))
	c.uses_count = int(d.get("uses_count", 0))
	c.mod_slots = []
	for sd in d.get("mod_slots", []):
		c.mod_slots.append(ModSlotState.from_dict(sd))
	return c
