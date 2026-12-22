extends Node
## Headless-тесты Среза 4 (UI-логика боя: движение, цели атаки, инициатива модов).
## Запуск: res://combat/tests/run_tests4.tscn.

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
	_test_reachable()
	_test_move_unit()
	_test_attackable_enemies()
	_test_attack_dispatch()
	_test_initiative_with_mods()
	_test_cell_helpers()
	_test_playable_loop()
	var msg := "TESTS4: passed=%d failed=%d" % [_p, _f]
	if _f > 0:
		msg += " | " + ", ".join(_fails)
	print(msg)
	get_tree().quit(1 if _f > 0 else 0)


func _test_reachable() -> void:
	# 8x8 без стен, старт (0,0), 3 шага: клетки i+j<=3, кроме старта = 9.
	var occ := {}
	var reach := CombatGrid.reachable_cells(0, 0, 3, 8, 8, {}, occ)
	_chk(reach.size() == 9, "reachable 3 steps from corner = 9, got " + str(reach.size()))
	_chk(reach.has("3,0") and reach.has("0,3") and reach.has("1,2"), "reachable cells include (3,0),(0,3),(1,2)")
	_chk(not reach.has("4,0"), "not reachable (4,0)")
	_chk(not reach.has("0,0"), "start cell not in reachable")
	# стена блокирует путь
	var walls := {"1,0": true}
	var reach2 := CombatGrid.reachable_cells(0, 0, 3, 8, 8, walls, {})
	_chk(not reach2.has("1,0"), "wall cell not reachable")
	_chk(reach2.has("0,1"), "reachable around wall")
	# занятая клетка блокирует
	var occ2 := {"1,0": true}
	var reach3 := CombatGrid.reachable_cells(0, 0, 3, 8, 8, {}, occ2)
	_chk(not reach3.has("1,0"), "occupied cell not reachable")


func _test_move_unit() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER:
			hero = u
			break
	_chk(hero != null, "hero exists")
	# из исходной позиции герой может сходить в (hero.x+1, hero.y) (если свободно)
	var sx := hero.x
	var sy := hero.y
	# Найдём первую свободную достижимую клетку.
	var reach := ctrl.get_reachable_for(hero.id)
	_chk(not reach.is_empty(), "hero has reachable")
	var ok_key := ""
	for k in reach.keys():
		ok_key = String(k)
		break
	var parts := ok_key.split(",")
	var tx := int(parts[0])
	var ty := int(parts[1])
	var moved := ctrl.move_unit(hero.id, tx, ty)
	_chk(moved, "move to reachable succeeds")
	_chk(hero.x == tx and hero.y == ty, "hero position updated")
	# повторный ход не дальше, чем в пределах радиуса (проверим что нельзя двигаться в занятую)
	var occupied_ok := ctrl.move_unit(hero.id, tx, ty) == false
	_chk(occupied_ok, "cannot move onto own current cell")
	# движение за пределы радиуса (далеко) -> отказ
	var far_x := -999
	_chk(ctrl.move_unit(hero.id, far_x, 0) == false, "cannot move out of reach")
	ctrl.free()


func _test_attackable_enemies() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	var hero: CombatUnit = null
	var enemy: CombatUnit = null
	for u in ctrl.state.units:
		if u.side == CombatTypes.Side.PLAYER and hero == null:
			hero = u
		if u.side == CombatTypes.Side.ENEMY and enemy == null:
			enemy = u
	# В исходной расстановке враги далеко за стенами/далеко; у героя может не быть целей.
	# Поставим врага рядом -> он в списке достижимых целей.
	hero.x = 0
	hero.y = 0
	enemy.x = 1
	enemy.y = 0
	var targets := ctrl.attackable_enemies(hero.id)
	_chk(enemy.id in targets, "adjacent enemy is attackable (melee)")
	# Уберём в дальний угол без LoS-стен -> дальний бой в радиусе 6
	enemy.x = 5
	enemy.y = 0
	var targets2 := ctrl.attackable_enemies(hero.id)
	_chk(enemy.id in targets2, "enemy at distance 5 in range (ranged)")
	enemy.x = 7
	enemy.y = 7
	var targets3 := ctrl.attackable_enemies(hero.id)
	_chk(not (enemy.id in targets3), "enemy at manhattan 14 out of range")
	ctrl.free()


