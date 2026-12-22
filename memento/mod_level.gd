class_name ModLevel
extends RefCounted
## Рост уровня мода Lm. В MVP — за победы (за каждого побеждённого врага,
## см. docs/06_progression.md). Правило успеха то же, что и для L
## (MementoRoll.roll_card_level_up), но очередь/события отдельные.


## Попытка роста Lm по броску r (1..100). Мутирует slot.lm при успехе.
## Возвращает leveled_up.
static func roll_lm_level_up(slot: ModSlotState, r: int) -> bool:
	if slot == null or not slot.is_filled:
		return false
	var leveled_up := MementoRoll.roll_card_level_up(slot.lm, r)
	if leveled_up:
		slot.lm += 1
	return leveled_up


## Попытка роста Lm по RNG (детерминированный). Возвращает leveled_up.
static func roll_lm_level_up_rng(slot: ModSlotState, rng: Rng) -> bool:
	return roll_lm_level_up(slot, rng.next_1_to_100())


## Прогон броска Lm по всем заполненным слотам носителя (за победу).
## Возвращает Dictionary {slot_index: leveled_up}. Мутирует слоты.
static func roll_all_lm_on_victory(slots: Array[ModSlotState], rng: Rng) -> Dictionary:
	var result := {}
	for i in range(slots.size()):
		var s := slots[i]
		if s != null and s.is_filled:
			result[i] = roll_lm_level_up_rng(s, rng)
	return result
