class_name CombatTypes
extends RefCounted
## Общие константы и перечисления боевой логики.
## Портировано с gen-sp/battle/combat.ts (числа — 1-в-1).

## Урон базовой рукопашной атаки героя.
const HERO_BASIC_MELEE_DAMAGE: int = 5
## Урон базовой дальней атаки героя.
const HERO_BASIC_RANGED_DAMAGE: int = 4
## Макс. дистанция дальней атаки героя (манхэттен).
const HERO_BASIC_RANGED_MAX_RANGE: int = 6
## Кулдаун дальней атаки героя в ходах (канон gen-sp/combat.ts).
const HERO_BASIC_RANGED_COOLDOWN_TURNS: int = 1
## Ортогональных шагов за одно действие «ход» (BFS по свободным клеткам).
const HERO_MOVE_RANGE: int = 3
## Инициатива по умолчанию.
const DEFAULT_INITIATIVE: int = 10

enum BattlePhase {ONGOING, VICTORY, DEFEAT}
enum Side {PLAYER, ENEMY}


static func side_to_string(side: int) -> String:
	return "player" if side == Side.PLAYER else "enemy"


static func side_from_string(s: String) -> int:
	return Side.PLAYER if s == "player" else Side.ENEMY
