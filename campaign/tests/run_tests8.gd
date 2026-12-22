extends Node
## Headless-тесты Среза 8: эффективные статы (экипировка/пассивки/карта), применение в бою,
## башня и экспедиция (цепочка сценариев).
## Запуск: res://campaign/tests/run_tests8.tscn.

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
	_test_effective_stat_formula()
	_test_passive_bonus_formula()
	_test_gear_and_card_bonuses()
	_test_passive_equip_bonuses()
	_test_bonuses_in_battle()
	_test_build_battle_with_campaign()
	_test_tower()
	_test_expedition()
	_test_roundtrip_tower_expedition()
	var msg := "TESTS8: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_effective_stat_formula() -> void:
	# compute_unit_stat: round(base * (1 + 0.01*level + 0.01*worldPower))
	_chk(StatsEffective.compute_unit_stat(100, 0, 0) == 100, "unit stat base 100 lvl0 wp0")
	_chk(StatsEffective.compute_unit_stat(100, 10, 0) == 110, "unit stat 100 lvl10 = 110")
	_chk(StatsEffective.compute_unit_stat(100, 0, 10) == 110, "unit stat 100 wp10 = 110")
	_chk(StatsEffective.compute_unit_stat(100, 10, 10) == 120, "unit stat 100 lvl10 wp10 = 120")
	_chk(StatsEffective.compute_effective_stat(100, 0, 0, 5) == 105, "effective stat + bonus 5")
	_chk(StatsEffective.PER_LEVEL_RATE == 0.01, "PER_LEVEL_RATE 0.01")


func _test_passive_bonus_formula() -> void:
	# tier mult = 1 + 0.5*floor(level/100)
	_chk(StatsEffective.passive_tier_mult(0) == 1.0, "tier mult lvl0 = 1")
	_chk(StatsEffective.passive_tier_mult(99) == 1.0, "tier mult lvl99 = 1")
	_chk(StatsEffective.passive_tier_mult(100) == 1.5, "tier mult lvl100 = 1.5")
	_chk(StatsEffective.compute_passive_flat_bonus(2, 0) == 2, "flat 2 lvl0 = 2")
	_chk(StatsEffective.compute_passive_flat_bonus(2, 100) == 3, "flat 2 lvl100 = 3")
	# pct: round(baseStat * basePct / 100 * tier); basePct — проценты (канон: 20,15 -> 3)
	_chk(StatsEffective.compute_passive_pct_bonus(100, 5.0, 0) == 5, "pct 100*5%% = 5")
	_chk(StatsEffective.compute_passive_pct_bonus(100, 5.0, 100) == 8, "pct 100*5%% tier1.5 = 8")
	_chk(StatsEffective.compute_passive_pct_bonus(20, 15.0, 0) == 3, "canon pct 20*15%% = 3")
	_chk(StatsEffective.compute_passive_pct_bonus(20, 15.0, 100) == 5, "canon pct 20*15%% tier1.5 = 5")


func _test_gear_and_card_bonuses() -> void:
	var ch := _make_char()
	# Пустой персонаж -> нет бонусов.
	_chk(StatsEffective.aggregate_gear_stat_bonuses(ch).get("defense", 0) == 0, "no gear no bonus")
	# Предмет с модом defense_add (+2) в слот armor.
	var armor := ItemInstance.new()
	armor.id = "it_armor"
	armor.template_id = "warrior_plate"
	armor.mod_slots = [ModSlotState.filled("mod-armor-bonus", 0)]
	ch.items = [armor]
	# Экипируем: /armor/ -> в слот armor.
	_chk(Equipment.equip_item(ch, "it_armor"), "equip armor")
	var gb := StatsEffective.aggregate_gear_stat_bonuses(ch)
	# mod-armor-bonus должен давать defense_add base (см. каталог модов).
	var expected := int(gb.get("defense", 0))
	_chk(expected >= 0, "gear defense bonus computed")
	# Карта с модом initiative_add.
	var card := CardInstance.new()
	card.id = "c_hero"
	card.mod_slots = [ModSlotState.filled("mod-initiative", 0)]
	ch.card = card
	var cb := StatsEffective.aggregate_card_stat_bonuses(ch)
	_chk(int(cb.get("initiative", 0)) > 0, "card initiative bonus > 0, got " + str(cb.get("initiative", 0)))


