class_name ContentDB
extends RefCounted
## Единая точка входа к каталогу контента (см. ADR-006).
## Обращается к статическим таблицам data-скриптов. Без AutoLoad, без состояния.

static func get_hero(id: String) -> Dictionary:
	return UnitsCatalog.get_hero(id)


static func get_enemy(id: String) -> Dictionary:
	return UnitsCatalog.get_enemy(id)


static func all_heroes() -> Array[Dictionary]:
	return UnitsCatalog.all_heroes()


static func all_enemies() -> Array[Dictionary]:
	return UnitsCatalog.ENEMIES


static func all_bosses() -> Array[Dictionary]:
	return UnitsCatalog.BOSSES


static func get_scenario(id: String) -> Dictionary:
	return Scenarios.get_scenario(id)


static func all_scenarios() -> Array[Dictionary]:
	return Scenarios.all_scenarios()


static func get_mod(id: String) -> Dictionary:
	return ModsCatalog.get_mod_template(id)


static func mod_offer_pool() -> Array[Dictionary]:
	return ModsCatalog.offer_pool()


## Шаблоны карт (скиллов). В проекте пока нет каталога карт-шаблонов —
## возвращаем пул из ModsCatalog/карт, если он появится (см. Срез «карты»).
static func all_card_templates() -> Array[Dictionary]:
	return []


static func all_items() -> Array[Dictionary]:
	return ItemsCatalog.all_items()


static func get_item(id: String) -> Dictionary:
	return ItemsCatalog.get_item(id)


static func get_passive(id: String) -> Dictionary:
	return PassivesCatalog.get_passive(id)


static func all_passives() -> Array[Dictionary]:
	return PassivesCatalog.all_passives()
