extends Node
## Headless-тесты Среза 13: крит-урон (critChance ×1.5), defence-фактор (игнор брони),
## базовые статы героев, исход боя → следующий бой цепочки экспедиции.
## Запуск: res://campaign/tests/run_tests13.tscn.

var _p: int = 0
var _f: int = 0
var _fails: Array[String] = []
var _crit_events: int = 0


func _chk(cond: bool, label: String) -> void:
	if cond:
		_p += 1
	else:
		_f += 1
		_fails.append(label)


func _on_proc(unit_id: String, source: String, detail: String) -> void:
	if source == "crit":
		_crit_events += 1


func _ready() -> void:
	Events.proc_triggered.connect(_on_proc)
	_test_hero_base_stats()
	_test_crit_multiplier_rolls()
	_test_crit_damage_in_attack()
	_test_defense_mitigation_factor()
	_test_defense_mitigation_applied()
	_test_outcome_next_battle_flow()
	_test_scene_boots_expedition()
	var msg := "TESTS13: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_hero_base_stats() -> void:
	var w := UnitsCatalog.get_hero("hero_warrior")
	_chk(int(w.get("defense", -1)) == 2, "warrior defense 2")
	_chk(int(w.get("attack", -1)) == 3, "warrior attack 3")
	_chk(int(w.get("crit_chance", -1)) == 3, "warrior crit_chance 3")
	var u := UnitsCatalog.make_unit(w, CombatTypes.Side.PLAYER, 0, 0, 1)
	_chk(int(u.base_stats.get("critChance", -1)) == 3, "unit base_stats critChance 3")
	_chk(int(u.base_stats.get("defense", -1)) == 2, "unit base_stats defense 2")
	# Остальные герои имеют крит-шанс.
	for id in ["hero_mage", "hero_ranger", "hero_healer", "hero_rogue"]:
		var h := UnitsCatalog.get_hero(id)
		_chk(int(h.get("crit_chance", 0)) > 0, "hero has crit_chance: " + id)


func _test_crit_multiplier_rolls() -> void:
	var ctrl := CombatController.new()
	add_child(ctrl)
	var u := UnitsCatalog.make_unit(UnitsCatalog.get_hero("hero_warrior"), CombatTypes.Side.PLAYER, 0, 0, 1)
	# critChance 0 -> множитель 1.0 всегда.
	u.base_stats = {"critChance": 0}
	for i in range(20):
		ctrl.rng = Rng.new(i)
		_chk(ctrl._roll_crit_multiplier(u) == 1.0, "crit 0 -> mult 1.0")
	# critChance 100 -> множитель 1.5 всегда.
	u.base_stats = {"critChance": 100}
	for i in range(20):
		ctrl.rng = Rng.new(i)
		_chk(ctrl._roll_crit_multiplier(u) == 1.5, "crit 100 -> mult 1.5")
	# critChance 50 -> встречаются оба значения.
	var saw_one := false
	var saw_crit := false
	u.base_stats = {"critChance": 50}
	for i in range(60):
		ctrl.rng = Rng.new(i * 7919 + 13)
		var m := ctrl._roll_crit_multiplier(u)
		if m == 1.0:
			saw_one = true
		elif m == 1.5:
			saw_crit = true
	_chk(saw_one, "crit 50 sometimes 1.0")
	_chk(saw_crit, "crit 50 sometimes 1.5")
	ctrl.queue_free()


func _test_crit_damage_in_attack() -> void:
	# Герой с critChance 100: урон удара = round(base * 1.5) + bonus - defense.
	var ctrl := CombatController.new()
	add_child(ctrl)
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
	hero.bonus_attack = 0
	enemy.bonus_defense = 0
	enemy.hp = 999
	enemy.max_hp = 999
	hero.base_stats["critChance"] = 100
	_crit_events = 0
	var dmg := ctrl.attack(hero.id, enemy.id)
	# Базовый melee 5, крит -> round(7.5) = 8.
	_chk(dmg == 8, "crit damage = round(5*1.5) = 8, got " + str(dmg))
	_chk(_crit_events > 0, "crit proc event emitted")
	ctrl.queue_free()


