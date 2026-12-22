class_name Rng
extends RefCounted
## Детерминированный ЛКГ-генератор (как seededRng в gen-sp/tavern/generateCandidates.ts).
## s = (s * 1664525 + 1013904223) & 0xFFFFFFFF; return s / 2^32.
## Инжектируется в логику — для тестов и мультиплеера (детерминизм).

var _state: int = 0


func _init(seed_value: int = 0) -> void:
	_state = seed_value & 0xFFFFFFFF


## Следующее равномерное значение в [0, 1).
func next_float() -> float:
	_state = (_state * 1664525 + 1013904223) & 0xFFFFFFFF
	return float(_state) / 4294967296.0


## Целое в [1, 100] (для броска Memento). Как randomInt1to100.
func next_1_to_100() -> int:
	return int(floor(next_float() * 100.0)) + 1


## Целое в [0, n) (индекс выбора из массива).
func next_int(max_exclusive: int) -> int:
	if max_exclusive <= 0:
		return 0
	return int(floor(next_float() * float(max_exclusive)))
