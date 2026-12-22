# 05. Персонажи и статы

Канон — `gen-sp`: `docs/superpowers/specs/2026-06-22-character-base-stats-design.md`,
`src/game/config/baseStats.ts`, `src/game/stats/**`.

## 9 базовых характеристик (MVP)

| id | RU | min | max | Влияние (MVP → цель) |
|----|-----|-----|-----|----------------------|
| `health` | Здоровье | 1 | 30 | max HP в бою |
| `defense` | Защита | 0 | 5 | снижение входящего урона (фаза 2) |
| `attack` | Атака | 0 | 5 | бонус к урону карт/базовой атаке (фаза 2) |
| `magicPower` | Сила магии | 0 | 5 | бонус к магическому урону (фаза 2) |
| `mana` | Мана | 0 | 30 | ресурс карт (фаза 2) |
| `healPower` | Сила исцеления | 0 | 5 | бонус к лечению (фаза 2) |
| `speed` | Скорость | 1 | 3 | шагов за ход (фаза 2) |
| `initiative` | Инициатива | 0 | 10 | порядок хода каждый раунд |
| `critChance` | Шанс крита | 0 | 20 | % крит. удара (фаза 2) |

Границы — в `src/game/config/baseStats.ts` (единый конфиг). Новые статы добавляются
записью в конфиг + registry; rating и UI итерируют по реестру.

**Будущие статы (hooks):** `evasion`, `magicResist`, `regen`, `luck`.

## Roll при генерации кандидата таверны

```
rollUpperBound(configMax, affinity):
  primary   → round(configMax * 1.5)
  secondary → round(configMax * 1.25)
  normal    → configMax
rollStat(min, upper) = min + floor(rng() * (upper - min + 1))
```

Нет пост-множителей после броска. Значение может превышать configMax
(удачный roll выделяет кандидата). После найма статы **фиксируются**.

## 8 классов и affinities

| id | label | hirePrice | primary (+50%) | secondary (+25%) |
|----|-------|-----------|-----------------|-------------------|
| `warrior` | Воин | 25 | health, defense | attack |
| `mage` | Маг | 35 | mana, magicPower | critChance |
| `ranger` | Лучник | 30 | initiative, speed | attack |
| `healer` | Лекарь | 32 | mana, healPower | defense |
| `rogue` | Разбойник | 28 | critChance, speed | initiative |
| `paladin` | Паладин | 38 | defense, healPower | health |
| `warlock` | Колдун | 34 | magicPower, critChance | mana |
| `berserker` | Берсерк | 30 | attack, health | critChance |

`initiativeBase` у класса удалён — инициатива только из roll + экипировка.
`hirePrice` — открытый параметр баланса.

## Rating (оценка базовых статов)

```
statQuality(value, configMax) = configMax <= 0 ? (value <= 0 ? 1 : 0) : value / configMax
computeBaseStatRating(baseStats) = mean(statQuality) over BASE_STAT_IDS
```

Без clamp (возможно >1.5 при extended roll). UI: `★0.78` или `78%`.
Только base stats (без экипировки и unitLevel/worldPower).

## Effective stats (бой и preview)

```
effective = computeUnitStat({baseStat, unitLevel, worldPower}) + gearBonus(id)
```

- `health → maxHp`, `initiative → snapshot в Unit` на спавне.
- `scenario.heroBaseHpStat` для героев **не используется**.
- Сложность сценария — через врагов и `worldPower`.

## Модель данных (из `gen-sp/types.ts`, к портированию)

- `BaseStats = Record<StatId, number>`
- `Character`: `id, name, classId, unitLevel, baseStats, baseStatRating,
  specializationId, equipment, items, cards, passives, passiveEquip,
  battleLoadout, iconEmoji, iconAccent, iconSkinTone`
- `TavernCandidate`: `candidateId, classId, price, previewGear, baseStats, baseStatRating`
- `Unit`: `baseStatsSnapshot`, effective initiative
- `EnemyTemplate` / `BattleScenarioEnemy`: `baseStats`, `classId?`

## Визуал (MVP)

В `gen-sp` использовались emoji для статов и икон. В Godot на MVP допустимы
SVG-заглушки/иконки; имена ассетов — осмысленные (`stat_health.svg` и т.п.).
Стиль к единому виду приводим после MVP.

## Открытые вопросы

- Класс-relative rating? (вне scope MVP)
- Weighted rating (primary ×1.5)? (вне scope MVP)
- Отображение rating: `0.78` vs `78%` (рекомендация: 78% игроку).
