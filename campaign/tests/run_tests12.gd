extends Node
## Headless-тесты Среза 12: боевая связка экспедиции, экран итогов, proc-лог событий,
## кулдаун дальней атаки (баланс).
## Запуск: res://campaign/tests/run_tests12.tscn.

var _p: int = 0
var _f: int = 0
var _fails: Array[String] = []
var _proc_count: int = 0
var _proc_records: Array[String] = []


func _chk(cond: bool, label: String) -> void:
	if cond:
		_p += 1
	else:
		_f += 1
		_fails.append(label)


func _on_proc(unit_id: String, source: String, detail: String) -> void:
	_proc_count += 1
	_proc_records.append("%s/%s/%s" % [unit_id, source, detail])


func _ready() -> void:
	Events.proc_triggered.connect(_on_proc)
	_test_expedition_current_scenario()
	_test_expedition_battle_start()
	_test_expedition_advance_chain()
	_test_results_summary()
	_test_results_reward()
	_test_proc_events_emitted()
	_test_ranged_cooldown()
	_test_ranged_cooldown_tick()
	var msg := "TESTS12: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_expedition_current_scenario() -> void:
	var main := ExpeditionChains.get_chain("campaign-main")
	var e := ExpeditionChains.create_expedition(main, 4242)
	_chk(e.current_scenario_id() == "scenario_first_blood", "chain current scenario id")
	_chk(e.scenario_ids().size() == 3, "chain scenario_ids size 3")
	e.battle_index = 1
	_chk(e.current_scenario_id() == "scenario_first_blood", "index 1 scenario")
	e.battle_index = 5
	_chk(e.current_scenario_id() == "", "out-of-range index -> empty")


func _test_expedition_battle_start() -> void:
	var main := ExpeditionChains.get_chain("campaign-main")
	var e := ExpeditionChains.create_expedition(main, 4242)
	var camp := CampaignState.new()
	var ctrl := CombatController.new()
	add_child(ctrl)
	var ok := ctrl.start_expedition_battle(e, camp)
	_chk(ok, "start_expedition_battle returns true")
	_chk(ctrl.state != null, "state created")
	_chk(ctrl.state.units.size() >= 4, "units in battle state")
	# Завершение боя: free и повторный.
	var done := ctrl.finish_expedition_battle(e)
	_chk(not done, "first finish not done (3 battles)")
	_chk(e.battle_index == 1, "battle_index advanced to 1")
	ctrl.queue_free()


func _test_expedition_advance_chain() -> void:
	var main := ExpeditionChains.get_chain("campaign-main")
	var e := ExpeditionChains.create_expedition(main, 7)
	var t1 := e.advance_to_next()
	_chk(not t1, "advance 1 not finished")
	var t2 := e.advance_to_next()
	_chk(not t2, "advance 2 not finished")
	var t3 := e.advance_to_next()
	_chk(t3, "advance 3 finished")
	_chk(e.is_finished(), "expedition finished")
	# После завершения advance_to_next не двигает дальше.
	var idx_before := e.battle_index
	_chk(e.advance_to_next(), "advance after finish -> true")
	_chk(e.battle_index == idx_before, "index not moved after finish")


func _test_results_summary() -> void:
	var camp := CampaignState.new()
	# Нет экспедиции.
	var s0 := ExpeditionResults.summary(camp)
	_chk(String(s0.get("status", "")) == "none", "summary none without expedition")
	# Активная.
	camp.expedition = ExpeditionChains.create_expedition(ExpeditionChains.get_chain("campaign-main"), 5)
	var s1 := ExpeditionResults.summary(camp)
	_chk(String(s1.get("status", "")) == "active", "summary active")
	_chk(int(s1.get("battle_count", 0)) == 3, "summary battle_count 3")
	_chk(int(s1.get("battles_won", -1)) == 0, "summary battles_won 0")
	_chk((s1.get("lines", []) as Array).size() >= 4, "summary lines present")
	# Завершённая.
	camp.expedition.battle_index = 3
	var s2 := ExpeditionResults.summary(camp)
	_chk(String(s2.get("status", "")) == "finished", "summary finished")
	_chk(int(s2.get("battles_won", -1)) == 3, "summary battles_won 3")
	_chk(int(s2.get("battles_remaining", -1)) == 0, "summary battles_remaining 0")


