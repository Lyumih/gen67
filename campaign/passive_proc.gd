class_name PassiveProc
extends RefCounted
## Триггерные пассивки в бою (Срез 11). Канон gen-sp:
##   passiveTemplates.levelTrigger: 'on_strike' | 'on_damaged' | 'passive'
##   passiveStatBonuses (stat_flat / stat_pct) — постоянные, а триггерные
##   применяются по событию (procChance — вероятность срабатывания).
## Здесь: выбор пассивок по триггеру и расчёт разового бонуса.

## Пассивки персонажа, экипированные и имеющие заданный триггер.
static func equipped_with_trigger(
	passives: Array[PassiveInstance],
	passive_equip: Array[String],
	trigger: String
) -> Array[PassiveInstance]:
	var out: Array[PassiveInstance] = []
	for pid in passive_equip:
		if pid == "":
			continue
		for p in passives:
			if p.id != pid:
				continue
			var tmpl := p.template()
			if tmpl.is_empty():
				continue
			if String(tmpl.get("level_trigger", "")) == trigger:
				out.append(p)
			break
	return out


## Бросок срабатывания триггерных пассивок: для каждой — RNG 1..100 против
## proc_chance (0..100). Возвращает Array[PassiveInstance], сработавшие.
static func roll_triggered(
	passives: Array[PassiveInstance],
	passive_equip: Array[String],
	trigger: String,
	rng: Rng
) -> Array[PassiveInstance]:
	var out: Array[PassiveInstance] = []
	for p in equipped_with_trigger(passives, passive_equip, trigger):
		var tmpl := p.template()
		var chance := float(tmpl.get("proc_chance", 100.0))
		if chance <= 0.0:
			continue
		var roll := float(rng.next_1_to_100())
		if roll <= chance:
			out.append(p)
	return out


## Бонус разового эффекта от сработавшей пассивки (по шаблону):
## stat_flat -> base_flat (с учётом тира), stat_pct -> round(baseStat*base_pct/100*tier).
static func effect_bonus(passive: PassiveInstance, base_stats: Dictionary) -> Dictionary:
	var tmpl := passive.template()
	if tmpl.is_empty():
		return {}
	var kind := String(tmpl.get("effect_kind", ""))
	var stat_id := String(tmpl.get("stat_id", ""))
	if stat_id == "":
		return {}
	if kind == "stat_flat":
		return {stat_id: StatsEffective.compute_passive_flat_bonus(int(tmpl.get("base_flat", 0)), passive.global_level)}
	if kind == "stat_pct":
		var base_val := int(base_stats.get(stat_id, 0))
		return {stat_id: StatsEffective.compute_passive_pct_bonus(base_val, float(tmpl.get("base_pct", 0.0)), passive.global_level)}
	return {}
