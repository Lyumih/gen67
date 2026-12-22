class_name ExpeditionResults
extends RefCounted
## Срез 12: итоги экспедиции (чистые функции + данные для UI-экрана).
## Экран рисует UI-узел (ExpeditionResultsPanel), логика здесь — без узлов.
## Считает: имя цепочки, число боёв, пройдено/провалено, золото/опыт (если есть).

## Сводка по экспедиции (Dictionary, сериализуемо).
## status: "active" | "finished" | "none".
static func summary(campaign: CampaignState) -> Dictionary:
	if campaign == null or campaign.expedition == null:
		return {
			"status": "none",
			"chain_id": "",
			"chain_label": "",
			"battle_index": 0,
			"battle_count": 0,
			"battles_won": 0,
			"battles_remaining": 0,
			"lines": ["Активной экспедиции нет."],
		}
	var e := campaign.expedition
	var chain := ExpeditionChains.get_chain(e.scenario_chain_id)
	var label := String(chain.get("label", e.scenario_chain_id))
	var finished := e.is_finished()
	var won := maxi(0, mini(e.battle_index, e.battle_count))
	var lines: Array[String] = []
	lines.append("Экспедиция: %s" % label)
	lines.append("Бои: %d / %d" % [won, e.battle_count])
	lines.append("Осталось: %d" % e.battles_remaining())
	lines.append("Отряд: %d" % e.party_size)
	lines.append("Seed: %d" % e.generation_seed)
	if finished:
		lines.append("ИТОГ: экспедиция завершена — ПОБЕДА!")
	else:
		var sid := e.current_scenario_id()
		lines.append("Следующий бой: %s" % (sid if sid != "" else "—"))
	return {
		"status": ("finished" if finished else "active"),
		"chain_id": e.scenario_chain_id,
		"chain_label": label,
		"battle_index": e.battle_index,
		"battle_count": e.battle_count,
		"battles_won": won,
		"battles_remaining": e.battles_remaining(),
		"lines": lines,
	}


## Итоговая награда за завершение экспедиции (золото): базовая 50 + 10 за бой.
## Чистая функция, не мутирует кампанию. Возвращает {gold}.
static func completion_reward(expedition: Expedition) -> Dictionary:
	if expedition == null:
		return {"gold": 0}
	return {"gold": 50 + 10 * expedition.battle_count}


## Применить награду при завершении экспедиции (золото в кампанию).
## Возвращает начисленное золото (0, если экспедиция не завершена).
static func apply_completion_reward(campaign: CampaignState) -> int:
	if campaign == null or campaign.expedition == null:
		return 0
	var e := campaign.expedition
	if not e.is_finished():
		return 0
	var gold := int(completion_reward(e).get("gold", 0))
	campaign.gold += gold
	return gold
