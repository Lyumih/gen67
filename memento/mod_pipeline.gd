class_name ModPipeline
extends RefCounted
## Пайплайн модов в бою: суммирование оп'ов по kind и применение к базовым значениям.
## Портировано с gen-sp/mods/modPipeline.ts (подмножество, нужное Срезу 2).
## Чистые функции: не мутируют state, детерминированы.

## Собрать все op'ы из заполненных слотов: Array[{op, lm, template_id, label}].
static func collect_filled_ops(mod_slots: Array[ModSlotState]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot in mod_slots:
		if slot == null or not slot.is_filled:
			continue
		var tmpl := ModCatalogLookup.get_template(slot.template_id)
		if tmpl.is_empty():
			continue
		var ops: Array = tmpl.get("ops", [])
		for op in ops:
			out.append({
				"op": op,
				"lm": slot.lm,
				"template_id": String(tmpl.get("id", "")),
				"label": String(tmpl.get("label", "")),
			})
	return out


## Сумма масштабированных base по ops заданного kind (только op'ы с base+scaleMode).
static func sum_ops_by_kind(mod_slots: Array[ModSlotState], kind: String) -> float:
	var total := 0.0
	for entry in collect_filled_ops(mod_slots):
		var op: Dictionary = entry["op"]
		if String(op.get("kind", "")) != kind:
			continue
		if op.has("base") and op.has("scaleMode"):
			var lm := int(entry["lm"])
			total += MementoScaling.scale_mod_value(float(op["base"]), lm, String(op["scaleMode"]))
	return total


static func apply_damage_mods(base_damage: float, mod_slots: Array[ModSlotState]) -> int:
	var mult := sum_ops_by_kind(mod_slots, "damage_mult")
	return int(round(base_damage * (1.0 + mult)))


static func apply_heal_mods(base_heal: float, mod_slots: Array[ModSlotState]) -> int:
	var mult := sum_ops_by_kind(mod_slots, "heal_mult")
	return int(round(base_heal * (1.0 + mult)))


static func apply_range_mods(base_range: int, mod_slots: Array[ModSlotState]) -> int:
	return base_range + int(round(sum_ops_by_kind(mod_slots, "range_add")))


static func apply_cooldown_mods(base_cd: int, mod_slots: Array[ModSlotState]) -> int:
	var delta := sum_ops_by_kind(mod_slots, "cooldown_add")
	return maxi(0, base_cd + int(round(delta)))


static func apply_aoe_size_mods(base_size: int, mod_slots: Array[ModSlotState]) -> int:
	return base_size + int(round(sum_ops_by_kind(mod_slots, "aoe_size_add")))


static func apply_mana_cost_mods(base_cost: int, mod_slots: Array[ModSlotState]) -> int:
	var mult := sum_ops_by_kind(mod_slots, "mana_cost_mult")
	return maxi(0, int(ceil(float(base_cost) * (1.0 + mult))))


static func apply_aoe_center_damage_mods(base_damage: float, is_center: bool, mod_slots: Array[ModSlotState]) -> int:
	if not is_center:
		return int(round(base_damage))
	var mult := sum_ops_by_kind(mod_slots, "aoe_center_damage_mult")
	return int(round(base_damage * (1.0 + mult)))


static func compute_self_heal_on_use(mod_slots: Array[ModSlotState]) -> int:
	var total := 0
	for entry in collect_filled_ops(mod_slots):
		var op: Dictionary = entry["op"]
		if String(op.get("kind", "")) != "self_heal_on_use":
			continue
		var lm := int(entry["lm"])
		total += int(round(MementoScaling.scale_mod_value(float(op["base"]), lm, String(op.get("scaleMode", "percent")))))
	return total


static func compute_lifesteal_heal(damage_dealt: int, mod_slots: Array[ModSlotState]) -> int:
	var pct := sum_ops_by_kind(mod_slots, "lifesteal_pct")
	if pct <= 0.0 or damage_dealt <= 0:
		return 0
	return int(round(float(damage_dealt) * pct))


static func compute_reflect_damage(mod_slots: Array[ModSlotState]) -> int:
	var total := 0
	for entry in collect_filled_ops(mod_slots):
		var op: Dictionary = entry["op"]
		if String(op.get("kind", "")) != "reflect_on_hit":
			continue
		var lm := int(entry["lm"])
		total += int(round(MementoScaling.scale_mod_value(float(op["base"]), lm, String(op.get("scaleMode", "percent")))))
	return total


static func compute_self_heal_on_damaged(mod_slots: Array[ModSlotState]) -> int:
	var total := 0
	for entry in collect_filled_ops(mod_slots):
		var op: Dictionary = entry["op"]
		if String(op.get("kind", "")) != "self_heal_on_damaged":
			continue
		var lm := int(entry["lm"])
		total += int(round(MementoScaling.scale_mod_value(float(op["base"]), lm, String(op.get("scaleMode", "percent")))))
	return total


## Суммарные пассивные бонусы модов (hp/defense/initiative) по всем слотам.
## Возвращает {health, defense, initiative}.
static func aggregate_passive_mod_bonuses(mod_slots: Array[ModSlotState]) -> Dictionary:
	return {
		"health": int(round(sum_ops_by_kind(mod_slots, "carrier_hp_add"))),
		"defense": int(round(sum_ops_by_kind(mod_slots, "defense_add"))),
		"initiative": int(round(sum_ops_by_kind(mod_slots, "initiative_add"))),
	}


## Проки extra_hit: независимый бросок RNG (1..100) на каждый proc-мод (в порядке слотов).
## rng — объект с методом next_1_to_100() (Rng). Возвращает массив {template_id, label, extra_hits}.
static func roll_proc_extra_hits(mod_slots: Array[ModSlotState], rng: Rng) -> Array:
	var results: Array = []
	for entry in collect_filled_ops(mod_slots):
		var op: Dictionary = entry["op"]
		if String(op.get("kind", "")) != "proc_extra_hit":
			continue
		var roll := rng.next_1_to_100()
		var threshold := float(op.get("baseChance", 0.0)) * 100.0
		if float(roll) <= threshold:
			results.append({
				"template_id": String(entry["template_id"]),
				"label": String(entry["label"]),
				"extra_hits": int(op.get("hits", 0)),
			})
	return results