func _test_results_reward() -> void:
	var camp := CampaignState.new()
	camp.gold = 0
	camp.expedition = ExpeditionChains.create_expedition(ExpeditionChains.get_chain("campaign-main"), 5)
	# Не завершена — награды нет.
	_chk(ExpeditionResults.apply_completion_reward(camp) == 0, "no reward before completion")
	_chk(camp.gold == 0, "gold unchanged before completion")
	# Завершена — 50 + 10*3 = 80.
	camp.expedition.battle_index = 3
	var got := ExpeditionResults.apply_completion_reward(camp)
	_chk(got == 80, "completion reward 80, got " + str(got))
	_chk(camp.gold == 80, "gold after reward 80")
	# Повторный вызов награждает ещё раз? (apply не идемпотентен — по правилу
	# вызывать один раз при завершении; проверяем значение).
	_chk(int(ExpeditionResults.completion_reward(camp.expedition).get("gold", 0)) == 80, "completion_reward value 80")


func _test_proc_events_emitted() -> void:
	# Сценарий: герой с proc-модом (100% шанс) наносит урон -> должно прийти событие proc.
	_proc_count = 0
	_proc_records.clear()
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
	_chk(hero != null and enemy != null, "hero and enemy exist")
	if hero != null and enemy != null:
		hero.card.mod_slots = [ModSlotState.filled("mod-double-strike", 0)]
		hero.x = 0
		hero.y = 0
		enemy.x = 1
		enemy.y = 0
		enemy.hp = 999
		enemy.max_hp = 999
		# Много попыток: 25% шанс proc — за 100 попыток событие должно прийти.
		for i in range(100):
			ctrl.rng = Rng.new(i + 1)
			ctrl.attack(hero.id, enemy.id)
			if _proc_count > 0:
				break
		_chk(_proc_count > 0, "proc_triggered event emitted")
		_chk(_proc_records.size() > 0 and _proc_records[0].contains("proc_extra_hit"),
			"proc record mentions proc_extra_hit")
	ctrl.queue_free()


func _test_ranged_cooldown() -> void:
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
	_chk(hero != null and enemy != null, "units for cooldown test")
	if hero == null or enemy == null:
		ctrl.queue_free()
		return
	# Ставим героя вдали от врага (дальний бой), 3 клетки.
	hero.x = 0
	hero.y = 0
	enemy.x = 3
	enemy.y = 0
	enemy.hp = 999
	enemy.max_hp = 999
	hero.bonus_attack = 0
	enemy.bonus_defense = 0
	_chk(ctrl.is_ranged_ready(hero.id), "ranged ready initially")
	var dmg := ctrl.attack_ranged(hero.id, enemy.id)
	_chk(dmg > 0, "ranged attack hits, dmg=" + str(dmg))
	_chk(not ctrl.is_ranged_ready(hero.id), "not ready after ranged attack")
	# Второй выстрел в том же ходу — 0 (кулдаун).
	var dmg2 := ctrl.attack_ranged(hero.id, enemy.id)
	_chk(dmg2 == 0, "second ranged attack blocked by cooldown")
	ctrl.queue_free()


func _test_ranged_cooldown_tick() -> void:
	var ctrl := CombatController.new()
	add_child(ctrl)
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER:
			hero = u
			break
	if hero == null:
		_chk(false, "hero for cooldown tick")
		ctrl.queue_free()
		return
	# Установим кулдаун 1 и тикнем.
	ctrl.state.hero_ranged_cooldown[hero.id] = 1
	ctrl._tick_ranged_cooldown(hero.id)
	_chk(ctrl.is_ranged_ready(hero.id), "cooldown 1 -> ready after tick")
	# Кулдаун 2 -> 1 (не готов).
	ctrl.state.hero_ranged_cooldown[hero.id] = 2
	ctrl._tick_ranged_cooldown(hero.id)
	_chk(not ctrl.is_ranged_ready(hero.id), "cooldown 2 -> 1 not ready")
	ctrl._tick_ranged_cooldown(hero.id)
	_chk(ctrl.is_ranged_ready(hero.id), "cooldown 1 -> 0 ready")
	ctrl.queue_free()
