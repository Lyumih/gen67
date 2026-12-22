extends Node
## Headless-тесты Среза 7: каталоги предметов/пассивок, экипировка, passive_equip, сериализация.
## Запуск: res://campaign/tests/run_tests7.tscn.

var _p: int = 0
var _f: int = 0
var _fails: Array[String] = []


func _chk(cond: bool, label: String) -> void:
	if cond:
		_p += 1
	else:
		_f += 1
		_fails.append(label)


func _ready() -> void:
	_test_items_catalog()
	_test_passives_catalog()
	_test_item_instance()
	_test_equipment()
	_test_passive_equip()
	_test_character_roundtrip()
	var msg := "TESTS7: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_items_catalog() -> void:
	_chk(ItemsCatalog.all_items().size() >= 6, "items catalog has >= 6")
	_chk(ItemsCatalog.EQUIPMENT_SLOTS.size() == 3, "3 equipment slots")
	_chk(ItemsCatalog.is_valid_slot("weapon"), "weapon valid slot")
	_chk(ItemsCatalog.is_valid_slot("armor"), "armor valid slot")
	_chk(ItemsCatalog.is_valid_slot("accessory"), "accessory valid slot")
	_chk(not ItemsCatalog.is_valid_slot("head"), "head invalid slot")
	var w := ItemsCatalog.get_item("wooden_sword")
	_chk(String(w.get("slot", "")) == "weapon", "wooden_sword is weapon")
	_chk(int(w.get("shop_price", 0)) == 10, "wooden_sword price 10")
	_chk(ItemsCatalog.get_item("nope").is_empty(), "missing item -> empty dict")
	_chk(ItemsCatalog.items_for_slot("weapon").size() >= 2, "weapons for slot >= 2")


func _test_passives_catalog() -> void:
	_chk(PassivesCatalog.all_passives().size() >= 5, "passives catalog has >= 5")
	_chk(PassivesCatalog.passive_equip_capacity() == 5, "passive equip capacity == 5")
	_chk(PassivesCatalog.offer_pool().size() >= 4, "offer pool >= 4 enabled passives")
	for p in PassivesCatalog.offer_pool():
		_chk(p.get("enabled", true) != false, "offer pool only enabled")
	var p := PassivesCatalog.get_passive("warrior_fortitude")
	_chk(String(p.get("effect_kind", "")) == "stat_flat", "fortitude stat_flat")
	_chk(int(p.get("base_flat", 0)) == 2, "fortitude base_flat 2")
	_chk(not PassivesCatalog.get_passive("rogue_venom").is_empty(), "disabled passive lookup ok")
	_chk(PassivesCatalog.get_passive("nope").is_empty(), "missing passive -> empty")


func _test_item_instance() -> void:
	var it := ItemInstance.new()
	it.id = "item_1"
	it.template_id = "warrior_blade"
	it.item_level = 3
	it.mod_slots = [ModSlotState.filled("mod-weapon-damage", 1)]
	_chk(it.slot() == "weapon", "item slot from template")
	_chk(String(it.template().get("label", "")) != "", "item template label exists")
	var d := it.to_dict()
	var it2 := ItemInstance.from_dict(d)
	_chk(it2.id == "item_1", "item roundtrip id")
	_chk(it2.template_id == "warrior_blade", "item roundtrip template")
	_chk(it2.item_level == 3, "item roundtrip level")
	_chk(it2.mod_slots.size() == 1, "item roundtrip slots")
	_chk(it2.mod_slots[0].template_id == "mod-weapon-damage", "item roundtrip slot template")
	_chk(it2.mod_slots[0].lm == 1, "item roundtrip slot lm")


