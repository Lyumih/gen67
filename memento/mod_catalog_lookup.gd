class_name ModCatalogLookup
extends RefCounted
## Вспомогательный доступ к каталогу модов (делегирует в data/mods_catalog.gd).
## Отдельный класс-фасад, чтобы модули memento не зависели от имени data-класса.


static func get_template(id: String) -> Dictionary:
	return ModsCatalog.get_mod_template(id)


static func offer_pool() -> Array[Dictionary]:
	return ModsCatalog.offer_pool()
