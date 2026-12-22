class_name CombatGrid
extends RefCounted
## Сетка боя: манхэттен, ортогональные соседи, границы, стены, LoS.
## Портировано 1-в-1 с gen-sp: battle/grid.ts + battle/lineOfSight.ts.
## Чистые статические функции — без состояния и без ссылок на сцену.

## Смещения только по 4 ортогональным направлениям (N/E/S/W).
const ORTHO_DELTAS: Array[Vector2i] = [
	Vector2i(0, -1),  # N
	Vector2i(1, 0),   # E
	Vector2i(0, 1),   # S
	Vector2i(-1, 0),  # W
]


static func cell_key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]


static func manhattan(ax: int, ay: int, bx: int, by: int) -> int:
	return absi(ax - bx) + absi(ay - by)


static func ortho_neighbors(x: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in ORTHO_DELTAS:
		out.append(Vector2i(x + d.x, y + d.y))
	return out


static func in_bounds(x: int, y: int, width: int, height: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height


static func is_blocked_cell(x: int, y: int, width: int, height: int, walls: Dictionary) -> bool:
	return not in_bounds(x, y, width, height) or walls.has(cell_key(x, y))


## Клетки на отрезке Bresenham (включая начало и конец).
static func bresenham_line(ax: int, ay: int, bx: int, by: int) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	var x := ax
	var y := ay
	var dx := absi(bx - ax)
	var dy := absi(by - ay)
	var sx := 1 if ax < bx else -1
	var sy := 1 if ay < by else -1
	var err := dx - dy
	while true:
		points.append(Vector2i(x, y))
		if x == bx and y == by:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
	return points


## Прямая видимость: стены на клетках между (ax,ay) и (bx,by) блокируют луч.
## Юниты луч не блокируют.
static func has_line_of_sight(ax: int, ay: int, bx: int, by: int, walls: Dictionary) -> bool:
	var line := bresenham_line(ax, ay, bx, by)
	for i in range(1, line.size() - 1):
		var p := line[i]
		if walls.has(cell_key(p.x, p.y)):
			return false
	return true
