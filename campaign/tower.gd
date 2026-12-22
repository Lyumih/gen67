class_name Tower
extends RefCounted
## Башня (режим «бесконечная башня»). Канон gen-sp/types.ts TowerProgress:
##   { currentFloor, bestFloor, runSeed, floorsFirstCleared }
## Чистые функции-помощники + сериализация.

var current_floor: int = 1
var best_floor: int = 0
var run_seed: int = 0
## Первые прохождения этажей (для награды за первое прохождение).
var floors_first_cleared: Array[int] = []


func to_dict() -> Dictionary:
	return {
		"current_floor": current_floor,
		"best_floor": best_floor,
		"run_seed": run_seed,
		"floors_first_cleared": floors_first_cleared.duplicate(),
	}


static func from_dict(d: Dictionary) -> Tower:
	var t := Tower.new()
	t.current_floor = int(d.get("current_floor", 1))
	t.best_floor = int(d.get("best_floor", 0))
	t.run_seed = int(d.get("run_seed", 0))
	t.floors_first_cleared = []
	for f in d.get("floors_first_cleared", []):
		t.floors_first_cleared.append(int(f))
	return t


## Этаж пройден: переходим на следующий, обновляем рекорд и список первых прохождений.
## Возвращает true, если этаж пройден впервые.
func mark_floor_cleared() -> bool:
	var first_time := not floors_first_cleared.has(current_floor)
	if first_time:
		floors_first_cleared.append(current_floor)
	if current_floor > best_floor:
		best_floor = current_floor
	current_floor += 1
	return first_time


## Сбросить башню: новый seed, этаж 1, рекорд и первые прохождения сохраняются.
func reset(new_seed: int) -> void:
	current_floor = 1
	run_seed = new_seed


## Поражение: остаёмся на том же этаже (RETRY_CURRENT_BATTLE).
func retry_floor() -> void:
	# current_floor не меняется — просто позволяем переиграть.
	pass
