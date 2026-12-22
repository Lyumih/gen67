class_name MementoRoll
extends RefCounted
## Бросок уровня карты L за использование. Портировано с gen-sp/memento/rollCardLevelUp.ts.
## Норматив — docs/03_memento_mori.md §1.
## КАНОН при L > 100: r == 100 (документ/вики). В коде gen-sp было r === 1 —
## расхождение зафиксировано; при 100% каноне принимаем r == 100 («жёсткие 1%»).
## Правка в одну строку, если решим «по коду» (r == 1).


## При текущем уровне current_level и броске r ∈ [1..100] — растёт ли уровень.
static func roll_card_level_up(current_level: int, r: int) -> bool:
	if current_level > 100:
		return r == 100
	return r == 100 or r >= current_level


## Вероятность успеха (для тестов/баланса): P(L) = (101-L)/100 при 1..100; 1/100 при >100.
static func success_probability(current_level: int) -> float:
	if current_level > 100:
		return 0.01
	return float(101 - current_level) / 100.0


## Ожидаемое число попыток E1(L) = 1 / P(L).
static func expected_attempts(current_level: int) -> float:
	return 1.0 / success_probability(current_level)
