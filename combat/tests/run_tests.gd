extends Node
## Headless-тесты боевой логики Среза 1. Запуск сценой res://combat/tests/run_tests.tscn
## (или через MCP прогон сцены). Проверяем чистые формулы:
## манхэттен, LoS, инициатива, порядок, advance_turn, урон, сериализация.

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: %s" % label)


func _ready() -> void:
	# --- Grid ---
	_check(CombatGrid.manhattan(0, 0, 3, 4) == 7, "manhattan 0,0 -> 3,4 == 7")
	_check(CombatGrid.cell_key(2, 5) == "2,5", "cell_key")
	_check(CombatGrid.in_bounds(0, 0, 8, 8), "in_bounds true")
	_check(not CombatGrid.in_bounds(-1, 0, 8, 8), "in_bounds false")
	var walls := {"1,1": true}
	_check(CombatGrid.is_blocked_cell(1, 1, 8, 8, walls), "is_blocked_cell wall")
	_check(CombatGrid.is_blocked_cell(-1, 0, 8, 8, walls), "is_blocked_cell out of bounds")
	_check(not CombatGrid.is_blocked_cell(2, 2, 8, 8, walls), "is_blocked_cell free")

	# --- Line of sight ---
	# Прямой луч по горизонтали, без стен.
	_check(CombatGrid.has_line_of_sight(0, 0, 3, 0, {}), "LoS straight clear")
	# Стена между: (1,0) блокирует (0,0)->(3,0).
	_check(not CombatGrid.has_line_of_sight(0, 0, 3, 0, {"1,0": true}), "LoS blocked by wall")
	# Стена на самом конце не блокирует.
	_check(CombatGrid.has_line_of_sight(0, 0, 3, 0, {"3,0": true}), "LoS wall at target ok")

	# --- Initiative & turn order ---
	var u1 := CombatUnit.new()
	u1.id = "u1"
	u1.side = CombatTypes.Side.PLAYER
	u1.initiative_base = 10
	u1.hp = 5
	u1.max_hp = 5

	var u2 := CombatUnit.new()
	u2.id = "u2"
	u2.side = CombatTypes.Side.ENEMY
	u2.initiative_base = 12
	u2.hp = 5
	u2.max_hp = 5

	var u3 := CombatUnit.new()
	u3.id = "u3"
	u3.side = CombatTypes.Side.ENEMY
	u3.initiative_base = 12
	u3.hp = 5
	u3.max_hp = 5

	_check(CombatRules.compute_initiative(u1) == 10, "initiative base")
	_check(CombatRules.compute_initiative(u1, 2, 1) == 13, "initiative bonuses")

	var units: Array[CombatUnit] = [u1, u2, u3]
	var order := CombatRules.build_round_turn_order(units)
	# u2 и u3 по 12 — тай-брейк по id, значит u2 раньше u3; u1 (10) последний.
	_check(order == ["u2", "u3", "u1"], "round turn order (init desc, id tiebreak)")

	# --- Attacks ---
	u1.x = 0
	u1.y = 0
	u2.x = 1
	u2.y = 0
	_check(CombatRules.can_melee_attack(u1, u2), "can_melee adjacent")
	u3.x = 2
	u3.y = 0
	_check(not CombatRules.can_melee_attack(u1, u3), "can_melee non-adjacent")
	_check(CombatRules.can_ranged_attack(u1, u3, 6, {}), "can_ranged in range clear")
	_check(not CombatRules.can_ranged_attack(u1, u3, 1, {}), "can_ranged out of range")
	_check(not CombatRules.can_ranged_attack(u1, u3, 6, {"1,0": true}), "can_ranged blocked")

	# --- Damage / heal ---
	var dmg_target := CombatUnit.new()
	dmg_target.max_hp = 10
	dmg_target.hp = 10
	CombatRules.with_damage(dmg_target, 4)
	_check(dmg_target.hp == 6, "with_damage 10-4=6")
	CombatRules.with_damage(dmg_target, 99)
	_check(dmg_target.hp == 0, "with_damage clamps 0")
	CombatRules.with_heal(dmg_target, 3)
	_check(dmg_target.hp == 3, "with_heal 0+3=3")
	CombatRules.with_heal(dmg_target, 99)
	_check(dmg_target.hp == 10, "with_heal clamps max_hp")

	# --- State + advance_turn (round wrap) ---
	var s := CombatState.new()
	s.width = 8
	s.height = 8
	var a := CombatUnit.new()
	a.id = "a"
	a.side = CombatTypes.Side.PLAYER
	a.initiative_base = 10
	a.hp = 5
	a.max_hp = 5
	var b := CombatUnit.new()
	b.id = "b"
	b.side = CombatTypes.Side.ENEMY
	b.initiative_base = 12
	b.hp = 5
	b.max_hp = 5
	s.units = [a, b]
	CombatRules.start_battle(s)
	_check(s.round_number == 1, "start_battle round 1")
	_check(s.turn_order == ["b", "a"], "start_battle order [b,a]")
	_check(CombatRules.current_actor_id(s) == "b", "first actor b")
	CombatRules.advance_turn(s)
	_check(CombatRules.current_actor_id(s) == "a", "after advance actor a")
	CombatRules.advance_turn(s)
	_check(CombatRules.current_actor_id(s) == "b", "after wrap actor b")
	_check(s.round_number == 2, "round increments on wrap")

	# --- Phase check ---
	CombatRules.check_phase(s)
	_check(s.phase == CombatTypes.BattlePhase.ONGOING, "phase ongoing")
	b.hp = 0
	CombatRules.check_phase(s)
	_check(s.phase == CombatTypes.BattlePhase.VICTORY, "phase victory (enemy dead)")

	# --- Serialization round-trip ---
	var sd := s.to_dict()
	var s2 := CombatState.from_dict(sd)
	_check(s2.width == 8 and s2.height == 8, "state round-trip dims")
	_check(s2.units.size() == 2, "state round-trip units count")
	_check(s2.get_unit("a") != null and s2.get_unit("a").hp == 5, "state round-trip unit hp")
	_check(s2.round_number == s.round_number, "state round-trip round")

	# --- Scenario build ---
	var scen := ContentDB.get_scenario("scenario_first_blood")
	_check(not scen.is_empty(), "scenario loaded")
	var built := Scenarios.build_state(scen)
	_check(built.units.size() == 4, "scenario builds 4 units")
	_check(built.walls.size() == 4, "scenario walls count 4")
	_check(built.phase == CombatTypes.BattlePhase.ONGOING, "scenario phase ongoing")
	_check(built.turn_order.size() == 4, "scenario turn order size 4")

	# --- Controller flow (start + attack + end_turn) ---
	var ctrl := CombatController.new()
	ctrl.start_scenario("scenario_first_blood")
	_check(ctrl.state != null, "controller state exists")
	var state := ctrl.state
	# найдём героя и врага
	var hero: CombatUnit = null
	var enemy: CombatUnit = null
	for u in state.units:
		if u.side == CombatTypes.Side.PLAYER and hero == null:
			hero = u
		if u.side == CombatTypes.Side.ENEMY and enemy == null:
			enemy = u
	_check(hero != null and enemy != null, "controller: hero and enemy present")
	# поставим рядом и ударим в ближнем бою
	hero.x = enemy.x - 1
	hero.y = enemy.y
	var hp_before := enemy.hp
	var dealt := ctrl.attack_melee(hero.id, enemy.id)
	_check(dealt == CombatTypes.HERO_BASIC_MELEE_DAMAGE, "controller melee dmg constant")
	_check(enemy.hp == hp_before - dealt, "controller melee hp applied")
	ctrl.free()

	# --- ContentDB sanity ---
	_check(ContentDB.all_heroes().size() >= 3, ">=3 heroes in catalog")
	_check(ContentDB.all_enemies().size() == 3, "3 enemies in catalog")
	_check(ContentDB.all_bosses().size() == 1, "1 boss in catalog")
	_check(ContentDB.all_scenarios().size() == 1, "1 scenario in catalog")

	print("TESTS: passed=%d failed=%d" % [_passed, _failed])
	if _failed > 0:
		get_tree().quit(1)
	else:
		get_tree().quit(0)
