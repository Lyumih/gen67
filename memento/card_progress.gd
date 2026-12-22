class_name CardProgress
extends RefCounted
## Прогресс карты-носителя за использование. Портировано с gen-sp/memento/cardProgress.ts.
## applyCardUse: uses_count += 1, затем бросок L (1..100). Успех -> global_level += 1.
## Возвращает Dictionary {card: CardInstance, leveled_up: bool}:
## мутирует переданный CardInstance (как объект), возвращает тот же объект + флаг.


## Одно использование карты: инкремент uses_count, бросок L.
## rng — объект Rng (метод next_1_to_100()). Возвращает leveled_up (bool).
## Мутирует card.uses_count и card.global_level.
static func apply_card_use(card: CardInstance, rng: Rng) -> bool:
	card.uses_count += 1
	var roll := rng.next_1_to_100()
	var leveled_up := MementoRoll.roll_card_level_up(card.global_level, roll)
	if leveled_up:
		card.global_level += 1
	return leveled_up


## То же, но с явным r (для детерминированных тестов/скриптов).
static func apply_card_use_with_roll(card: CardInstance, roll: int) -> bool:
	card.uses_count += 1
	var leveled_up := MementoRoll.roll_card_level_up(card.global_level, roll)
	if leveled_up:
		card.global_level += 1
	return leveled_up
