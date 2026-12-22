class_name Equipment
extends RefCounted
## Экипировка персонажа: 3 слота (weapon/armor/accessory), слот -> id ItemInstance.
## См. gen-sp/types.ts Character.equipment: Record<EquipmentSlot, string | null>.
## Пустой слот — "".


## Новая заготовка экипировки: все слоты пустые.
static func empty_equipment() -> Dictionary:
	var eq := {}
	for slot in ItemsCatalog.EQUIPMENT_SLOTS:
		eq[slot] = ""
	return eq


## Нормализовать (дополнить недостающие ключи пустыми).
static func normalize(eq: Dictionary) -> Dictionary:
	var out := empty_equipment()
	for slot in ItemsCatalog.EQUIPMENT_SLOTS:
		if eq.has(slot):
			out[slot] = String(eq[slot])
	return out


## Надеть предмет в его слот. Возвращает true при успехе.
## Требует, что item_id есть в items персонажа и слот валиден.
static func equip_item(character: CharacterInstance, item_id: String) -> bool:
	if character == null:
		return false
	var item := _find_item(character, item_id)
	if item == null:
		return false
	var slot := item.slot()
	if slot == "" or not ItemsCatalog.is_valid_slot(slot):
		return false
	character.equipment[slot] = item_id
	return true


## Снять предмет из слота. Возвращает true, если слот был занят.
static func unequip_slot(character: CharacterInstance, slot: String) -> bool:
	if character == null or not ItemsCatalog.is_valid_slot(slot):
		return false
	if String(character.equipment.get(slot, "")) == "":
		return false
	character.equipment[slot] = ""
	return true


## Надетый предмет в слоте (ItemInstance или null).
static func equipped_item(character: CharacterInstance, slot: String) -> ItemInstance:
	if character == null:
		return null
	var item_id := String(character.equipment.get(slot, ""))
	if item_id == "":
		return null
	return _find_item(character, item_id)


## Все надетые предметы (массив ItemInstance).
static func equipped_items(character: CharacterInstance) -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for slot in ItemsCatalog.EQUIPMENT_SLOTS:
		var it := equipped_item(character, slot)
		if it != null:
			out.append(it)
	return out


static func _find_item(character: CharacterInstance, item_id: String) -> ItemInstance:
	for it in character.items:
		if it.id == item_id:
			return it
	return null
