class_name PassiveInstance
extends RefCounted
## Экземпляр пассивного навыка (носитель со слотами модов).
## См. gen-sp/types.ts PassiveInstance: { id, templateId, global_level, uses_count, modSlots }.
## Растёт по-своему (PassiveProgress); поля те же, что у карты.

var id: String = ""
var template_id: String = ""
var global_level: int = 1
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


static func from_dict(d: Dictionary) -> PassiveInstance:
	var p := PassiveInstance.new()
	p.id = String(d.get("id", ""))
	p.template_id = String(d.get("template_id", ""))
	p.global_level = int(d.get("global_level", 1))
	p.uses_count = int(d.get("uses_count", 0))
	p.mod_slots = []
	for sd in d.get("mod_slots", []):
		p.mod_slots.append(ModSlotState.from_dict(sd))
	return p


func template() -> Dictionary:
	return PassivesCatalog.get_passive(template_id)