func _test_equipment() -> void:
	var ch := _make_char()
	# Предметы в bag (не надетые)
	var blade := _make_item("it_blade", "warrior_blade")
	var plate := _make_item("it_plate", "warrior_plate")
	ch.items = [blade, plate]
	# Изначально все слоты пустые.
	_chk(String(ch.equipment.get("weapon", "x")) == "", "weapon empty initially")
	_chk(String(ch.equipment.get("armor", "x")) == "", "armor empty initially")
	_chk(Equipment.equipped_items(ch).is_empty(), "no equipped items initially")
	# Надеть клинок — попадёт в weapon.
	_chk(Equipment.equip_item(ch, "it_blade"), "equip blade ok")
	_chk(String(ch.equipment.get("weapon", "")) == "it_blade", "blade in weapon slot")
	_chk(Equipment.equipped_items(ch).size() == 1, "1 equipped item")
	_chk(Equipment.equipped_item(ch, "weapon") != null, "equipped_item weapon not null")
	# Надеть латы — в armor.
	_chk(Equipment.equip_item(ch, "it_plate"), "equip plate ok")
	_chk(String(ch.equipment.get("armor", "")) == "it_plate", "plate in armor slot")
	_chk(Equipment.equipped_items(ch).size() == 2, "2 equipped items")
	# Заменить оружие другим — слот перезаписывается.
	var sword := _make_item("it_sword", "wooden_sword")
	ch.items.append(sword)
	_chk(Equipment.equip_item(ch, "it_sword"), "equip sword into weapon slot")
	_chk(String(ch.equipment.get("weapon", "")) == "it_sword", "weapon replaced by sword")
	# Несуществующий предмет не надеть.
	_chk(Equipment.equip_item(ch, "nope") == false, "unknown item cannot be equipped")
	# Снять weapon.
	_chk(Equipment.unequip_slot(ch, "weapon"), "unequip weapon ok")
	_chk(String(ch.equipment.get("weapon", "x")) == "", "weapon empty after unequip")
	_chk(Equipment.unequip_slot(ch, "weapon") == false, "unequip empty slot -> false")
	_chk(Equipment.unequip_slot(ch, "nope") == false, "unequip invalid slot -> false")


func _test_passive_equip() -> void:
	var ch := _make_char()
	ch.passive_equip = PassiveEquip.empty_equip()
	_chk(ch.passive_equip.size() == 5, "passive_equip has 5 slots")
	var p1 := _make_passive("p1", "warrior_fortitude")
	var p2 := _make_passive("p2", "warrior_vigor")
	var p3 := _make_passive("p3", "mage_arcane_focus")
	ch.passives = [p1, p2, p3]
	_chk(PassiveEquip.equipped_passives(ch).is_empty(), "no passives equipped initially")
	_chk(PassiveEquip.is_full(ch.passive_equip) == false, "not full initially")
	_chk(PassiveEquip.equip_passive(ch, "p1"), "equip p1 ok")
	_chk(ch.passive_equip[0] == "p1", "p1 in slot 0")
	_chk(PassiveEquip.equip_passive(ch, "p2"), "equip p2 ok")
	_chk(ch.passive_equip[1] == "p2", "p2 in slot 1")
	_chk(PassiveEquip.equip_passive(ch, "p1") == false, "cannot equip same passive twice")
	_chk(PassiveEquip.unequip_passive(ch, "p1"), "unequip p1 ok")
	_chk(ch.passive_equip[0] == "", "slot 0 empty after unequip")
	_chk(PassiveEquip.unequip_passive(ch, "p1") == false, "unequip not-equipped passive false")
	_chk(PassiveEquip.equip_passive(ch, "p1"), "equip p1 into slot 0 again")
	_chk(PassiveEquip.equipped_passives(ch).size() == 2, "2 passives equipped")
	# Заполнить все 5 слотов и проверить is_full.
	ch.passive_equip = ["a", "b", "c", "d", "e"]
	_chk(PassiveEquip.is_full(ch.passive_equip), "full after 5 slots filled")
	_chk(PassiveEquip.first_free_slot(ch.passive_equip) == -1, "no free slot when full")


func _test_character_roundtrip() -> void:
	var ch := _make_char()
	ch.equipment["weapon"] = "it_blade"
	ch.items = [_make_item("it_blade", "warrior_blade")]
	var p := _make_passive("p1", "warrior_fortitude")
	ch.passives = [p]
	ch.passive_equip = PassiveEquip.empty_equip()
	ch.passive_equip[0] = "p1"
	var d := ch.to_dict()
	var ch2 := CharacterInstance.from_dict(d)
	_chk(String(ch2.equipment.get("weapon", "")) == "it_blade", "equipment weapon roundtrip")
	_chk(ch2.items.size() == 1, "items roundtrip size")
	_chk(ch2.passives.size() == 1, "passives roundtrip size")
	_chk(ch2.passive_equip.size() == 5, "passive_equip size roundtrip")
	_chk(ch2.passive_equip[0] == "p1", "passive_equip slot0 roundtrip")
	_chk(ch2.equipment.size() == 3, "equipment has all 3 slots after roundtrip")


func _make_char() -> CharacterInstance:
	var ch := CharacterInstance.new()
	ch.id = "char_1"
	ch.template_id = "hero_warrior"
	ch.unit_level = 1
	return ch


func _make_item(id: String, template_id: String) -> ItemInstance:
	var it := ItemInstance.new()
	it.id = id
	it.template_id = template_id
	it.item_level = 1
	it.mod_slots = []
	return it


func _make_passive(id: String, template_id: String) -> PassiveInstance:
	var p := PassiveInstance.new()
	p.id = id
	p.template_id = template_id
	p.global_level = 1
	p.uses_count = 0
	p.mod_slots = []
	return p