func _test_defense_mitigation_factor() -> void:
	var ctrl := CombatController.new()
	add_child(ctrl)
	var player := UnitsCatalog.make_unit(UnitsCatalog.get_hero("hero_warrior"), CombatTypes.Side.PLAYER, 0, 0, 1)
	var enemy := UnitsCatalog.make_unit(UnitsCatalog.get_enemy("boss_ogre"), CombatTypes.Side.ENEMY, 1, 0, 1)
	# Герой бьёт -> фактор 1.0.
	_chk(ctrl._defense_mitigation_factor(player, enemy) == 1.0, "player defender factor 1.0")
	# Враг без пассивки -> 1.0.
	_chk(ctrl._defense_mitigation_factor(enemy, player) == 1.0, "enemy without ignore -> 1.0")
	# Враг с экипированной пассивкой boss_ignore_armor -> 0.5.
	var p := PassiveInstance.new()
	p.id = "p_ignore"
	p.template_id = "boss_ignore_armor"
	enemy.passives = [p]
	enemy.passive_equip = ["p_ignore"]
	_chk(ctrl._defense_mitigation_factor(enemy, player) == 0.5, "enemy boss_ignore_armor -> 0.5")
	# Не экипирована -> 1.0.
	enemy.passive_equip = [""]
	_chk(ctrl._defense_mitigation_factor(enemy, player) == 1.0, "unequipped ignore -> 1.0")
	ctrl.queue_free()


func _test_defense_mitigation_applied() -> void:
	# Защита цели уменьшает урон; босс с ignore режет защиту вдвое.
	var ctrl := CombatController.new()
	add_child(ctrl)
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
	hero.base_stats["critChance"] = 0
	hero.bonus_attack = 0
	enemy.bonus_defense = 4
	enemy.hp = 999
	enemy.max_hp = 999
	var dmg := ctrl.attack(hero.id, enemy.id)
	# 5 - 4 = 1 (мин. 1).
	_chk(dmg == 1, "damage after defense 4 = max(1,5-4)=1, got " + str(dmg))
	# Теперь атакует враг с ignore брони (defence-фактор 0.5): герой с бонусом защиты 4.
	hero.bonus_defense = 4
	hero.hp = 999
	hero.max_hp = 999
	var p := PassiveInstance.new()
	p.id = "p_ignore"
	p.template_id = "boss_ignore_armor"
	enemy.passives = [p]
	enemy.passive_equip = ["p_ignore"]
	enemy.base_stats["critChance"] = 0
	var dmg2 := ctrl._apply_attack(enemy, hero, 5)
	# 5 - round(4*0.5)=2 -> 3.
	_chk(dmg2 == 3, "ignore armor 50%: 5 - round(4*0.5)=3, got " + str(dmg2))
	ctrl.queue_free()


func _test_outcome_next_battle_flow() -> void:
	# Связка: бой экспедиции → finish → следующий бой (другой index) → завершение.
	var chain := ExpeditionChains.get_chain("campaign-main")
	var e := ExpeditionChains.create_expedition(chain, 123)
	var camp := CampaignState.new()
	var ctrl := CombatController.new()
	add_child(ctrl)
	_chk(ctrl.start_expedition_battle(e, camp), "expedition battle 1 started")
	var idx0 := e.battle_index
	var done0 := ctrl.finish_expedition_battle(e)
	_chk(not done0, "finish battle 0 -> not done")
	_chk(e.battle_index == idx0 + 1, "battle_index incremented")
	_chk(ctrl.start_expedition_battle(e, camp), "expedition battle 2 started")
	ctrl.finish_expedition_battle(e)
	ctrl.start_expedition_battle(e, camp)
	var done_last := ctrl.finish_expedition_battle(e)
	_chk(done_last, "finish last battle -> done")
	_chk(e.is_finished(), "expedition finished")
	# Награда при завершении.
	camp.gold = 0
	camp.expedition = e
	var got := ExpeditionResults.apply_completion_reward(camp)
	_chk(got == 80, "completion reward 80, got " + str(got))
	ctrl.queue_free()


func _test_scene_boots_expedition() -> void:
	# Сцена боя с start_expedition_on_ready стартует бой по цепочке.
	var scene = load("res://combat/combat_scene.tscn").instantiate()
	scene.start_expedition_on_ready = true
	scene.expedition_chain_id = "campaign-main"
	scene.campaign_seed = 55
	add_child(scene)
	_chk(scene._active_expedition != null, "scene has active expedition")
	if scene._active_expedition != null:
		_chk(scene._active_expedition.scenario_chain_id == "campaign-main", "scene chain id")
		_chk(scene.controller.state != null, "scene battle state created")
		_chk(scene.controller.state.units.size() >= 4, "scene battle units")
	scene.queue_free()
