class_name CampaignRewards
extends RefCounted
## Награды за победу (чистые функции). Канон — gen-sp:
##   campaign/scenarioRewards.ts: goldForScenarioVictory(idx) = 50 + enemySpawnCount*5
##   battle/reducer.ts:            WORLD_POWER_PER_ENEMY_KILL = 1
## Размер награды не зависит от UI и RNG (детерминизм).

const BASE_SCENARIO_GOLD: int = 50
const GOLD_PER_ENEMY_SPAWN: int = 5
## Прирост worldPower за смерть врага (канон).
const WORLD_POWER_PER_ENEMY_KILL: int = 1


## Золото за победу в сценарии по индексу в списке сценариев.
## Считает число стартовых врагов в сценарии (как enemySpawnCount в gen-sp).
static func gold_for_scenario_victory(scenario_slot_index: int) -> int:
	var scenarios := Scenarios.all_scenarios()
	if scenario_slot_index < 0 or scenario_slot_index >= scenarios.size():
		return BASE_SCENARIO_GOLD
	var sc: Dictionary = scenarios[scenario_slot_index]
	return BASE_SCENARIO_GOLD + enemy_spawn_count(sc) * GOLD_PER_ENEMY_SPAWN


## Число врагов-спавнов в сценарии (side == "enemy").
static func enemy_spawn_count(scenario: Dictionary) -> int:
	var n := 0
	for ud in scenario.get("units", []):
		if String(ud.get("side", "")) == "enemy":
			n += 1
	return n


## Прирост worldPower за убийство врага (чистая; см. канон).
static func world_power_gain_for_enemy_kill() -> int:
	return WORLD_POWER_PER_ENEMY_KILL


## Итог победы: золото + перенос worldPower из боя в кампанию + переход фазы.
## Возвращает словарь-отчёт { gold_gained, world_power_after }.
## Никакого RNG: Lm-бросок выполняется в бою (ModLevel, см. CombatController).
static func apply_victory(campaign: CampaignState, battle_world_power: int, scenario_slot_index: int) -> Dictionary:
	var gain := gold_for_scenario_victory(scenario_slot_index)
	campaign.gold += gain
	# worldPower из боя (растёт на смерти врага) переносится в кампанию.
	if battle_world_power > campaign.world_power:
		campaign.world_power = battle_world_power
	campaign.phase = "victory"
	return {"gold_gained": gain, "world_power_after": campaign.world_power}
