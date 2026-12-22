class_name Expedition
extends RefCounted
## Экспедиция: цепочка сценариев. Канон gen-sp/types.ts:
##   Expedition { scenarioChainId, generationSeed, partySize, squadSnapshot,
##                battleIndex, battleCount, shopLocked }
## В Godot: данные-экземпляр + сериализация (RefCounted с to_dict/from_dict).

var scenario_chain_id: String = ""
var generation_seed: int = 0
var party_size: int = 0
## Индекс текущего боя в цепочке (0-based).
var battle_index: int = 0
## Сколько боёв в цепочке.
var battle_count: int = 0
## Заблокирован ли магазин между боями.
var shop_locked: bool = true


func to_dict() -> Dictionary:
	return {
		"scenario_chain_id": scenario_chain_id,
		"generation_seed": generation_seed,
		"party_size": party_size,
		"battle_index": battle_index,
		"battle_count": battle_count,
		"shop_locked": shop_locked,
	}


static func from_dict(d: Dictionary) -> Expedition:
	var e := Expedition.new()
	e.scenario_chain_id = String(d.get("scenario_chain_id", ""))
	e.generation_seed = int(d.get("generation_seed", 0))
	e.party_size = int(d.get("party_size", 0))
	e.battle_index = int(d.get("battle_index", 0))
	e.battle_count = int(d.get("battle_count", 0))
	e.shop_locked = bool(d.get("shop_locked", true))
	return e


## Бой завершён победой: перейти к следующему бою в цепочке.
## Возвращает true, если цепочка завершена (все бои пройдены).
func advance() -> bool:
	battle_index += 1
	return battle_index >= battle_count


## Оставшиеся бои в цепочке (включая текущий).
func battles_remaining() -> int:
	return maxi(0, battle_count - battle_index)


func is_finished() -> bool:
	return battle_index >= battle_count


## Срез 12: id сценария текущего боя цепочки (по chain id + seed).
func current_scenario_id() -> String:
	var ids := ExpeditionChains.resolve_scenarios_for(self)
	if battle_index < 0 or battle_index >= ids.size():
		return ""
	return ids[battle_index]


## Срез 12: список id сценариев всей цепочки (детерминированно по seed).
func scenario_ids() -> Array[String]:
	return ExpeditionChains.resolve_scenarios_chain_id(scenario_chain_id, generation_seed)


## Срез 12: следующий бой после победы; true, если цепочка завершена.
## В отличие от advance() не двигает индекс, если цепочка уже завершена.
func advance_to_next() -> bool:
	if is_finished():
		return true
	return advance()
