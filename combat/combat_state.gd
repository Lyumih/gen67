class_name CombatState
extends RefCounted
## Состояние боя (данные-экземпляр). См. ADR-007.
## Соответствует BattleState из gen-sp/types.ts (подмножество под Срез 1).

var width: int = 8
var height: int = 8
## Словарь стен: ключ "x,y" -> true. Аналог walls: Set<string> в gen-sp.
var walls: Dictionary = {}
var units: Array[CombatUnit] = []
var turn_order: Array[String] = []
var current_turn_index: int = 0
## 1-based номер раунда.
var round_number: int = 1
var phase: int = CombatTypes.BattlePhase.ONGOING
## Сила мира кампании (пока не используется в Срезе 1, но поле нужно для модели).
var world_power: int = 0
## Срез 12 (баланс): кулдаун дальней атаки героя, unit_id -> ходы (канон heroRangedCooldown.ts).
var hero_ranged_cooldown: Dictionary = {}
## Пропустить тик кулдауна для актёра, который только что отстрелялся.
var skip_hero_cooldown_tick: bool = false

func add_wall(x: int, y: int) -> void:
	walls[CombatGrid.cell_key(x, y)] = true

func get_unit(unit_id: String) -> CombatUnit:
	for u in units:
		if u.id == unit_id:
			return u
	return null

func alive_units() -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	for u in units:
		if u.is_alive():
			out.append(u)
	return out

func to_dict() -> Dictionary:
	var units_arr: Array = []
	for u in units:
		units_arr.append(u.to_dict())
	var walls_arr: Array = []
	for k in walls.keys():
		walls_arr.append(k)
	return {
		"width": width,
		"height": height,
		"walls": walls_arr,
		"units": units_arr,
		"turn_order": turn_order.duplicate(),
		"current_turn_index": current_turn_index,
		"round_number": round_number,
		"phase": phase,
		"world_power": world_power,
		"hero_ranged_cooldown": hero_ranged_cooldown.duplicate(true),
		"skip_hero_cooldown_tick": skip_hero_cooldown_tick,
	}

static func from_dict(d: Dictionary) -> CombatState:
	var s := CombatState.new()
	s.width = int(d.get("width", 8))
	s.height = int(d.get("height", 8))
	s.walls = {}
	for w in d.get("walls", []):
		s.walls[String(w)] = true
	s.units = []
	for ud in d.get("units", []):
		s.units.append(CombatUnit.from_dict(ud))
	s.turn_order = []
	for tid in d.get("turn_order", []):
		s.turn_order.append(String(tid))
	s.current_turn_index = int(d.get("current_turn_index", 0))
	s.round_number = int(d.get("round_number", 1))
	s.phase = int(d.get("phase", CombatTypes.BattlePhase.ONGOING))
	s.world_power = int(d.get("world_power", 0))
	var cd_data = d.get("hero_ranged_cooldown", {})
	if cd_data is Dictionary:
		for k in cd_data.keys():
			s.hero_ranged_cooldown[String(k)] = int(cd_data[k])
	s.skip_hero_cooldown_tick = bool(d.get("skip_hero_cooldown_tick", false))
	return s