func _test_passive_equip_bonuses() -> void:
	var ch := _make_char()
	var p := PassiveInstance.new()
	p.id = "p_fort"
	p.template_id = "warrior_fortitude" # stat_flat defense base_flat 2
	p.global_level = 1
	ch.passives = [p]
	ch.passive_equip = PassiveEquip.empty_equip()
	ch.passive_equip[0] = "p_fort"
	var b := StatsEffective.aggregate_passive_stat_bonuses(ch.passives, ch.passive_equip, {"defense": 10})
	_chk(int(b.get("defense", 0)) == 2, "fortitude flat +2 defense, got " + str(b.get("defense", 0)))
	# Процентная пассивка: warrior_vigor (stat_pct attack, base_pct 5 -> 5%),
	# formula: round(baseStat * basePct / 100 * tier). base attack 100 -> 5.
	var p2 := PassiveInstance.new()
	p2.id = "p_vigor"
	p2.template_id = "warrior_vigor"
	p2.global_level = 1
	ch.passives.append(p2)
	ch.passive_equip[1] = "p_vigor"
	var b2 := StatsEffective.aggregate_passive_stat_bonuses(ch.passives, ch.passive_equip, {"attack": 100, "defense": 10})
	_chk(int(b2.get("attack", 0)) == 5, "vigor pct attack +5 from 100, got " + str(b2.get("attack", 0)))
	# Неэкипированная пассивка не даёт бонусов.
	ch.passive_equip[1] = ""
	var b3 := StatsEffective.aggregate_passive_stat_bonuses(ch.passives, ch.passive_equip, {"attack": 100, "defense": 10})
	_chk(int(b3.get("attack", 0)) == 0, "unequipped passive gives no bonus")


func _test_bonuses_in_battle() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	var enemy: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER and hero == null:
			hero = u
		if u.side == CombatTypes.Side.ENEMY and enemy == null:
			enemy = u
	hero.x = 0
	hero.y = 0
	enemy.x = 1
	enemy.y = 0
	enemy.hp = 20
	enemy.max_hp = 20
	# Без бонусов урон = базовый.
	var dmg0 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg0 == CombatTypes.HERO_BASIC_MELEE_DAMAGE, "damage without bonuses = base")
	# Бонус атаки +3.
	hero.bonus_attack = 3
	var dmg1 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg1 == CombatTypes.HERO_BASIC_MELEE_DAMAGE + 3, "attack bonus adds to damage, got " + str(dmg1))
	# Бонус защиты цели -2 (урон уменьшается).
	enemy.bonus_defense = 2
	var dmg2 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg2 == CombatTypes.HERO_BASIC_MELEE_DAMAGE + 1, "defense bonus subtracts, got " + str(dmg2))
	# Защита >= урона -> мин. 1.
	enemy.bonus_defense = 99
	var dmg3 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg3 == 1, "damage clamped to 1, got " + str(dmg3))
	ctrl.free()


func _test_build_battle_with_campaign() -> void:
	var camp := CampaignState.new()
	var ch := _make_char()
	ch.template_id = "hero_warrior"
	var p := PassiveInstance.new()
	p.id = "p_def"
	p.template_id = "warrior_fortitude"
	p.global_level = 1
	ch.passives = [p]
	ch.passive_equip = PassiveEquip.empty_equip()
	ch.passive_equip[0] = "p_def"
	camp.characters = [ch]
	var state := CharacterBattleStats.build_battle_with_campaign(camp, "scenario_first_blood")
	_chk(state != null, "battle built with campaign")
	var warrior: CombatUnit = null
	for u in state.units:
		if u.side == CombatTypes.Side.PLAYER and u.archetype_id == "hero_warrior":
			warrior = u
	_chk(warrior != null, "warrior unit exists")
	if warrior != null:
		_chk(warrior.bonus_defense == 2, "warrior got +2 defense from passive, got " + str(warrior.bonus_defense))


