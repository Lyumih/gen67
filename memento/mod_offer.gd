class_name ModOffer
extends RefCounted
## Оффер модов (слот предлагает выбрать один из 3–4). См. gen-sp/types.ts ModOffer.

var mod_ids: Array[String] = []
var roll_seed: int = 0


func to_dict() -> Dictionary:
	return {"mod_ids": mod_ids.duplicate(), "roll_seed": roll_seed}


static func from_dict(d: Dictionary) -> ModOffer:
	var o := ModOffer.new()
	o.mod_ids = []
	for id in d.get("mod_ids", []):
		o.mod_ids.append(String(id))
	o.roll_seed = int(d.get("roll_seed", 0))
	return o
