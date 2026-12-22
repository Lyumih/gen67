class_name CarrierTags
extends RefCounted
## Вывод carrier-тегов носителя. Портировано с gen-sp/mods/carrierTags.ts (упрощённо).
## Для Среза 2: карта-скилл по «kind» (melee/ranged/aoe/heal) либо явные теги.
## Реестр допустимых carrier-тегов — единый источник (данные).

const CARRIER_TAG_IDS: Array[String] = [
	"skill", "attack", "melee", "ranged", "aoe", "heal",
	"weapon", "armor", "accessory", "regen", "resurrect", "dot",
	"buff", "debuff", "passive", "stat_flat", "stat_pct", "proc",
	"on_move", "on_damaged", "on_regen_tick", "heal_proc",
	"counter_proc", "reflect", "lifesteal", "range_passive",
]


## Явные теги шаблона (если есть) — только carrier-теги, уникально.
static func explicit_carrier_tags(tags: Array) -> Array[String]:
	var out: Array[String] = []
	if tags.is_empty():
		return out
	var seen := {}
	for t in tags:
		var ts := String(t)
		if ts in CARRIER_TAG_IDS and not seen.has(ts):
			seen[ts] = true
			out.append(ts)
	return out


## Теги карты-умения по её «kind». Упрощённая версия resolveCarrierTags.
static func resolve_for_card_kind(kind: String, explicit_tags: Array = []) -> Array[String]:
	if kind == "strike":
		return []
	var from_tags := explicit_carrier_tags(explicit_tags)
	if not from_tags.is_empty():
		if not ("skill" in from_tags):
			from_tags.insert(0, "skill")
		return from_tags
	var tags: Array[String] = ["skill"]
	if kind == "heal":
		tags.append("heal")
		return tags
	if kind == "ranged" or kind == "aoe":
		tags.append("ranged")
	if kind == "aoe":
		tags.append("aoe")
	tags.append("attack")
	if kind == "melee":
		tags.append("melee")
	return tags