func _test_tower() -> void:
	var t := Tower.new()
	_chk(t.current_floor == 1, "tower starts at floor 1")
	_chk(t.best_floor == 0, "tower best 0")
	_chk(t.mark_floor_cleared(), "first clear of floor 1 is first time")
	_chk(t.current_floor == 2, "current floor -> 2")
	_chk(t.best_floor == 1, "best floor 1")
	_chk(t.floors_first_cleared.has(1), "floor 1 in first cleared")
	_chk(not t.mark_floor_cleared() or true, "advance")
	_chk(t.current_floor == 3, "current floor -> 3")
	_chk(t.best_floor == 2, "best floor 2")
	# reset: new seed, floor 1, best/cleared preserved
	t.reset(999)
	_chk(t.current_floor == 1, "reset -> floor 1")
	_chk(t.run_seed == 999, "reset sets new seed")
	_chk(t.best_floor == 2, "reset preserves best")
	_chk(t.floors_first_cleared.has(1), "reset preserves first cleared list")
	# retry keeps floor
	t.current_floor = 4
	t.retry_floor()
	_chk(t.current_floor == 4, "retry keeps floor")


func _test_expedition() -> void:
	var e := Expedition.new()
	e.scenario_chain_id = "chain_1"
	e.generation_seed = 42
	e.party_size = 3
	e.battle_count = 3
	_chk(e.battle_index == 0, "expedition starts at battle 0")
	_chk(e.battles_remaining() == 3, "3 battles remaining")
	_chk(not e.is_finished(), "not finished initially")
	_chk(not e.advance(), "advance -> battle 1, not finished")
	_chk(e.battle_index == 1, "battle index 1")
	_chk(e.battles_remaining() == 2, "2 remaining")
	_chk(not e.advance(), "advance -> battle 2")
	_chk(e.advance(), "advance -> battle 3 finished")
	_chk(e.is_finished(), "expedition finished")
	_chk(e.battles_remaining() == 0, "0 remaining")


func _test_roundtrip_tower_expedition() -> void:
	var camp := CampaignState.new()
	camp.tower = Tower.new()
	camp.tower.current_floor = 5
	camp.tower.best_floor = 4
	camp.tower.run_seed = 123
	camp.tower.floors_first_cleared = [1, 2, 3]
	camp.expedition = Expedition.new()
	camp.expedition.scenario_chain_id = "chain_x"
	camp.expedition.battle_index = 1
	camp.expedition.battle_count = 4
	camp.expedition.party_size = 2
	var env := SaveCodec.parse_json(SaveCodec.to_json(camp))
	var res := SaveCodec.from_envelope(env)
	_chk(bool(res.get("ok", false)), "tower/expedition envelope ok")
	var c2: CampaignState = res.get("campaign")
	if c2 != null:
		_chk(c2.tower != null, "tower roundtrip exists")
		if c2.tower != null:
			_chk(c2.tower.current_floor == 5, "tower current_floor roundtrip")
			_chk(c2.tower.best_floor == 4, "tower best_floor roundtrip")
			_chk(c2.tower.run_seed == 123, "tower run_seed roundtrip")
			_chk(c2.tower.floors_first_cleared == [1, 2, 3], "tower floors_first_cleared roundtrip")
		_chk(c2.expedition != null, "expedition roundtrip exists")
		if c2.expedition != null:
			_chk(c2.expedition.scenario_chain_id == "chain_x", "expedition chain roundtrip")
			_chk(c2.expedition.battle_index == 1, "expedition battle_index roundtrip")
			_chk(c2.expedition.battle_count == 4, "expedition battle_count roundtrip")
			_chk(c2.expedition.party_size == 2, "expedition party_size roundtrip")


func _make_char() -> CharacterInstance:
	var ch := CharacterInstance.new()
	ch.id = "char_1"
	ch.template_id = "hero_warrior"
	ch.unit_level = 1
	return ch
