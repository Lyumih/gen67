class_name Squad
extends RefCounted
## Слоты отряда в хабе. См. gen-sp/types.ts CampaignState.squad: (string | null)[].
## Хранит id персонажей (CharacterInstance.id) в слотах; пустой слот — "".

## Размер отряда по умолчанию (MVP).
const DEFAULT_CAPACITY: int = 4

var capacity: int = DEFAULT_CAPACITY
## Массив id: "" = пустой слот.
var slots: Array[String] = []


func _init(cap: int = DEFAULT_CAPACITY) -> void:
	capacity = cap
	slots = []
	for i in range(cap):
		slots.append("")


## Первый свободный слот или -1.
func first_free_slot() -> int:
	for i in range(slots.size()):
		if slots[i] == "":
			return i
	return -1


func is_full() -> bool:
	return first_free_slot() == -1


func add_character(character_id: String) -> bool:
	if character_id == "" or slots.has(character_id):
		return false
	var idx := first_free_slot()
	if idx == -1:
		return false
	slots[idx] = character_id
	return true


func remove_character(character_id: String) -> bool:
	var idx := slots.find(character_id)
	if idx == -1:
		return false
	slots[idx] = ""
	return true


func member_ids() -> Array[String]:
	var out: Array[String] = []
	for s in slots:
		if s != "":
			out.append(s)
	return out


func to_dict() -> Dictionary:
	return {"capacity": capacity, "slots": slots}


static func from_dict(d: Dictionary) -> Squad:
	var cap := int(d.get("capacity", DEFAULT_CAPACITY))
	var sq := Squad.new(cap)
	var src: Array = d.get("slots", [])
	for i in range(min(src.size(), cap)):
		sq.slots[i] = String(src[i])
	return sq
