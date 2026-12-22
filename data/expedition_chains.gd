class_name ExpeditionChains
extends RefCounted
## Каталог цепочек сценариев (экспедиции). Канон gen-sp/expedition/config.ts:
##   ExpeditionChainConfig { id, label, description, kind: 'static'|'procedural',
##     partySize: number|{min,max}, battleCount: number|{min,max},
##     battleScenarioIds? (static), generatorId? (procedural) }
## В Godot: данные-записи Array[Dictionary], статические функции.

const EXPEDITION_CHAINS: Array[Dictionary] = [
	{
		"id": "campaign-main",
		"label": "Основная кампания",
		"description": "Три боя подряд по сценариям кампании.",
		"kind": "static",
		"party_size": 1,
		"battle_count": 3,
		"battle_scenario_ids": ["scenario_first_blood", "scenario_first_blood", "scenario_first_blood"],
		"inter_battle_revive_all_downed": true,
	},
	{
		"id": "procedural-3",
		"label": "Процедурная экспедиция",
		"description": "Процедурная цепочка от seed.",
		"kind": "procedural",
		"party_size": {"min": 1, "max": 3},
		"battle_count": {"min": 2, "max": 4},
		"generator_id": "default_procedural",
	},
	{
		"id": "test-single-battle",
		"label": "Тест: один бой",
		"description": "Один сценарий (dev).",
		"kind": "static",
		"party_size": 1,
		"battle_count": 1,
		"battle_scenario_ids": ["scenario_first_blood"],
	},
]


static func all_chains() -> Array[Dictionary]:
	return EXPEDITION_CHAINS


static func get_chain(id: String) -> Dictionary:
	for c in EXPEDITION_CHAINS:
		if String(c.get("id", "")) == id:
			return c
	return {}


## Развернуть число или диапазон в значение по rng (канон resolveRangedConfig):
## floor(min + rng * (max - min + 1)), clamped к [min, max].
static func resolve_ranged(cfg: Variant, rng: Rng) -> int:
	if cfg is int or cfg is float:
		return int(cfg)
	if cfg is Dictionary:
		var lo := int(cfg.get("min", 0))
		var hi := int(cfg.get("max", lo))
		var span := hi - lo + 1
		var rolled := int(floor(float(lo) + _rng_unit(rng) * float(span)))
		return clampi(rolled, lo, hi)
	return 0


static func _rng_unit(rng: Rng) -> float:
	# Rng реализует next_float() -> [0,1).
	return rng.next_float()


## Party size цепочки (число или диапазон).
static func resolve_party_size(chain: Dictionary, rng: Rng) -> int:
	return resolve_ranged(chain.get("party_size", 1), rng)


## Число боёв цепочки.
static func resolve_battle_count(chain: Dictionary, rng: Rng) -> int:
	return resolve_ranged(chain.get("battle_count", 1), rng)


## Составить список id сценариев для цепочки (static: из battle_scenario_ids;
## procedural: из генератора по seed, детерминированно).
static func resolve_scenarios(chain: Dictionary, seed_value: int) -> Array[String]:
	var kind := String(chain.get("kind", "static"))
	if kind == "static":
		var out: Array[String] = []
		for id in chain.get("battle_scenario_ids", []):
			out.append(String(id))
		return out
	# procedural: берём все доступные сценарии и повторяем по seed.
	var rng := Rng.new(seed_value)
	var all := Scenarios.all_scenarios()
	var out2: Array[String] = []
	var count := resolve_battle_count(chain, rng)
	if all.is_empty():
		return out2
	for _i in range(count):
		out2.append(String(all[rng.next_int(all.size())].get("id", "")))
	return out2


## Создать Expedition из цепочки и seed (детерминированно).
static func create_expedition(chain: Dictionary, seed_value: int) -> Expedition:
	var rng := Rng.new(seed_value)
	var e := Expedition.new()
	e.scenario_chain_id = String(chain.get("id", ""))
	e.generation_seed = seed_value
	e.party_size = resolve_party_size(chain, rng)
	e.battle_count = resolve_battle_count(chain, rng)
	e.battle_index = 0
	e.shop_locked = true
	return e


## Срез 12: развернуть список id сценариев по chain id + seed (для Expedition).
static func resolve_scenarios_chain_id(chain_id: String, seed_value: int) -> Array[String]:
	var chain := get_chain(chain_id)
	if chain.is_empty():
		return []
	return resolve_scenarios(chain, seed_value)


## Срез 12: сценарии конкретной экспедиции (по её chain id + seed).
static func resolve_scenarios_for(expedition: Expedition) -> Array[String]:
	if expedition == null:
		return []
	return resolve_scenarios_chain_id(expedition.scenario_chain_id, expedition.generation_seed)
