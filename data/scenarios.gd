class_name Scenarios
extends RefCounted
## Сценарии боя (данные). См. ADR-006.
## Минимум под Срез 1: 1 сценарий на сетке.

## Поля сценария:
##   id, label, width, height,
##   walls: Array[Vector2i]  (клетки-стены)
##   units: Array[Dictionary]  { template_id, side, x, y, unit_level }
const SCENARIOS: Array[Dictionary] = [
	{
		"id": "scenario_first_blood",
		"label": "Первая кровь",
		"width": 8,
		"height": 8,
		"walls": [
			Vector2i(3, 2), Vector2i(3, 3), Vector2i(4, 4), Vector2i(4, 5),
		],
		"units": [
			{"template_id": "hero_warrior", "side": "player", "x": 1, "y": 3, "unit_level": 1},
			{"template_id": "hero_ranger", "side": "player", "x": 1, "y": 5, "unit_level": 1},
			{"template_id": "enemy_goblin", "side": "enemy", "x": 6, "y": 3, "unit_level": 1},
			{"template_id": "enemy_skeleton", "side": "enemy", "x": 6, "y": 5, "unit_level": 1},
		],
	},
]


static func all_scenarios() -> Array[Dictionary]:
	return SCENARIOS


static func get_scenario(id: String) -> Dictionary:
	for s in SCENARIOS:
		if s.get("id", "") == id:
			return s
	return {}


## Строит CombatState из сценария (стартовая расстановка). Детерминированно.
static func build_state(scenario: Dictionary) -> CombatState:
	var state := CombatState.new()
	state.width = int(scenario.get("width", 8))
	state.height = int(scenario.get("height", 8))
	for w in scenario.get("walls", []):
		if w is Vector2i:
			state.add_wall(w.x, w.y)
	for ud in scenario.get("units", []):
		var tpl_id := String(ud.get("template_id", ""))
		var side_str := String(ud.get("side", "player"))
		var side := CombatTypes.side_from_string(side_str)
		var tpl: Dictionary
		if side == CombatTypes.Side.PLAYER:
			tpl = UnitsCatalog.get_hero(tpl_id)
		else:
			tpl = UnitsCatalog.get_enemy(tpl_id)
		if tpl.is_empty():
			continue
		var unit := UnitsCatalog.make_unit(
			tpl,
			side,
			int(ud.get("x", 0)),
			int(ud.get("y", 0)),
			int(ud.get("unit_level", 1))
		)
		# Срез 3: героям выдаём карту-носитель Memento (пустые слоты).
		if side == CombatTypes.Side.PLAYER:
			var card := CardInstance.new()
			card.id = "card_" + unit.id
			card.template_id = tpl_id
			card.global_level = 1
			card.uses_count = 0
			card.mod_slots = []
			unit.card = card
		state.units.append(unit)
	CombatRules.start_battle(state)
	return state
