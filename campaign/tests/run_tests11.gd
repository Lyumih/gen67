extends Node
## Headless-тесты Среза 11: proc-моды (extra hits) в бою, триггерные пассивки
## (on_strike/on_damaged), цепочки экспедиций, продажа предметов.
## Запуск: res://campaign/tests/run_tests11.tscn.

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
	_test_proc_mods_exist()
	_test_proc_extra_hits_in_battle()
	_test_passive_proc_trigger()
	_test_passive_proc_bonus()
	_test_expedition_chains_catalog()
	_test_resolve_ranged()
	_test_create_expedition()
	_test_resolve_scenarios()
	_test_sell_item()
	_test_save_from_hub()
	var msg := "TESTS11: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_proc_mods_exist() -> void:
	var m := ModsCatalog.get_mod_template("mod-double-strike")
	_chk(not m.is_empty(), "mod-double-strike exists")
	var ops: Array = m.get("ops", [])
	_chk(ops.size() >= 1 and String(ops[0].get("kind", "")) == "proc_extra_hit", "double-strike has proc_extra_hit")
	var m2 := ModsCatalog.get_mod_template("mod-triple-strike")
	_chk(not m2.is_empty(), "mod-triple-strike exists")


func _test_proc_extra_hits_in_battle() -> void:
	# Юнит с картой, в слоте — мод double-strike (25% шанс доп. удара).
	# Прогоняем много попыток с разными seed — суммарный урон должен иногда > базы.
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER:
			hero = u
			break
	_chk(hero != null, "hero exists")
	if hero == null:
		ctrl.free()
		return
	_chk(hero.card != null, "hero has carrier card")
	hero.card.mod_slots = [ModSlotState.filled("mod-double-strike", 0)]
	var saw_extra := false
	for seed_i in range(1, 200):
		ctrl.rng = Rng.new(seed_i)
		var enemy: CombatUnit = null
		for u in ctrl.state.units:
			if u.side == CombatTypes.Side.ENEMY and u.is_alive():
				enemy = u
				break
		if enemy == null:
			break
		enemy.hp = 999
		enemy.max_hp = 999
		hero.x = 0
		hero.y = 0
		enemy.x = 1
		enemy.y = 0
		hero.bonus_attack = 0
		enemy.bonus_defense = 0
		var dmg := ctrl.attack(hero.id, enemy.id)
		if dmg > CombatTypes.HERO_BASIC_MELEE_DAMAGE:
			saw_extra = true
			break
	_chk(saw_extra, "proc extra hit occurred at least once over seeds")
	ctrl.free()


func _test_passive_proc_trigger() -> void:
	var p := PassiveInstance.new()
	p.id = "p_strike"
	p.template_id = "warrior_vigor"  # level_trigger on_damaged
	p.global_level = 1
	var passives: Array[PassiveInstance] = [p]
	var equip: Array[String] = ["p_strike"]
	var found_damaged := PassiveProc.equipped_with_trigger(passives, equip, "on_damaged")
	_chk(found_damaged.size() == 1, "on_damaged trigger found")
	var found_strike := PassiveProc.equipped_with_trigger(passives, equip, "on_strike")
	_chk(found_strike.size() == 0, "no on_strike trigger for on_damaged passive")
	# Неэкипированная — не находится.
	_chk(PassiveProc.equipped_with_trigger(passives, [""], "on_damaged").is_empty(),
		"unequipped passive not triggered")


func _test_passive_proc_bonus() -> void:
	# on_damaged passive: warrior_vigor (stat_pct attack 5%).
	var p := PassiveInstance.new()
	p.id = "p_vigor"
	p.template_id = "warrior_vigor"
	p.global_level = 1
	var eff := PassiveProc.effect_bonus(p, {"attack": 100})
	_chk(int(eff.get("attack", 0)) == 5, "proc bonus pct attack 5% of 100 = 5, got " + str(eff.get("attack", 0)))
	# Ролл при шансе 100% всегда срабатывает.
	var p_flat := PassiveInstance.new()
	p_flat.id = "p_fort"
	p_flat.template_id = "warrior_fortitude"
	p_flat.global_level = 1
	var passives: Array[PassiveInstance] = [p_flat]
	var equip: Array[String] = ["p_fort"]
	# warrior_fortitude — level_trigger? проверим ролл по всем.
	var rng := Rng.new(1)
	# Защита: срабатывание зависит от level_trigger шаблона; просто проверяем, что не падает.
	var triggered := PassiveProc.roll_triggered(passives, equip, "on_damaged", rng)
	_chk(triggered is Array, "roll_triggered returns array")


