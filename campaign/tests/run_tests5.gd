extends Node
## Headless-тесты Среза 5: награды за победу, worldPower, сохранение/загрузка.
## Запуск: res://campaign/tests/run_tests5.tscn.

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
	_test_gold_canon()
	_test_world_power_gain()
	_test_apply_victory()
	_test_world_power_on_kill_in_combat()
	_test_save_roundtrip()
	_test_save_migration()
	_test_save_manager_file()
	var msg := "TESTS5: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_gold_canon() -> void:
	# Канон: 50 + enemy_count*5. В scenario_first_blood 2 врага -> 50+10=60.
	var n := CampaignRewards.enemy_spawn_count(Scenarios.get_scenario("scenario_first_blood"))
	_chk(n == 2, "first_blood has 2 enemy spawns, got " + str(n))
	_chk(CampaignRewards.gold_for_scenario_victory(0) == 60, "gold for scenario 0 = 60")
	# Несуществующий индекс -> базовая 50.
	_chk(CampaignRewards.gold_for_scenario_victory(99) == 50, "gold out-of-range = 50")
	_chk(CampaignRewards.BASE_SCENARIO_GOLD == 50, "BASE_SCENARIO_GOLD == 50")


func _test_world_power_gain() -> void:
	_chk(CampaignRewards.world_power_gain_for_enemy_kill() == 1, "worldPower gain per kill == 1")


func _test_apply_victory() -> void:
	var c := CampaignState.new()
	var rep := CampaignRewards.apply_victory(c, 3, 0)
	_chk(c.gold == 60, "apply_victory adds 60 gold")
	_chk(int(rep.get("gold_gained", 0)) == 60, "report gold_gained == 60")
	_chk(c.world_power == 3, "apply_victory takes battle worldPower=3")
	_chk(c.phase == "victory", "phase becomes victory")
	# Повтор с меньшим worldPower не откатывает кампанию.
	CampaignRewards.apply_victory(c, 0, 0)
	_chk(c.world_power == 3, "worldPower never decreases")
	_chk(c.gold == 120, "second victory adds gold again")


func _test_world_power_on_kill_in_combat() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	_chk(ctrl.state.world_power == 0, "worldPower starts at 0")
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
	enemy.hp = 1
	enemy.max_hp = 1
	ctrl.attack(hero.id, enemy.id)
	_chk(not enemy.is_alive(), "enemy died")
	_chk(ctrl.state.world_power == 1, "worldPower incremented to 1 on enemy kill, got " + str(ctrl.state.world_power))
	ctrl.free()


func _test_save_roundtrip() -> void:
	var c := CampaignState.new()
	c.scenario_index = 2
	c.gold = 125
	c.world_power = 7
	c.phase = "victory"
	var ch := CharacterInstance.new()
	ch.id = "hero_1"
	ch.template_id = "hero_warrior"
	ch.unit_level = 3
	var card := CardInstance.new()
	card.id = "card_hero_1"
	card.template_id = "hero_warrior"
	card.global_level = 4
	card.uses_count = 9
	card.mod_slots = [ModSlotState.filled("mod-damage-up", 2), ModSlotState.empty(null)]
	ch.card = card
	c.characters.append(ch)
	var json_text := SaveCodec.to_json(c)
	# Чистый JSON (без типизированных объектов).
	_chk(json_text.find("gold") >= 0, "json has gold")
	_chk(json_text.find("world_power") >= 0, "json has world_power")
	var env := SaveCodec.parse_json(json_text)
	var res := SaveCodec.from_envelope(env)
	_chk(bool(res.get("ok", false)), "from_envelope ok")
	var c2: CampaignState = res.get("campaign")
	_chk(c2 != null, "campaign decoded")
	if c2 != null:
		_chk(c2.scenario_index == 2, "scenario_index roundtrip")
		_chk(c2.gold == 125, "gold roundtrip")
		_chk(c2.world_power == 7, "world_power roundtrip")
		_chk(c2.phase == "victory", "phase roundtrip")
		_chk(c2.characters.size() == 1, "characters size roundtrip")
		if c2.characters.size() == 1:
			var ch2 := c2.characters[0]
			_chk(ch2.id == "hero_1", "character id roundtrip")
			_chk(ch2.unit_level == 3, "character level roundtrip")
			_chk(ch2.card != null, "character card roundtrip")
			if ch2.card != null:
				_chk(ch2.card.global_level == 4, "card L roundtrip")
				_chk(ch2.card.uses_count == 9, "card uses roundtrip")
				_chk(ch2.card.mod_slots.size() == 2, "card slots size roundtrip")
				_chk(ch2.card.mod_slots[0].is_filled, "slot0 filled roundtrip")
				_chk(ch2.card.mod_slots[0].template_id == "mod-damage-up", "slot0 template roundtrip")
				_chk(ch2.card.mod_slots[0].lm == 2, "slot0 lm roundtrip")
				_chk(not ch2.card.mod_slots[1].is_filled, "slot1 empty roundtrip")


func _test_save_migration() -> void:
	# Старая версия (v1 без поля version) -> мигрирует.
	var legacy := {"campaign": {"gold": 10, "world_power": 2, "phase": "hub"}}
	var res := SaveCodec.from_envelope(legacy)
	_chk(bool(res.get("ok", false)), "legacy envelope without version migrates ok")
	if res.get("campaign") != null:
		_chk(res.get("campaign").gold == 10, "legacy gold kept")
	# Неподдерживаемая будущая версия -> ошибка, не падаем.
	var future := {"version": 999, "campaign": {}}
	var res2 := SaveCodec.from_envelope(future)
	_chk(not bool(res2.get("ok", true)), "future version rejected")
	_chk(String(res2.get("error", "")) == "unsupported_version", "future error code")
	# «Голое» состояние (без campaign, с gold) -> обёрнуто.
	var bare := {"gold": 55, "world_power": 1, "phase": "hub"}
	var res3 := SaveCodec.from_envelope(bare)
	_chk(bool(res3.get("ok", false)), "bare legacy state accepted")
	if res3.get("campaign") != null:
		_chk(res3.get("campaign").gold == 55, "bare gold preserved")


func _test_save_manager_file() -> void:
	var mgr := SaveManager.new()
	add_child(mgr)
	mgr.file_name = "gen67_tests5_tmp.json"
	if mgr.has_save():
		mgr.delete_save()
	var c := CampaignState.new()
	c.gold = 777
	c.world_power = 4
	_chk(mgr.save_campaign(c), "save_campaign writes file")
	_chk(mgr.has_save(), "has_save true after save")
	var loaded := mgr.load_campaign()
	_chk(bool(loaded.get("ok", false)), "load_campaign ok")
	if loaded.get("campaign") != null:
		_chk(loaded.get("campaign").gold == 777, "file gold roundtrip")
		_chk(loaded.get("campaign").world_power == 4, "file world_power roundtrip")
	mgr.delete_save()
	_chk(not mgr.has_save(), "delete_save removes file")
	var miss := mgr.load_campaign()
	_chk(not bool(miss.get("ok", true)), "load missing file -> not ok")
	_chk(String(miss.get("error", "")) == "no_file", "missing file error")
	mgr.queue_free()
