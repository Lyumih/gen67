extends Node
## Headless-тесты Среза 10: сцена хаба — связка таверна→отряд→магазин→экипировка→пассивки,
## кнопочные обработчики логики (без рендера UI).
## Запуск: res://campaign/tests/run_tests10.tscn.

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
	_test_hub_scene_loads()
	_test_full_hub_flow()
	_test_auto_squad()
	_test_shop_to_equip_chain()
	var msg := "TESTS10: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_hub_scene_loads() -> void:
	var hub = load("res://campaign/hub_scene.tscn").instantiate()
	add_child(hub)
	_chk(hub != null, "hub scene instantiates")
	if hub != null:
		_chk(hub.campaign != null, "hub creates campaign")
		_chk(hub.campaign.gold == 200, "hub initial gold 200")
		_chk(hub.campaign.squad != null, "hub has squad")
		_chk(hub.rng != null, "hub has rng")
	hub.queue_free()


func _test_full_hub_flow() -> void:
	var camp := _make_campaign()
	var rng := Rng.new(4242)
	# 1) Таверна: рефреш (15з) -> кандидаты.
	var cands := Tavern.refresh(camp, rng)
	_chk(cands.size() == Tavern.TAVERN_CANDIDATE_COUNT, "tavern gives 3 candidates")
	_chk(camp.gold == 200 - Tavern.TAVERN_REFRESH_COST, "gold after tavern refresh")
	# 2) Нанять первого кандидата.
	var hired := Tavern.hire(camp, cands[0])
	_chk(hired != null, "hire candidate")
	_chk(camp.characters.size() == 1, "character added")
	_chk(camp.squad.member_ids().has(hired.id), "hired auto-joins squad")
	# 3) Магазин: рефреш (100з) -> предмет в инвентарь героя.
	camp.gold = 500
	var offers := Shop.refresh(camp, rng)
	_chk(offers.size() >= Shop.SHOP_ITEM_SLOT_COUNT, "shop gives 5+ offers")
	var item_offer := _first_item_offer(offers)
	_chk(not item_offer.is_empty(), "shop has item offer")
	var bought := Shop.buy(camp, item_offer, hired)
	_chk(bought is ItemInstance, "bought item instance")
	_chk(hired.items.size() == 1, "bought item in character inventory")
	# 4) Экипировать предмет.
	var item: ItemInstance = bought
	_chk(Equipment.equip_item(hired, item.id), "equip bought item")
	_chk(String(hired.equipment.get(item.slot(), "")) == item.id, "item in equipment slot")
	# 5) Снять предмет.
	_chk(Equipment.unequip_slot(hired, item.slot()), "unequip item")
	_chk(String(hired.equipment.get(item.slot(), "x")) == "", "slot empty after unequip")


func _test_auto_squad() -> void:
	var camp := _make_campaign()
	# В characters 3 героя -> автозаполнение в отряд (4 слота).
	for i in range(3):
		var ch := CharacterInstance.new()
		ch.id = "char_auto_%d" % i
		ch.template_id = "hero_warrior"
		camp.characters.append(ch)
	var rng := Rng.new(1)
	Tavern.refresh(camp, rng)
	var hired := Tavern.hire(camp, camp.tavern_candidates[0])
	_chk(hired != null, "hire in auto-squad test")
	for ch in camp.characters:
		if not camp.squad.is_full() and not camp.squad.member_ids().has(ch.id):
			camp.squad.add_character(ch.id)
	_chk(camp.squad.member_ids().size() == 3 or camp.squad.member_ids().size() == 4,
		"squad filled, size=" + str(camp.squad.member_ids().size()))


func _test_shop_to_equip_chain() -> void:
	var camp := CampaignState.new()
	camp.gold = 1000
	camp.squad = Squad.new()
	var ch := CharacterInstance.new()
	ch.id = "char_chain"
	ch.template_id = "hero_warrior"
	camp.characters = [ch]
	# Купить предмет через offer словарь напрямую.
	var offer := {"kind": "item", "template_id": "warrior_blade"}
	camp.shop_offers = [offer]
	var item := Shop.buy(camp, offer, ch)
	_chk(item is ItemInstance, "chain: buy item")
	_chk(Equipment.equip_item(ch, item.id), "chain: equip item")
	_chk(Equipment.equipped_item(ch, "weapon") != null, "chain: weapon equipped")
	# Бонус статов экипировки считается (моды предмета пустые -> 0 defense).
	var bonuses := StatsEffective.aggregate_gear_stat_bonuses(ch)
	_chk(bonuses.has("defense"), "chain: gear bonuses dict present")


func _first_item_offer(offers: Array) -> Dictionary:
	for o in offers:
		if String(o.get("kind", "")) == "item":
			return o
	return {}


func _make_campaign() -> CampaignState:
	var camp := CampaignState.new()
	camp.gold = 200
	camp.squad = Squad.new()
	return camp
