# 04. Бой (тактический, на сетке)

Основа — бой из `gen-sp` (`src/game/battle/**`, `types.ts`: `BattleState`,
`BattleAction`, `Unit`, `BattlePlayerCard`, `BattleLogEntry`). Цель — портировать
механику 1-в-1, но с **Godot-идиоматикой**.

## Модель боя

- **Сетка** квадратная, `width × height`; стены — множество ключей клеток (`"x,y"`).
- **4 ортогональных направления** движения.
- **Раунды** с порядком ходов по **инициативе** (`turnOrder`, `currentTurnIndex`,
  `roundNumber`; порядок пересобирается в начале раунда).
- **Фазы**: `ongoing` / `victory` / `defeat`.
- **Юнит** (`Unit`): `id`, `side` (`player`/`enemy`), `x, y`, `hp`, `maxHp`,
  `mana?`, `maxMana?`, `unitLevel`, `initiativeBase?` (эффективная
  инициатива на спавне), `baseStats?`, `statusEffects?`.
- **Карты игрока** (`BattlePlayerCard = CardInstance + cooldownRemaining`) —
  в бой грузятся из билда/лоудаута героя; `playerCardsByUnitId`.
- **Карты врагов** (`enemyCardsByUnitId`) — из архетипа.

## Действия (`BattleAction`)

`move`, `attack` (melee), `attack` (ranged, `maxRange`), `aoe_strike` (центр + размер),
`heal`, `card_attack` (карта + цель), `end_turn`.

## Подсистемы (из `gen-sp/battle`)

| Подсистема | Зачем |
|-----------|-------|
| `grid.ts` | клетки, соседство, ключи |
| `initiative.ts` | порядок ходов |
| `lineOfSight.ts` | видимость для дальнего боя/атак |
| `combat.ts` | базовая формула урона |
| `enemyCombat.ts` / `enemyCards.ts` / `enemySkillResolve.ts` | действия врагов |
| `enemySpawn.ts` | спавн врагов по сценарию/миру |
| `enemyResists.ts` / `elementalResist.ts` | стихийные резисты |
| `cardCooldown.ts` | перезарядки карт |
| `mana.ts` | мана-ресурс |
| `heroRangedCooldown.ts` | перезарядка базового выстрела |
| `bossMechanics.ts` | механики боссов |
| `unitStatus.*` | статус-эффекты (DoT, regen, баффы) |
| `battleLog.ts` | лог боя (только отображение) |

## Статы юнита в бою (из `balance.ts`)

```
stat = round(baseStat × (1 + α·unitLevel + β·worldPower))
```

`α = β = 0.01` (1% за уровень/единицу worldPower) — единый источник правды баланса.
См. [05_characters_stats.md](05_characters_stats.md) — формула `computeUnitStat`.

## Что нужно решить при портировании (Godot)

- **Не тащить reducer-стиль**: в Godot бой — это узел/менеджер боя + данные состояния.
  Логика — в чистых функциях (по возможности с `class_name`-хелперами и тестами),
  состояние — в данных, отображение — отдельно.
- **Детерминизм**: RNG инжектируется; никаких `randf()` без провайдера. Это нужно
  для мультиплеера, ИИ и тестов.
- **Типизация**: `Resource`-классы для данных (`CardInstance`, `ModSlotState`, …)
  либо сериализуемые структуры. См. [08_architecture.md](08_architecture.md).
- **Лог боя** — отдельный поток событий, не влияет на геймплей.

## Открытые вопросы по бою

- Размер отряда в MVP (см. ответы: массивы сразу, но сколько героев на поле?).
- Сетка: размеры, спавн, препятствия — из данных сценария.
- Как в Godot представить клетку/сетку (TileMapLayer? своя структура?).
