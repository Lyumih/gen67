class_name ModOffers
extends RefCounted
## Офферы модов: фильтрация по совместимости + генерация из пула.
## Портировано с gen-sp/memento/modOffers.ts.


## Фильтр пула модов, совместимых с carrier-тегами носителя и не занятых слотами.
## pool — Array[Dictionary] (шаблоны ModTemplate); carrier_tags — Array[String];
## occupied_template_ids — Array[String] (уже выбранные моды в других слотах).
static func filter_mods_for_carrier(
	pool: Array[Dictionary],
	carrier_tags: Array[String],
	occupied_template_ids: Array[String]
) -> Array[Dictionary]:
	var tag_set := {}
	for t in carrier_tags:
		tag_set[t] = true
	var occupied := {}
	for id in occupied_template_ids:
		occupied[id] = true
	var out: Array[Dictionary] = []
	for mod in pool:
		if mod.get("enabled", true) == false:
			continue
		var requires: Array = mod.get("requires", [])
		var ok_req := true
		for tag in requires:
			if not tag_set.has(String(tag)):
				ok_req = false
				break
		if not ok_req:
			continue
		var excludes: Array = mod.get("excludes", [])
		var bad_ex := false
		for tag in excludes:
			if tag_set.has(String(tag)):
				bad_ex = true
				break
		if bad_ex:
			continue
		if occupied.has(String(mod.get("id", ""))):
			continue
		out.append(mod)
	return out


## Генерация оффера (id'ы) из пула с детерминированным RNG по seed.
## Возвращает ModOffer. Повтор id в оффере допустим (как в gen-sp).
static func generate_offer(
	pool: Array[Dictionary],
	carrier_tags: Array[String],
	occupied_template_ids: Array[String],
	_slot_index: int,
	seed_value: int,
	offer_count: int = 3
) -> ModOffer:
	var eligible := filter_mods_for_carrier(pool, carrier_tags, occupied_template_ids)
	var offer := ModOffer.new()
	offer.roll_seed = seed_value
	if eligible.is_empty():
		return offer
	var rng := Rng.new(seed_value)
	var count := 4 if offer_count == 4 else 3
	for i in range(count):
		var idx := rng.next_int(eligible.size())
		offer.mod_ids.append(String(eligible[idx].get("id", "")))
	return offer