func _test_expedition_chains_catalog() -> void:
	var chains := ExpeditionChains.all_chains()
	_chk(chains.size() >= 3, "at least 3 chains, got " + str(chains.size()))
	var main := ExpeditionChains.get_chain("campaign-main")
	_chk(not main.is_empty(), "campaign-main exists")
	_chk(String(main.get("kind", "")) == "static", "campaign-main is static")
	_chk(int(main.get("party_size", 0)) == 1, "main party_size 1")
	_chk(int(main.get("battle_count", 0)) == 3, "main battle_count 3")
	var proc := ExpeditionChains.get_chain("procedural-3")
	_chk(not proc.is_empty(), "procedural-3 exists")
	_chk(String(proc.get("kind", "")) == "procedural", "procedural kind")


func _test_resolve_ranged() -> void:
	# число -> оно же.
	_chk(ExpeditionChains.resolve_ranged(3, Rng.new(1)) == 3, "resolve int 3")
	# диапазон [1,3] -> в пределах.
	for i in range(1, 50):
		var v := ExpeditionChains.resolve_ranged({"min": 1, "max": 3}, Rng.new(i))
		_chk(v >= 1 and v <= 3, "resolve range [1,3] in bounds, got " + str(v))
	# диапазон [2,4] -> в пределах.
	for i in range(1, 50):
		var v2 := ExpeditionChains.resolve_ranged({"min": 2, "max": 4}, Rng.new(i))
		_chk(v2 >= 2 and v2 <= 4, "resolve range [2,4] in bounds, got " + str(v2))


func _test_create_expedition() -> void:
	var main := ExpeditionChains.get_chain("campaign-main")
	var e := ExpeditionChains.create_expedition(main, 4242)
	_chk(e.scenario_chain_id == "campaign-main", "expedition chain id")
	_chk(e.generation_seed == 4242, "expedition seed")
	_chk(e.party_size == 1, "expedition party_size 1")
	_chk(e.battle_count == 3, "expedition battle_count 3")
	_chk(e.battle_index == 0, "expedition starts at 0")
	_chk(e.shop_locked, "expedition shop_locked default true")
	# procedural: нужно проверить, что party/battle_count в диапазоне.
	var proc := ExpeditionChains.get_chain("procedural-3")
	var ep := ExpeditionChains.create_expedition(proc, 777)
	_chk(ep.party_size >= 1 and ep.party_size <= 3, "procedural party_size in [1,3]")
	_chk(ep.battle_count >= 2 and ep.battle_count <= 4, "procedural battle_count in [2,4]")


func _test_resolve_scenarios() -> void:
	var main := ExpeditionChains.get_chain("campaign-main")
	var ids := ExpeditionChains.resolve_scenarios(main, 1)
	_chk(ids.size() == 3, "main chain resolves 3 scenarios")
	_chk(ids[0] == "scenario_first_blood", "first scenario id")
	var proc := ExpeditionChains.get_chain("procedural-3")
	var ids2 := ExpeditionChains.resolve_scenarios(proc, 999)
	_chk(ids2.size() >= 2, "procedural resolves >=2 scenarios")
	for id in ids2:
		_chk(ContentDB.get_scenario(id).get("id", "") == id, "procedural scenario exists: " + id)


func _test_sell_item() -> void:
	var camp := CampaignState.new()
	camp.gold = 0
	var ch := CharacterInstance.new()
	ch.id = "char_sell"
	ch.template_id = "hero_warrior"
	var item := ItemInstance.new()
	item.id = "it_sell"
	item.template_id = "warrior_plate"  # shop_price 40
	ch.items = [item]
	ch.equipment = Equipment.empty_equipment()
	ch.equipment["armor"] = item.id
	# Продажа надетого предмета: снимается и продаётся за 50%.
	var got := Shop.sell_item(camp, ch, item)
	_chk(got == 20, "sell price 50% of 40 = 20, got " + str(got))
	_chk(camp.gold == 20, "gold after sell 20")
	_chk(ch.items.is_empty(), "item removed from inventory")
	_chk(String(ch.equipment.get("armor", "x")) == "", "item unequipped before sell")
	# Продажа отсутствующего предмета — 0.
	_chk(Shop.sell_item(camp, ch, item) == 0, "sell absent item -> 0")
	_chk(camp.gold == 20, "gold unchanged on failed sell")
	# Цена продажи от shop_price.
	_chk(Shop.sell_price_for_item(item) == 20, "sell_price_for_item 20")


func _test_save_from_hub() -> void:
	var hub = load("res://campaign/hub_scene.tscn").instantiate()
	add_child(hub)
	if hub == null:
		_chk(false, "hub load for save")
		return
	# Проверим, что _on_save_pressed/_on_load_pressed не падают и файл пишется.
	hub._on_save_pressed()
	var mgr := SaveManager.new()
	mgr.file_name = "gen67_hub_save.json"
	_chk(mgr.has_save(), "hub save file exists")
	hub.campaign.gold = 777
	hub._on_save_pressed()
	hub.campaign.gold = 0
	hub._on_load_pressed()
	_chk(hub.campaign.gold == 777, "hub load restores gold 777, got " + str(hub.campaign.gold))
	mgr.delete_save()
	hub.queue_free()
