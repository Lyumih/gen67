# 06. Прогрессия и мета

Канон — `gen-sp` (`types.ts`: `CampaignState`, `Expedition`, `TowerProgress`,
`Character`, `TavernCandidate`; модули `campaign`, `tavern`, `shop`, `expedition`,
`tower`, `passives`, `milestones`, `codex`, `onboarding`, `persistence`).

## Кампания (`CampaignState`)

Ключевые поля (из `gen-sp`):

| Поле | Смысл |
|------|-------|
| `scenarioIndex` | Индекс текущего сценария в цепочке |
| `worldPower` | Сила мира (растёт на смерти врага) |
| `gold` | Ресурс |
| `phase` | `hub` / `battle` / `victory` / `defeat` / `inter_battle` |
| `battle` | Активный бой (`BattleState` \| null) |
| `battleAttemptId` | Счётчик попыток (защита от дюпа наград на retry) |
| `battleAttemptSnapshot` | Снимок меты на начало попытки (retry откатывает сюда) |
| `characters` | Список героев |
| `squad` | Слоты отряда в хабе (`string \| null`) |
| `expedition` | Активная экспедиция |
| `tower` | Прогресс «Бесконечной башни» |
| `tavernCandidates` | Кандидаты таверны |
| `chest` | Сундук (items, unboundCards, unboundPassives) |
| `shopOffers` / `shopRefreshSeed` | Магазин и seed обновления |
| `pendingHubNotice` | Отложенное уведомление хаба |
| `onboarding` | Состояние онбординга |
| `completedMilestones` | Выполненные милстоуны |
| `codexDiscovered` / `codexSeenEntryIds` | Кодекс |

## worldPower — «враги сильнее с каждой смертью»

- На смерти **врага** в `worldPower` добавляется приращение по шансу/формуле
  (в `gen-sp` — по правилам контента).
- Следующие бои используют `worldPower` в расчёте базовых статов врагов
  (`computeUnitStat`, [05_characters_stats.md](05_characters_stats.md)).
- Смерть **союзника** в MVP **не** обязана увеличивать worldPower (опционально — фаза 2).

## Смерть и уровни сущностей

- Союзник при смерти в бою → один бросок по таблице «рост уровня сущности» для
  этого персонажа.
- Враг при смерти → `worldPower += приращение` (не уровень конкретного трупа).
- Мета-прогресс переживает забег; при retry — **повтор текущего боя** с тем же
  мета-прогрессом, без дюпа наград.

## Поражение / retry

- Экран «поражение», сохранение рана **не стирается**.
- Рекомендация: **retry текущего боя** (снимок `battleAttemptSnapshot`),
  а не откат к началу цепочки.
- Повторное прохождение сценариев после финала: можно запускать **любой** сценарий,
  награды как обычно, но `scenarioIndex` не растёт (см. `scenarioSlotIndex` в снимке).

## Таверна

- `TavernCandidate`: класс, цена, `previewGear`, `baseStats`, `baseStatRating`.
- Генерация кандидатов при refresh (roll статов с affinities, [05_characters_stats.md](05_characters_stats.md)).
- Наём → персонаж в `characters`.

## Магазин / сундук

- `ShopOffer`: `kind` (`item` / `skill` / `passive`) + `templateId`.
- `CampaignChest`: `items`, `unboundCards`, `unboundPassives` (карты/пассивки
  ещё не привязаны к персонажу — «необвязанные»).

## Пассивные навыки

- `PassiveInstance`: `templateId`, `global_level`, `uses_count`, `modSlots`.
- Экипируются персонажем: `passiveEquip` (массив слотов, 5 в `gen-sp`).
- Пассивка — **носитель**, у неё те же слоты модов, что у карты/предмета.
- **Отдельно** в будущем — **древо пассивных навыков** (граф узлов/связей/очков).
  См. [02_core_concepts.md](02_core_concepts.md), [10_open_questions.md](10_open_questions.md).

## Экспедиции и «Бесконечная башня»

- `Expedition`: цепочка сценариев, seed генерации, `partySize`, снимок отряда,
  `battleIndex`/`battleCount`, `shopLocked`, `interBattleReviveAllDowned`.
- `TowerProgress`: `currentFloor`, `bestFloor`, `runSeed`, `floorsFirstCleared`.
- Это **режимы** боя (см. [09_roadmap.md](09_roadmap.md)): разные контейнеры над боем.

## Специализации / милстоуны / кодекс / онбординг

- `specialization` — «класс Memento» (подкрутка параметров Memento, [03_memento_mori.md](03_memento_mori.md)).
- `milestones` — вехи достижений (пример — открытие слотов мода на `L`).
- `codex` — коллекция обнаруженных сущностей (отображение).
- `onboarding` — пошаговый ввод в игру.

## Сохранение

- В `gen-sp` — `localStorage`, `SAVE_VERSION` в `src/game/persistence/schema.ts`,
  огромный `migrate.ts`. В Godot — **свой формат** (см. [08_architecture.md](08_architecture.md)),
  но принцип **версионирование схемы + миграции** сохраняем.
- Состояние — **сериализуемый снимок** данных; UI-состояние отдельно.
