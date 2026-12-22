class_name CampaignState
extends RefCounted
## Состояние кампании (мета-прогресс). См. gen-sp/types.ts CampaignState (подмножество MVP).
## Только данные + сериализация. Логика — в CampaignRewards / SaveCodec.

## Индекс текущего сценария в цепочке (MVP: один сценарий — 0).
var scenario_index: int = 0
## Золото за победы.
var gold: int = 0
## Сила мира: растёт на 1 за каждого убитого врага (WORLD_POWER_PER_ENEMY_KILL).
var world_power: int = 0
## Фаза кампании: "hub" / "battle" / "victory" / "defeat".
var phase: String = "hub"
## Персонажи-герои (массив; не одиночка).
var characters: Array[CharacterInstance] = []
## Отряд в хабе (слоты id персонажей). См. Squad.
var squad: Squad = Squad.new()
## Кандидаты таверны (Dictionary из Tavern.generate_candidates). См. Tavern.
var tavern_candidates: Array[Dictionary] = []
## Башня (режим «бесконечная башня»). Может быть null. См. Tower.
var tower: Tower = null
## Экспедиция (цепочка сценариев). Может быть null. См. Expedition.
var expedition: Expedition = null
## Офферы магазина (Dictionary {kind, template_id}). См. Shop.
var shop_offers: Array[Dictionary] = []


func to_dict() -> Dictionary:
	var chars: Array = []
	for c in characters:
		chars.append(c.to_dict())
	return {
		"scenario_index": scenario_index,
		"gold": gold,
		"world_power": world_power,
		"phase": phase,
		"characters": chars,
		"squad": (squad.to_dict() if squad != null else null),
		"tavern_candidates": tavern_candidates.duplicate(true),
		"tower": (tower.to_dict() if tower != null else null),
		"expedition": (expedition.to_dict() if expedition != null else null),
		"shop_offers": shop_offers.duplicate(true),
	}


static func from_dict(d: Dictionary) -> CampaignState:
	var s := CampaignState.new()
	s.scenario_index = int(d.get("scenario_index", 0))
	s.gold = int(d.get("gold", 0))
	s.world_power = int(d.get("world_power", 0))
	s.phase = String(d.get("phase", "hub"))
	s.characters = []
	for cd in d.get("characters", []):
		if cd is Dictionary:
			s.characters.append(CharacterInstance.from_dict(cd))
	var squad_data = d.get("squad", null)
	if squad_data is Dictionary:
		s.squad = Squad.from_dict(squad_data)
	s.tavern_candidates = []
	for tc in d.get("tavern_candidates", []):
		if tc is Dictionary:
			s.tavern_candidates.append(tc.duplicate(true))
	var tower_data = d.get("tower", null)
	if tower_data is Dictionary:
		s.tower = Tower.from_dict(tower_data)
	var exp_data = d.get("expedition", null)
	if exp_data is Dictionary:
		s.expedition = Expedition.from_dict(exp_data)
	s.shop_offers = []
	for so in d.get("shop_offers", []):
		if so is Dictionary:
			s.shop_offers.append(so.duplicate(true))
	return s
