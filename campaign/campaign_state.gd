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
	return s
