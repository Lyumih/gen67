extends Node
## Headless-тесты Среза 6: таверна (кандидаты, найм, refresh) и отряд (слоты).
## Запуск: res://campaign/tests/run_tests6.tscn.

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
	_test_catalog_hire_prices()
	_test_generate_candidates()
	_test_determinism()
	_test_refresh_cost()
	_test_hire()
	_test_squad()
	_test_save_roundtrip_meta()
	var msg := "TESTS6: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_catalog_hire_prices() -> void:
	_chk(int(UnitsCatalog.get_hero("hero_warrior").get("hire_price", 0)) == 25, "warrior hire_price 25")
	_chk(int(UnitsCatalog.get_hero("hero_mage").get("hire_price", 0)) == 35, "mage hire_price 35")
	_chk(int(UnitsCatalog.get_hero("hero_ranger").get("hire_price", 0)) == 30, "ranger hire_price 30")
	_chk(int(UnitsCatalog.get_hero("hero_healer").get("hire_price", 0)) == 32, "healer hire_price 32")
	_chk(int(UnitsCatalog.get_hero("hero_rogue").get("hire_price", 0)) == 28, "rogue hire_price 28")
	_chk(UnitsCatalog.all_heroes().size() >= 5, "heroes catalog has >=5 entries")


func _test_generate_candidates() -> void:
	var rng := Rng.new(12345)
	var cands := Tavern.generate_candidates(rng, 3)
	_chk(cands.size() == 3, "generate 3 candidates")
	for c in cands:
		_chk(String(c.get("candidate_id", "")) != "", "candidate has id")
		_chk(String(c.get("class_id", "")) != "", "candidate has class_id")
		_chk(not UnitsCatalog.get_hero(String(c.get("class_id", ""))).is_empty(), "candidate class exists in catalog")
		_chk(int(c.get("price", 0)) > 0, "candidate price > 0")
		_chk(int(c.get("base_stat_rating", 0)) >= Tavern.RATING_MIN, "rating within range")
		_chk(int(c.get("base_stat_rating", 0)) <= Tavern.RATING_MAX, "rating within max")
	_chk(Tavern.TAVERN_CANDIDATE_COUNT == 3, "TAVERN_CANDIDATE_COUNT == 3")
	_chk(Tavern.TAVERN_REFRESH_COST == 15, "TAVERN_REFRESH_COST == 15")


func _test_determinism() -> void:
	var a := Tavern.generate_candidates(Rng.new(777), 3)
	var b := Tavern.generate_candidates(Rng.new(777), 3)
	_chk(a.size() == b.size(), "same seed same count")
	for i in range(a.size()):
		_chk(String(a[i].get("class_id", "")) == String(b[i].get("class_id", "")), "same seed class id " + str(i))
		_chk(int(a[i].get("base_stat_rating", -1)) == int(b[i].get("base_stat_rating", -2)), "same seed rating " + str(i))
	# другой seed -> в целом другие результаты (не гарантировано совпадение, но не падает)
	var c := Tavern.generate_candidates(Rng.new(1), 3)
	_chk(c.size() == 3, "different seed still 3 candidates")


func _test_refresh_cost() -> void:
	var camp := CampaignState.new()
	camp.gold = 10
	var rng := Rng.new(5)
	var spent := Tavern.refresh(camp, rng)
	_chk(spent.is_empty(), "refresh without gold -> empty")
	_chk(camp.gold == 10, "gold unchanged when insufficient")
	camp.gold = 100
	var got := Tavern.refresh(camp, rng)
	_chk(got.size() == 3, "refresh with gold -> 3 candidates")
	_chk(camp.gold == 85, "gold reduced by 15, got " + str(camp.gold))
	_chk(camp.tavern_candidates.size() == 3, "candidates stored on campaign")


func _test_hire() -> void:
	var camp := CampaignState.new()
	camp.gold = 20
	var cand := {"candidate_id": "cand_1", "class_id": "hero_warrior", "label": "Воин", "price": 25, "base_stat_rating": 50}
	var poor := Tavern.hire(camp, cand)
	_chk(poor == null, "hire without gold -> null")
	_chk(camp.gold == 20, "gold unchanged after failed hire")
	camp.gold = 60
	var ch := Tavern.hire(camp, cand)
	_chk(ch != null, "hire with gold -> character")
	_chk(camp.gold == 35, "gold reduced by price, got " + str(camp.gold))
	_chk(camp.characters.size() == 1, "character added")
	if ch != null:
		_chk(ch.template_id == "hero_warrior", "character template from candidate class")
		_chk(ch.unit_level == 1, "new character level 1")
		_chk(camp.squad.member_ids().has(ch.id), "hire puts character into squad slot")


func _test_squad() -> void:
	var sq := Squad.new(2)
	_chk(sq.capacity == 2, "squad capacity")
	_chk(sq.is_full() == false, "not full initially")
	_chk(sq.add_character("a"), "add a")
	_chk(sq.add_character("b"), "add b")
	_chk(sq.is_full(), "full after 2")
	_chk(sq.add_character("c") == false, "cannot add into full squad")
	_chk(sq.add_character("a") == false, "cannot add duplicate")
	_chk(sq.member_ids().size() == 2, "2 members")
	_chk(sq.remove_character("a"), "remove a")
	_chk(sq.member_ids().size() == 1, "1 member after remove")
	_chk(sq.add_character("c"), "add c after free slot")
	# roundtrip
	var d := sq.to_dict()
	var sq2 := Squad.from_dict(d)
	_chk(sq2.capacity == 2, "squad roundtrip capacity")
	_chk(sq2.slots == sq.slots, "squad roundtrip slots")


func _test_save_roundtrip_meta() -> void:
	var camp := CampaignState.new()
	camp.gold = 90
	camp.squad = Squad.new(3)
	camp.squad.add_character("char_x")
	camp.tavern_candidates = [{"candidate_id": "c1", "class_id": "hero_mage", "price": 35, "base_stat_rating": 61}]
	var env := SaveCodec.parse_json(SaveCodec.to_json(camp))
	var res := SaveCodec.from_envelope(env)
	_chk(bool(res.get("ok", false)), "meta envelope ok")
	var c2: CampaignState = res.get("campaign")
	if c2 != null:
		_chk(c2.squad.capacity == 3, "squad capacity roundtrip via save")
		_chk(c2.squad.member_ids().has("char_x"), "squad member roundtrip via save")
		_chk(c2.tavern_candidates.size() == 1, "tavern candidates roundtrip via save")
		if c2.tavern_candidates.size() == 1:
			_chk(String(c2.tavern_candidates[0].get("class_id", "")) == "hero_mage", "candidate class roundtrip")
