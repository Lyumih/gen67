extends Node
## Headless-тесты Среза 9: магазин (офферы, цены, покупка, рефреш, сериализация).
## Запуск: res://campaign/tests/run_tests9.tscn.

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
	_test_constants()
	_test_generate_offers()
	_test_determinism()
	_test_offer_price()
	_test_buy_item()
	_test_buy_passive()
	_test_buy_no_gold()
	_test_refresh()
	_test_roundtrip()
	var msg := "TESTS9: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_constants() -> void:
	_chk(Shop.SHOP_ITEM_SLOT_COUNT == 5, "SHOP_ITEM_SLOT_COUNT == 5")
	_chk(Shop.SHOP_SKILL_OFFER_CHANCE == 0.03, "skill offer chance 0.03")
	_chk(Shop.SHOP_PASSIVE_OFFER_CHANCE == 0.03, "passive offer chance 0.03")
	_chk(Shop.SHOP_SKILL_PRICE == 1000, "skill price 1000")
	_chk(Shop.SHOP_PASSIVE_PRICE == 1000, "passive price 1000")
	_chk(Shop.SHOP_REFRESH_COST == 100, "refresh cost 100")


func _test_generate_offers() -> void:
	var rng := Rng.new(12345)
	var offers := Shop.generate_offers(rng)
	var items := 0
	for o in offers:
		if String(o.get("kind", "")) == "item":
			items += 1
		_chk(String(o.get("template_id", "")) != "", "offer has template_id")
		_chk(String(o.get("kind", "")) in ["item", "skill", "passive"], "offer kind valid")
	_chk(items == 5, "exactly 5 item offers, got " + str(items))
	# Уникальность предметов (без повторов).
	var seen := {}
	for o in offers:
		if String(o.get("kind", "")) == "item":
			var tid := String(o.get("template_id", ""))
			_chk(not seen.has(tid), "item offers unique: " + tid)
			seen[tid] = true
	# Все предложенные предметы есть в каталоге.
	for o in offers:
		if String(o.get("kind", "")) == "item":
			_chk(not ItemsCatalog.get_item(String(o.get("template_id", ""))).is_empty(),
				"item offer exists in catalog")


func _test_determinism() -> void:
	var a := Shop.generate_offers(Rng.new(777))
	var b := Shop.generate_offers(Rng.new(777))
	_chk(a.size() == b.size(), "same seed same offer count")
	for i in range(a.size()):
		_chk(String(a[i].get("template_id", "")) == String(b[i].get("template_id", "")), "same seed offer " + str(i))
		_chk(String(a[i].get("kind", "")) == String(b[i].get("kind", "")), "same seed kind " + str(i))


func _test_offer_price() -> void:
	_chk(Shop.offer_price({"kind": "item", "template_id": "wooden_sword"}) == 10, "price wooden_sword 10")
	_chk(Shop.offer_price({"kind": "item", "template_id": "warrior_plate"}) == 40, "price warrior_plate 40")
	_chk(Shop.offer_price({"kind": "skill", "template_id": "x"}) == 1000, "price skill 1000")
	_chk(Shop.offer_price({"kind": "passive", "template_id": "x"}) == 1000, "price passive 1000")
	_chk(Shop.offer_price({"kind": "item", "template_id": "nope"}) == 0, "unknown item price 0")
	_chk(Shop.offer_price({"kind": "nope", "template_id": "x"}) == 0, "unknown kind price 0")


func _test_buy_item() -> void:
	var camp := CampaignState.new()
	camp.gold = 100
	var ch := _make_char()
	camp.characters = [ch]
	var offer := {"kind": "item", "template_id": "warrior_blade"}
	camp.shop_offers = [offer]
	var obj := Shop.buy(camp, offer, ch)
	_chk(obj is ItemInstance, "buy item returns ItemInstance")
	_chk(camp.gold == 65, "gold 100-35=65, got " + str(camp.gold))
	_chk(ch.items.size() == 1, "item added to character items")
	if obj is ItemInstance:
		_chk(obj.template_id == "warrior_blade", "item template_id correct")
		_chk(obj.slot() == "weapon", "item slot from template")
	_chk(camp.shop_offers.is_empty(), "bought offer removed from shop")


func _test_buy_passive() -> void:
	var camp := CampaignState.new()
	camp.gold = 1200
	var ch := _make_char()
	var offer := {"kind": "passive", "template_id": "warrior_fortitude"}
	camp.shop_offers = [offer]
	var obj := Shop.buy(camp, offer, ch)
	_chk(obj is PassiveInstance, "buy passive returns PassiveInstance")
	_chk(camp.gold == 200, "gold 1200-1000=200, got " + str(camp.gold))
	_chk(ch.passives.size() == 1, "passive added to character")
	if obj is PassiveInstance:
		_chk(obj.template_id == "warrior_fortitude", "passive template_id correct")
		_chk(obj.global_level == 1, "passive starts level 1")
	# Неизвестная пассивка не покупается.
	var bad := {"kind": "passive", "template_id": "nope"}
	camp.gold = 1200
	_chk(Shop.buy(camp, bad, ch) == null, "unknown passive -> null")
	_chk(camp.gold == 1200, "gold unchanged after failed passive buy")


func _test_buy_no_gold() -> void:
	var camp := CampaignState.new()
	camp.gold = 5
	var ch := _make_char()
	var offer := {"kind": "item", "template_id": "warrior_plate"} # 40
	_chk(Shop.buy(camp, offer, ch) == null, "buy without enough gold -> null")
	_chk(camp.gold == 5, "gold unchanged")
	_chk(ch.items.is_empty(), "no item added when buy fails")


func _test_refresh() -> void:
	var camp := CampaignState.new()
	# gold 50 < 100 -> пустой массив, золото не тронуто.
	camp.gold = 50
	var r2 := Shop.refresh(camp, Rng.new(2))
	_chk(r2.is_empty(), "refresh without gold -> empty")
	_chk(camp.gold == 50, "gold unchanged after failed refresh")
	camp.gold = 250
	var r3 := Shop.refresh(camp, Rng.new(3))
	_chk(r3.size() >= 5, "refresh with gold -> offers")
	_chk(camp.gold == 150, "gold 250-100=150, got " + str(camp.gold))
	_chk(camp.shop_offers.size() == r3.size(), "offers stored on campaign")


func _test_roundtrip() -> void:
	var camp := CampaignState.new()
	camp.shop_offers = [
		{"kind": "item", "template_id": "wooden_sword"},
		{"kind": "passive", "template_id": "warrior_fortitude"},
	]
	var env := SaveCodec.parse_json(SaveCodec.to_json(camp))
	var res := SaveCodec.from_envelope(env)
	_chk(bool(res.get("ok", false)), "shop envelope ok")
	var c2: CampaignState = res.get("campaign")
	if c2 != null:
		_chk(c2.shop_offers.size() == 2, "shop_offers roundtrip size")
		_chk(String(c2.shop_offers[0].get("template_id", "")) == "wooden_sword", "shop offer 0 roundtrip")
		_chk(String(c2.shop_offers[1].get("kind", "")) == "passive", "shop offer 1 kind roundtrip")


func _make_char() -> CharacterInstance:
	var ch := CharacterInstance.new()
	ch.id = "char_1"
	ch.template_id = "hero_warrior"
	ch.unit_level = 1
	return ch
