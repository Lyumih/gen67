class_name PassiveEquip
extends RefCounted
## Экипировка пассивных навыков: 5 слотов (канон PassiveEquipLoadout — 5).
## См. gen-sp/types.ts Character.passiveEquip: (string | null)[5] (в Godot "" = пусто).

const CAPACITY: int = 5


## Пустой лоадаут: capacity пустых слотов.
static func empty_equip(capacity: int = CAPACITY) -> Array[String]:
	var out: Array[String] = []
	for i in range(capacity):
		out.append("")
	return out


## Нормализовать длину/spacing (дополнить пустыми до capacity).
static func normalize(equip: Array[String], capacity: int = CAPACITY) -> Array[String]:
	var out: Array[String] = []
	for i in range(capacity):
		out.append(String(equip[i]) if i < equip.size() else "")
	return out


static func first_free_slot(equip: Array[String]) -> int:
	for i in range(equip.size()):
		if equip[i] == "":
			return i
	return -1


static func is_full(equip: Array[String]) -> bool:
	return first_free_slot(equip) == -1


## Экипировать пассивку (по id PassiveInstance) в первый свободный слот.
## Возвращает true при успехе.
static func equip_passive(character: CharacterInstance, passive_id: String) -> bool:
	if character == null:
		return false
	if _find_passive(character, passive_id) == null:
		return false
	if character.passive_equip.has(passive_id):
		return false
	var idx := first_free_slot(character.passive_equip)
	if idx == -1:
		return false
	character.passive_equip[idx] = passive_id
	return true


## Снять пассивку по id. Возвращает true, если была экипирована.
static func unequip_passive(character: CharacterInstance, passive_id: String) -> bool:
	if character == null:
		return false
	var idx := character.passive_equip.find(passive_id)
	if idx == -1:
		return false
	character.passive_equip[idx] = ""
	return true


## Экипированные пассивки (массив PassiveInstance).
static func equipped_passives(character: CharacterInstance) -> Array[PassiveInstance]:
	var out: Array[PassiveInstance] = []
	if character == null:
		return out
	for pid in character.passive_equip:
		if pid == "":
			continue
		var p := _find_passive(character, pid)
		if p != null:
			out.append(p)
	return out


static func _find_passive(character: CharacterInstance, passive_id: String) -> PassiveInstance:
	for p in character.passives:
		if p.id == passive_id:
			return p
	return null