func _test_attack_dispatch() -> void:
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
	enemy.hp = 100
	enemy.max_hp = 100
	var dmg := ctrl.attack(hero.id, enemy.id)
	_chk(dmg == CombatTypes.HERO_BASIC_MELEE_DAMAGE, "attack dispatch picks melee for adjacent")
	# далеко -> ranged
	enemy.x = 4
	enemy.y = 0
	enemy.hp = 100
	var dmg2 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg2 == CombatTypes.HERO_BASIC_RANGED_DAMAGE, "attack dispatch picks ranged for far")
	# за пределами досягаемости -> 0
	enemy.x = 7
	enemy.y = 7
	var dmg3 := ctrl.attack(hero.id, enemy.id)
	_chk(dmg3 == 0, "attack dispatch out of range -> 0")
	ctrl.free()


func _test_initiative_with_mods() -> void:
	var hero := CombatUnit.new()
	hero.id = "h"
	hero.side = CombatTypes.Side.PLAYER
	hero.initiative_base = 10
	hero.max_hp = 10
	hero.hp = 10
	# без карты
	_chk(CombatRules.compute_initiative_with_mods(hero) == 10, "initiative no card = 10")
	# с картой и модом +2 инициативы
	var card := CardInstance.new()
	card.id = "c"
	card.template_id = "hero_warrior"
	card.mod_slots = [ModSlotState.filled("mod-initiative", 0)]
	hero.card = card
	_chk(CombatRules.compute_initiative_with_mods(hero) == 12, "initiative with mod +2 = 12")
	# сравнение порядка: герой(12) раньше врага(11)
	var enemy := CombatUnit.new()
	enemy.id = "e"
	enemy.side = CombatTypes.Side.ENEMY
	enemy.initiative_base = 11
	enemy.max_hp = 10
	enemy.hp = 10
	var order := CombatRules.build_round_turn_order([hero, enemy])
	_chk(order.size() == 2 and order[0] == "h", "initiative order: hero first with mod")


func _test_cell_helpers() -> void:
	_chk(CombatGrid.in_bounds(0, 0, 8, 8), "in_bounds true")
	_chk(not CombatGrid.in_bounds(8, 0, 8, 8), "in_bounds false x=8")
	_chk(not CombatGrid.in_bounds(-1, 0, 8, 8), "in_bounds false x=-1")
	_chk(CombatGrid.manhattan(0, 0, 2, 3) == 5, "manhattan 5")
	_chk(CombatGrid.cell_key(2, 5) == "2,5", "cell_key")


## Проходимость петли: сценарий first_blood, герои бьют врагов до победы
## (по очереди, «в лоб»), end_turn двигает инициативу. Проверяем, что бой
## завершается победой без зацикливания и ошибок логики.
func _test_playable_loop() -> void:
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	_chk(ctrl.state.phase == CombatTypes.BattlePhase.ONGOING, "loop: starts ongoing")
	var guard := 0
	while ctrl.state.phase == CombatTypes.BattlePhase.ONGOING and guard < 500:
		guard += 1
		var actor_id := ctrl.current_actor_id()
		var actor := ctrl.state.get_unit(actor_id)
		if actor == null:
			break
		if actor.side == CombatTypes.Side.PLAYER:
			# Герой: подойти к ближайшему врагу вплотную и ударить.
			var target := _nearest_enemy(ctrl.state, actor)
			if target != null:
				if CombatGrid.manhattan(actor.x, actor.y, target.x, target.y) > 1:
					_step_toward(ctrl, actor, target)
				ctrl.attack(actor.id, target.id)
		ctrl.end_turn()
	_chk(ctrl.state.phase == CombatTypes.BattlePhase.VICTORY, "loop: ends in VICTORY (guard=" + str(guard) + ", phase=" + str(ctrl.state.phase) + ")")
	ctrl.free()


func _nearest_enemy(state: CombatState, actor: CombatUnit) -> CombatUnit:
	var best: CombatUnit = null
	var best_d := 9999
	for u in state.units:
		if not u.is_alive() or u.side == actor.side:
			continue
		var d := CombatGrid.manhattan(actor.x, actor.y, u.x, u.y)
		if d < best_d:
			best_d = d
			best = u
	return best


func _step_toward(ctrl: CombatController, actor: CombatUnit, target: CombatUnit) -> void:
	var reach := ctrl.get_reachable_for(actor.id)
	if reach.is_empty():
		return
	var best_key := ""
	var best_d := CombatGrid.manhattan(actor.x, actor.y, target.x, target.y)
	for k in reach.keys():
		var parts := String(k).split(",")
		var d := CombatGrid.manhattan(int(parts[0]), int(parts[1]), target.x, target.y)
		if d < best_d:
			best_d = d
			best_key = String(k)
	if best_key == "":
		return
	var p := best_key.split(",")
	ctrl.move_unit(actor.id, int(p[0]), int(p[1]))
