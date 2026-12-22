class_name Shop
extends RefCounted
## Магазин между боями. Канон gen-sp/shop/generateShopOffers.ts + config/skillAcquisition.ts.
## Оффер: { kind: 'item'|'skill'|'passive', template_id } — Dictionary.
## Цены: предмет — по шаблону (shop_price), skill/passive — shopSkillPrice/shopPassivePrice.

## Число слотов предметов в магазине.
const SHOP_ITEM_SLOT_COUNT: int = 5
## Шансы (PROD-ветка канона: skill/passive 0.03, цена 1000, рефреш 100).
const SHOP_SKILL_OFFER_CHANCE: float = 0.03
const SHOP_PASSIVE_OFFER_CHANCE: float = 0.03
const SHOP_SKILL_PRICE: int = 1000
const SHOP_PASSIVE_PRICE: int = 1000
const SHOP_REFRESH_COST: int = 100


## Уникальные (без повторов) template_id предметов из пула (канон pickUniqueItemTemplateIds).
static func pick_unique_items(rng: Rng, count: int) -> Array[String]:
	var pool: Array[String] = []
	for it in ItemsCatalog.all_items():
		pool.append(String(it.get("id", "")))
	var picked: Array[String] = []
	while picked.size() < count and pool.size() > 0:
		var idx := rng.next_int(pool.size())
		picked.append(pool[idx])
		pool.remove_at(idx)
	return picked


## Сгенерировать офферы магазина: SHOP_ITEM_SLOT_COUNT предметов + опционально skill/passive.
static func generate_offers(rng: Rng) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for tid in pick_unique_items(rng, SHOP_ITEM_SLOT_COUNT):
		offers.append({"kind": "item", "template_id": tid})
	if rng.next_float() < SHOP_SKILL_OFFER_CHANCE:
		var skill_pool := _skill_pool()
		if skill_pool.size() > 0:
			offers.append({"kind": "skill", "template_id": skill_pool[rng.next_int(skill_pool.size())]})
	if rng.next_float() < SHOP_PASSIVE_OFFER_CHANCE:
		var passive_pool := _passive_pool()
		if passive_pool.size() > 0:
			offers.append({"kind": "passive", "template_id": passive_pool[rng.next_int(passive_pool.size())]})
	return offers


## Цена оффера. Возвращает 0, если оффер невалиден.
static func offer_price(offer: Dictionary) -> int:
	var kind := String(offer.get("kind", ""))
	if kind == "item":
		var t := ItemsCatalog.get_item(String(offer.get("template_id", "")))
		return int(t.get("shop_price", 0))
	elif kind == "skill":
		return SHOP_SKILL_PRICE
	elif kind == "passive":
		return SHOP_PASSIVE_PRICE
	return 0


## Обновить ассортимент за плату: списать SHOP_REFRESH_COST, сгенерировать новый.
## Возвращает новые офферы (пустой массив, если золота не хватило).
static func refresh(campaign: CampaignState, rng: Rng) -> Array[Dictionary]:
	if campaign.gold < SHOP_REFRESH_COST:
		return []
	campaign.gold -= SHOP_REFRESH_COST
	var offers := generate_offers(rng)
	campaign.shop_offers = offers
	return offers


## Купить оффер. Возвращает созданный объект (ItemInstance/CharacterInstance) или null.
## Для item — создаёт ItemInstance и кладёт в items? (магазин предметов — в инвентарь).
## Для passive/skill — создаёт PassiveInstance и кладёт в passives персонажа.
static func buy(campaign: CampaignState, offer: Dictionary, character: CharacterInstance) -> RefCounted:
	var price := offer_price(offer)
	if price <= 0 or campaign.gold < price:
		return null
	var kind := String(offer.get("kind", ""))
	var tid := String(offer.get("template_id", ""))
	if kind == "item":
		if ItemsCatalog.get_item(tid).is_empty():
			return null
		campaign.gold -= price
		var item := ItemInstance.new()
		item.id = "item_" + tid + "_" + str(campaign.characters.size()) + "_" + str(campaign.gold)
		item.template_id = tid
		item.item_level = 1
		item.mod_slots = []
		if character != null:
			character.items.append(item)
		_remove_offer(campaign, offer)
		return item
	elif kind == "passive":
		if PassivesCatalog.get_passive(tid).is_empty():
			return null
		campaign.gold -= price
		var p := PassiveInstance.new()
		p.id = "passive_" + tid
		p.template_id = tid
		p.global_level = 1
		p.uses_count = 0
		p.mod_slots = []
		if character != null:
			character.passives.append(p)
		_remove_offer(campaign, offer)
		return p
	elif kind == "skill":
		# Скилл в MVP не поддержан отдельной моделью — покупка не spawn'ит объект.
		return null
	return null


static func _remove_offer(campaign: CampaignState, offer: Dictionary) -> void:
	for i in range(campaign.shop_offers.size()):
		if campaign.shop_offers[i].get("kind", "") == offer.get("kind", "") \
			and campaign.shop_offers[i].get("template_id", "") == offer.get("template_id", ""):
			campaign.shop_offers.remove_at(i)
			return


static func _skill_pool() -> Array[String]:
	# Пул скиллов (карт) — берём карточные шаблоны, если есть; иначе пул карт каталога.
	var out: Array[String] = []
	for c in ContentDB.all_card_templates():
		var id := String(c.get("id", ""))
		if id != "" and id != "strike":
			out.append(id)
	return out


static func _passive_pool() -> Array[String]:
	var out: Array[String] = []
	for p in PassivesCatalog.offer_pool():
		out.append(String(p.get("id", "")))
	return out


## Цена продажи предмета (50% от shop_price, канон sellPrice = floor(price*0.5)).
static func sell_price_for_item(item: ItemInstance) -> int:
	if item == null:
		return 0
	var t := item.template()
	var price := int(t.get("shop_price", 0))
	return int(floor(float(price) * 0.5))


## Продать предмет из инвентаря персонажа: снять с экипировки, убрать из items,
## начислить 50% цены. Возвращает полученное золото (0 при ошибке).
static func sell_item(campaign: CampaignState, character: CharacterInstance, item: ItemInstance) -> int:
	if campaign == null or character == null or item == null:
		return 0
	if not character.items.has(item):
		return 0
	# Снять, если надет.
	for slot in character.equipment.keys():
		if String(character.equipment[slot]) == item.id:
			character.equipment[slot] = ""
	var gold := sell_price_for_item(item)
	character.items.erase(item)
	campaign.gold += gold
	return gold
