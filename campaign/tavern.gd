class_name Tavern
extends RefCounted
## Таверна: генерация кандидатов найма (детерминированно через Rng).
## Канон gen-sp/tavern/generateCandidates.ts:
##   TAVERN_REFRESH_COST = 15, TAVERN_CANDIDATE_COUNT = 3,
##   кандидат = { candidateId, classId, price, baseStatRating, baseStats }.
## В Godot: кандидат — Dictionary (сериализуемо), класс — id из UnitsCatalog.HEROES.

const TAVERN_REFRESH_COST: int = 15
const TAVERN_CANDIDATE_COUNT: int = 3
## Диапазон «оценки» статов (упрощённо; целое 0..100).
const RATING_MIN: int = 20
const RATING_MAX: int = 100


## Кандидат по классу-герою: цена = hire_price, рейтинг — детерминированный ролл.
static func candidate_for_class(class_id: String, rng: Rng, index: int) -> Dictionary:
	var hero := UnitsCatalog.get_hero(class_id)
	if hero.is_empty():
		return {}
	# Упрощённый ролл оценки статов (в gen-sp — rollBaseStatsForClass + computeBaseStatRating).
	var rating := RATING_MIN + rng.next_int(RATING_MAX - RATING_MIN + 1)
	return {
		"candidate_id": "cand_" + class_id + "_" + str(index),
		"class_id": class_id,
		"label": String(hero.get("label", class_id)),
		"price": int(hero.get("hire_price", 0)),
		"base_stat_rating": rating,
	}


## Сгенерировать count кандидатов (класс случайный из HEROES; цена — hire_price).
static func generate_candidates(rng: Rng, count: int = TAVERN_CANDIDATE_COUNT) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var heroes := UnitsCatalog.all_heroes()
	if heroes.is_empty():
		return out
	for i in range(count):
		var class_idx := rng.next_int(heroes.size())
		var class_id := String(heroes[class_idx].get("id", ""))
		var cand := candidate_for_class(class_id, rng, i)
		if not cand.is_empty():
			out.append(cand)
	return out


## Прокрутить кандидатов за плату: списывает TAVERN_REFRESH_COST золота.
## Возвращает новый список кандидатов (пустой, если золота не хватило).
static func refresh(campaign: CampaignState, rng: Rng) -> Array[Dictionary]:
	if campaign.gold < TAVERN_REFRESH_COST:
		return []
	campaign.gold -= TAVERN_REFRESH_COST
	var cands := generate_candidates(rng, TAVERN_CANDIDATE_COUNT)
	campaign.tavern_candidates = cands
	return cands


## Нанять кандидата: списать цену, добавить персонажа в кампанию и в слот отряда.
## Возвращает CharacterInstance или null (если золота не хватило).
static func hire(campaign: CampaignState, candidate: Dictionary) -> CharacterInstance:
	var price := int(candidate.get("price", 0))
	if campaign.gold < price:
		return null
	campaign.gold -= price
	var ch := CharacterInstance.new()
	ch.id = "char_" + String(candidate.get("candidate_id", "x"))
	ch.template_id = String(candidate.get("class_id", ""))
	ch.unit_level = 1
	campaign.characters.append(ch)
	# В слот отряда — в первый свободный.
	if campaign.squad != null and not campaign.squad.is_full():
		campaign.squad.add_character(ch.id)
	return ch
