# 11. Архитектурные решения (ADR)

Журнал принятых решений. Каждая запись: контекст → решение → следствия.

---

## ADR-001: Модель камней умений — «ядро + модификаторы», мод встроен в слот носителя

**Контекст.** Открытый вопрос №1: камни умений = отдельный предмет-камень с гнёздами
(как PoC `GemData`/`CardBase.insert_gem`) или встроенный мод в слот носителя (как `gen-sp`)?

**Решение.** Принимаем модель **`gen-sp`** как канон: **модификатор встроен в слот носителя**.

- Носитель (умение-карта / предмет / пассивка) — **ядро** с массивом слотов `modSlots`.
- Слоты открываются на вехах уровня `L` (75 + 100·k), в каждом — `ModSlotState`
  со статусом `empty`/`filled` (в заполненном — `templateId` и `lm`).
- Камень умения = **`ModTemplate`** (запись данных) с `ops[]`, `tags`,
  `requires`, `excludes`, `group`, `enabled`. Он **не** является отдельным
  предметом с собственными гнёздами и **не** вставляется в карту — он **выбирается
  в слот** носителя из оффера.
- Оффер: 3–4 случайных мода, отфильтрованных по совместимости (теги носителя).

**Следствия.**

- Слово «камень умения» в UI/тексте = модификатор из каталога модов (данные),
  а не отдельная «предмет-сущность». Прошу зафиксировать терминологию в [02_core_concepts.md](02_core_concepts.md).
- Существующий PoC `memento/gems/gem_data.gd` (id/name/effect_type/effect_value)
  и `CardBase.insert_gem` — **устаревшая форма**; переработать под `ModTemplate`
  - `ModSlotState` + пайплайн `modPipeline`.
- «Камни как отдельный предмет» (вариант b) **не выбран**; если позже понадобится —
  это будет отдельное решение (см. «что могло бы потребовать пересмотра»).

**Что могло бы потребовать пересмотра.** Если игры потребуют «торговлю камнями»,
«камни в сундуках/магазине» как самостоятельные предметы — тогда мод становится
`Resource`-предметом, который можно хранить, но **всё равно вставляется в слот**
носителя. Модель `ModTemplate` (эффект) это позволяет: разница лишь в том, как
игрок получает мод (слот оффера или инвентарь камней). Базовая модель не меняется.

---

## ADR-002: Древо пассивных навыков — отдельная система, старт в срезе 6

**Контекст.** В `gen-sp` «пассивный навык» — это **карточка-носитель** (`PassiveTemplate`,
`PassiveInstance`, экипировка в 5 слотов `passiveEquip`). Древа узлов/связей в `gen-sp` **нет**.
Пользователь описал два разных «пассивных»: пассивные навыки персонажей (карточки) и
отдельное **древо пассивных навыков** (узлы/связи/очки), дающее статы пассивно.

**Решение.** Держим их **раздельно**:

- **Пассивные навыки-карточки** — обычные носиттели (каркас ADR-001), реализуются
  в демо-срезе вместе с `passiveEquip`.
- **Древо пассивных навыков** — **отдельная система** (граф: узлы, связи, очки, разблокировка).
  Заводим для неё **каталог-заготовку данных** (`passive_tree/`) уже сейчас, но
  **реализацию — в вертикальном срезе 6** (см. [09_roadmap.md](09_roadmap.md)).
  В MVP/демо — только данные + пустой экран-заглушка.

**Следствия.**

- Древо не смешивается с `passiveEquip`: это разные подсистемы прогрессии.
- Ноды дерева — данные (`PassiveTreeNode`: `id`, `effects`, `cost`, `requires`/edges),
  эффекты применимы ТОЛЬКО как пассивные бонусы к статам/свойствам (не боевые действия).
- Прототип — «PoE-дерево как в talented» из README `gen`. Дизайн дерева (ветки, стоимость,
  очки) — предмет отдельного дизайн-документа; сейчас — только форма данных.

**Что могло бы потребовать пересмотра.** Если древо окажется по сути «деревом
пассивных мировых (campaign-level) бонусов» — тогда это мета-система, а не система
персонажа; вопрос «персонаж / мета» решать до среза 6.

---

## ADR-003: Теги — единый реестр, совместимость модов по carrierTags

**Контекст.** «Ядро + модификаторы + теги» нужно связать с моделью `gen-sp`
(`carrierTags.ts`, `ModTemplate.requires/excludes`).

**Решение.** Как в `gen-sp`:

- У носителя выводится набор **carrier-тегов** (`skill`, `attack`, `melee`, `ranged`,
  `aoe`, `heal`, `weapon`, `armor`, `accessory`, `regen`, `resurrect`, `dot`, `buff`,
  `debuff`, `passive`, `stat_flat`, `stat_pct`, `proc`, `on_move`, `on_damaged`,
  `on_regen_tick`, `heal_proc`, `counter_proc`, `reflect`, `lifesteal`, `range_passive`).
  — выводится из полей шаблона (kind/effectKind/ops) или явными тегами.
- `ModTemplate` имеет `tags` (его собственные), `requires` и `excludes` (совместимость
  с carrier-тегами). Оффер = `MOD_OFFER_POOL` (enabled моды), отфильтрованный по совместимости.
- Реестр тегов — единый источник (данные, не хардкод) для фильтрации и валидации.

**Следствия.**

- Каталог тегов — `data/tags` (реестр), носители и моды ссылаются на них.
- Валидатор контента: `requires`/`excludes`/`tags` должны ссылаться на реестр.

---

## ADR-004: Флаги пассивных умений врага (`enemyPassiveTemplates`)

См. `gen-sp/content/enemyPassiveTemplates.ts` — пассивки врагов идут отдельным
каталогом, привязаны к архетипам. К портированию в `data/passives/enemy_*`.

---

## ADR-005: Эффекты модов — типизированный union `ModOp`, суммирование по `kind`

**Контекст.** В `gen-sp` эффект мода — не строка, а структура `{kind, base, scaleMode}`
/ `proc_extra_hit` и т.п. Пайплайн применяет их суммированием.

**Решение.** Портировать `ModOp` как **типизированную структуру** (в GDScript —
`RefCounted`/`Dictionary` с `kind` + поля).
Пайплайн — чистые функции (`apply_damage_mods`, `lifesteal`, `proc_extra_hits`, …),
как в `modPipeline.ts`. Масштабирование силы — `scaleModValue(base, lm, scaleMode)`
(percent: `round(base * (1+lm/100))`).
`enabled` на моде — флаг «включать в оффер-пул» (`MOD_OFFER_POOL`).

**Следствия.** Эффект-данные хорошо сериализуются и тестируемы (детерминизм).

---

## ADR-006 (вопрос №4): Реестр контента — статические таблицы в `res://data/*.gd`

**Контекст.** Где хранить каталог контента и как отдавать логике, не добавляя AutoLoad
(запрещено AGENTS.md). В `gen-sp` контент — TypeScript-модули с `const`-таблицами.

**Решение.** Как в `gen-sp`: контент — **статические Dictionary-таблицы в скриптах
`res://data/*.gd`** (`class_name ... extends RefCounted`), доступ через статические
функции/константы. Точечный доступ — через `res://data/content_db.gd` (`class_name ContentDB`,
static-методы вроде `ContentDB.get_unit_template(id)`). **Новых AutoLoads нет.**
Шаблоны — `Dictionary` (не `Resource`-объекты): просто, сериализуемо, данные-массив.

**Следствия.**

- `preload`/`class_name`-обращение к реестру без глобального состояния.
- Валидируемость: тест проходит по всем записям и проверяет поля/ссылки.
- При росте — разбиение на файлы по категориям (`units_catalog.gd`, `cards_catalog.gd`,
  `mods_catalog.gd`, …), `ContentDB` — единая точка входа.

---

## ADR-007 (вопрос №5): Экземпляры данных — `RefCounted` c `to_dict`/`from_dict`

**Контекст.** `Resource`-экземпляры или сериализуемые структуры для `CardInstance`,
`ModSlotState`, `Unit`? От этого зависит сохранение и мультиплеер.

**Решение.** **`RefCounted`-объекты** (`class_name`) для изменяемых экземпляров
(`CombatUnit`, `CombatState`, `CardInstance`, `ModSlotState`) с парой
`to_dict() -> Dictionary` / `static from_dict(d) -> Self`. Шаблоны — `Dictionary`
в реестре (ADR-006). **Никаких `Node`/визуальных ссылок внутри данных.**

**Следствия.**

- Детерминизм и сериализация в JSON (сохранение, мультиплеер, ИИ) — из коробки.
- Визуал (сцены) читает данные, но не владеет ими (принцип «Call Down, Signal Up»).
- В `GameState` кладём только сериализуемые данные, не узлы.

---

## ADR-008 (Срез 1): Combat — детерминированное ядро, тонкий контроллер

**Контекст.** Срез 1: сетка, юниты-массив, ходы, урон, победа/поражение.

**Решение.** Разделяем:

- **Чистые данные/правила** (RefCounted + static): `CombatGrid` (манхэттен, соседи,
  `in_bounds`/`is_blocked`, Bresenham LoS), `CombatUnit`, `CombatState`,
  `CombatRules` (инициатива, порядок раунда, `advance_turn`, `can_melee/ranged_attack`,
  урон/лечение).
- **Контроллер** (`CombatController`, Node): владеет `CombatState`, применяет действия,
  эмитит события через `Events`. UI-сцена — тонкая.

Формулы/константы — 1-в-1 с `gen-sp/battle`:
`HERO_BASIC_MELEE_DAMAGE=5`, `HERO_BASIC_RANGED_DAMAGE=4`,
`HERO_BASIC_RANGED_MAX_RANGE=6`, `HERO_MOVE_RANGE=3`,
ближний бой = манхэттен 1, дальний = манхэттен в [1, maxRange] + LoS (стены блокируют),
инициатива = `initiativeBase` (по умолчанию 10) + бонусы, тай-брейк по `id`,
порядок пересобирается в начале нового раунда.

**Следствия.** Правила тестируются без сцены (headless). UI не блокирует Срез 2
(Memento-механика поверх той же модели).

---

## ADR-009 (Срез 2): Memento-ядро — канон при L>100 и пороги слотов

**Контекст.** В `gen-sp` и документации есть два расхождения по Memento:

1. `rollCardLevelUp` при `L > 100`: в **коде** `gen-sp` — `r === 1`, а в
   `docs/03_memento_mori.md` и `memento-wiki` — `r === 100` (жёсткие 1%).
2. `MOD_SLOT_MILESTONES`: в `gen-sp` DEV-сборка использует `{firstThreshold:5, step:5}`,
   PROD — `{75, 100}`.

**Решение.**

- При `L > 100` канон — **`r == 100`** (по документу/вики; «1%» — бросок до 100).
  В `memento/memento_roll.gd` это отмечено комментарием; правка в одну строку, если
  решим «по коду» (`r == 1`).
- Пороги слотов — **PROD-канон `75 + 100·k`** (`memento/mod_slots.gd`). DEV-{5,5} не
  используется.

**Следствия.** `memento/` реализует: броски `L`, токены `%%`, слоты/вехи, масштабирование
`scaleModValue`, RNG (ЛКГ), фильтр/офферы модов, carrier-теги, пайплайн модов, сериализацию
`CardInstance`/`ModSlotState`/`ModOffer`. Тесты — `memento/tests/run_tests2.tscn` (71 пров.)

---

## ADR-010 (Срез 3): Memento ↔ бой — прогресс и влияние модов

**Решение.** Связь портирована с `gen-sp`:

- `CardProgress.apply_card_use` — `uses_count += 1`, бросок `L` (1..100); успех → `global_level += 1`.
- `CarrierLevelChange.after_carrier_level_change` — при росте `L` синк слотов
  (`ModSlots.sync_mod_slots_for_level`), генерация офферов с детерминированным
  seed `mod_offer_seed(carrier_id, slot, salt) = |hash("id:slot:salt")| + 1`.
- `ModSlots.apply_mod_choice` — выбор мода из оффера в слот (`empty` → `filled`), lm=0.
- `ModLevel.roll_lm_level_up` / `roll_all_lm_on_victory` — рост `Lm` за победу (по побеждённому).
- `CombatController`: урон атаки = `ModPipeline.apply_damage_mods(base, unit.card.mod_slots)`;
  при убийстве врага: бросок `Lm` всем героям с картой + бросок `L` карты убийцы.
- `CombatUnit.card: CardInstance` (опционально, сериализуется); герои в сценарии
  получают пустую карту-носитель (`template_id` = id шаблона).
- Новые сигналы `Events`: `card_leveled_up(card_id, new_level)`, `mod_leveled_up(unit_id, slot)`.

**Следствия.** Тесты — `combat/tests/run_tests3.tscn` (46 пров.). Итого 164 проверки
(47 + 71 + 46). Детерминизм сохраняется (RNG инжектируется в контроллер).
UI/продвинутый бой-визуал пока не связан — Срез 4+.

---

## ADR-011 (Срез 4): UI-взаимодействие в бою

**Решение.**

- `combat/combat_scene.gd` — интерактивная сцена: клик по своему герою (текущему актору)
  выбирает его; зелёные клетки — `CombatGrid.reachable_cells` (BFS, `HERO_MOVE_RANGE`);
  жёлтые — враги в зоне атаки (`attackable_enemies`); клик по ним — `controller.attack`.
  Space/Enter или кнопка — `end_turn`. HUD (CanvasLayer, создаётся в коде): раунд/актор/фаза,
  подсказка, кнопка «Завершить ход», панель карты (L, исп., слоты, кнопки выбора мода из
  оффера, «Детали карты» с `%%`-данными), лог (события `card_leveled_up`/`mod_leveled_up`).
- `CombatController`: `move_unit`, `get_reachable_for`, `attackable_enemies`, `attack`
  (диспетчер ближ/даль), сигнал `Events.unit_moved`.
- `CombatRules.compute_initiative_with_mods` — пассивная инициатива от модов
  (`ModPipeline.aggregate_passive_mod_bonuses`), использована в `build_round_turn_order`.
- `CombatGrid.reachable_cells` — BFS-достижимость.

**Следствия.** Тесты — `combat/tests/run_tests4.tscn` (29 пров., включая полную
петлю «подойти → атаковать → победа»). Итого 193 проверки (47 + 71 + 46 + 29).
Сцена `combat/combat_scene.tscn` запускается без ошибок. Визуал — минимальный (цвета/круги),
арт отложен.

---

## ADR-012 (Срез 5): прогрессия за победой (награды, worldPower, сохранение)

**Канон (сверено с gen-sp).**

- `campaign/scenarioRewards.ts`: `goldForScenarioVictory(idx) = 50 + enemySpawnCount*5`.
- `battle/reducer.ts`: `WORLD_POWER_PER_ENEMY_KILL = 1` — `worldPower` растёт на 1 за смерть врага.
- `persistence/schema.ts`: `SaveEnvelopeV1 { version, campaign }`, `SAVE_VERSION`.
- `campaign/applyVictoryModRolls.ts`: при победе — `rollCardLevelUp(slot.lm)` по заполненным
  слотам (уже в Срезе 3 через `ModLevel.roll_all_lm_on_victory`).

**Решение.**

- `campaign/campaign_state.gd` (`CampaignState`): `scenario_index`, `gold`, `world_power`,
  `phase`, `characters: Array[CharacterInstance]`; `to_dict/from_dict`.
- `campaign/character_instance.gd` (`CharacterInstance`): `id`, `template_id`,
  `unit_level`, `card: CardInstance`.
- `campaign/rewards.gd` (`CampaignRewards`, чистые функции): `gold_for_scenario_victory`,
  `enemy_spawn_count`, `world_power_gain_for_enemy_kill`, `apply_victory(campaign, battle_wp, slot)`.
- `CombatController._on_unit_killed`: `state.world_power += 1` на смерть врага (канон).
- `campaign/save_codec.gd` (`SaveCodec`): версия схемы `SAVE_VERSION=1`, конверт
  `{version, campaign}`, `_migrate` (v0/«голое» состояние → v1), `to_json/parse_json`.
- `campaign/save_manager.gd` (`SaveManager`, Node не AutoLoad): `save_campaign`/`load_campaign`
  через `FileAccess` в `user://`.
- `combat_scene.gd`: на победе показывает награду (золото + worldPower) и кнопку
  «Сохранить прогресс» (save → load → лог).

**Следствия.** Тесты — `campaign/tests/run_tests5.tscn` (47 пров.: канон золота, worldPower
на kill, apply_victory, round-trip JSON, миграция версий, файловый save/load).
Итого 240 проверок (47 + 71 + 46 + 29 + 47). Не сделано (следующие срезы): таверна, отряд,
экипировка, пассивки, цепочка сценариев, `scenarioIndex`-цикл.

---

## ADR-013 (Срез 6): мета — таверна и отряд

**Канон (сверено с gen-sp).**

- `tavern/generateCandidates.ts`: `TAVERN_REFRESH_COST = 15`, `TAVERN_CANDIDATE_COUNT = 3`,
  кандидат `{ candidateId, classId, price, previewGear, baseStats, baseStatRating }`,
  `price = class.hirePrice`, «каждый кандидат — класс и ролл статов» (seededRng — наш `Rng`).
- `content/characterClasses.ts`: `hirePrice` — warrior 25, mage 35, ranger 30, healer 32, rogue 28.
- `types.ts`: `CampaignState.squad` — слоты `(string | null)[]`; `tavernCandidates`.

**Решение.**

- `data/units_catalog.gd`: `HEROES` расширен до 5 записей (5 классов) + поле `hire_price`.
- `campaign/tavern.gd` (`Tavern`): `refresh` (списывает 15 золота, детерминированно генерирует
  кандидатов), `generate_candidates(rng, count)`, `candidate_for_class`, `hire(campaign, cand)`
  (списание `price`, добавление `CharacterInstance` в `characters` и в слот отряда).
- `campaign/squad.gd` (`Squad`): слоты отряда (`capacity`, `slots`), `add/remove/is_full/
member_ids/to_dict/from_dict`.
- `campaign/campaign_state.gd`: поля `squad: Squad`, `tavern_candidates: Array[Dictionary]`
  (сериализация round-trip).
- Кандидат — `Dictionary` (сериализуемо) с ключами snake_case: `candidate_id`, `class_id`,
  `label`, `price`, `base_stat_rating`.

**Следствия.** Тесты — `campaign/tests/run_tests6.tscn` (66 пров.: цены найма, генерация
кандидатов, детерминизм по seed, стоимость refresh, найм, слоты отряда, round-trip сохранения
мета-полей). Итого 306 проверок (47+71+46+29+47+66). Не сделано: экипировка, пассивки,
цепочка сценариев, UI хаба.

---

## ADR-014 (Срез 7): экипировка (предметы) и пассивные навыки

**Канон (сверено с gen-sp).**

- `types.ts`: `EquipmentSlot = 'weapon' | 'armor' | 'accessory'`;
  `ItemInstance { id, templateId, itemLevel, modSlots }`;
  `PassiveInstance { id, templateId, global_level, uses_count, modSlots }`;
  `Character.equipment: Record<EquipmentSlot, string|null>`, `items`, `passives`,
  `passiveEquip: (string|null)[5]`.
- `content/itemTemplates.ts`: `ItemTemplate { id, slot, shopPrice, hpPctPerLevel,
damagePctPerLevel, label, tags, recommendedClassId, modAffinity }`.
- `content/passiveTemplates.ts`: `PassiveTemplate { id, label, effectKind, levelTrigger,
statId, baseFlat|basePct, procChance, ops, enabled }`.

**Решение.**

- `data/items_catalog.gd` (`ItemsCatalog`): шаблоны предметов (9 записей), `EQUIPMENT_SLOTS`,
  `items_for_slot`, `is_valid_slot`.
- `data/passives_catalog.gd` (`PassivesCatalog`): шаблоны пассивок (6 записей, 5 enabled),
  `offer_pool`, `passive_equip_capacity() == 5`.
- `campaign/item_instance.gd` (`ItemInstance`): `id/template_id/item_level/mod_slots`,
  `to_dict/from_dict`, `template()`, `slot()`.
- `campaign/passive_instance.gd` (`PassiveInstance`): как у карты + `template()`.
- `campaign/equipment.gd` (`Equipment`): `empty_equipment`, `normalize`, `equip_item`
  (в слот по шаблону), `unequip_slot`, `equipped_item`, `equipped_items`.
- `campaign/passive_equip.gd` (`PassiveEquip`): 5 слотов, `equip_passive`/`unequip_passive`,
  `equipped_passives`, `is_full`, `first_free_slot`.
- `campaign/character_instance.gd`: поля `equipment`, `items`, `passives`, `passive_equip`
  - сериализация (round-trip).

**Следствия.** Тесты — `campaign/tests/run_tests7.tscn` (68 пров.: каталоги, `ItemInstance`,
экипировка/снятие/замена по слотам, `passive_equip` (5 слотов, дубли, переполнение),
round-trip сохранения). Итого 374 проверки (47+71+46+29+47+66+68). Не сделано:
эффекты предметов/пассивок в бою (ModPipeline), магазин, цепочка сценариев, UI хаба.

---

## ADR-015 (Срез 8): эффективные статы в бою + башня и экспедиция

**Канон (сверено с gen-sp).**

- `balance.ts`: `computeUnitStat = round(base * (1 + 0.01*unitLevel + 0.01*worldPower))`.
- `passives/passiveBonus.ts`: `passiveTierMult(level) = 1 + 0.5*floor(level/100)`;
  `computePassiveFlatBonus(baseFlat, level) = round(baseFlat * tier)`;
  `computePassivePctBonus(baseStat, basePct, level) = round(baseStat * basePct / 100 * tier)`
  (**basePct — проценты**: 20\*15% = 3).
- `passives/passiveStatBonuses.ts`: `aggregatePassiveSkillStatBonuses` (flat/pct по надетым).
- `stats/effectiveStats.ts`: `computeGearStatBonuses` = `aggregatePassiveModBonuses`
  (health/defense/initiative от модов предметов); `computeEffectiveStat`.
- `types.ts`: `TowerProgress { currentFloor, bestFloor, runSeed, floorsFirstCleared }`;
  `Expedition { scenarioChainId, generationSeed, partySize, battleIndex, battleCount, shopLocked }`;
  `towerBattle.test.ts`: `RESET_TOWER` (новый seed, этаж 1, best/cleared сохраняются),
  `RETRY_CURRENT_BATTLE` (тот же этаж).

**Решение.**

- `campaign/stats_effective.gd` (`StatsEffective`): формулы `compute_unit_stat`,
  `compute_effective_stat`, `passive_tier_mult`, `compute_passive_flat_bonus`,
  `compute_passive_pct_bonus`; агрегаторы `aggregate_passive_stat_bonuses`,
  `aggregate_gear_stat_bonuses`, `aggregate_card_stat_bonuses`, `all_passive_bonuses`.
- `data/passives_catalog.gd`: `base_pct` приведён к процентам (5, не 0.05) по канону.
- `combat/combat_unit.gd`: поля `bonus_initiative/bonus_attack/bonus_defense` (сериализуемо).
- `combat/combat_rules.gd`: `compute_initiative_with_mods` += `unit.bonus_initiative`.
- `combat/combat_controller.gd`: `_apply_attack` учитывает `bonus_attack - bonus_defense`
  (мин. 1), возвращает фактический урон; `attack_melee/ranged` возвращают его же;
  событие `unit_attacked` получает фактический урон.
- `campaign/character_battle_stats.gd` (`CharacterBattleStats`): `bonuses_for_character`,
  `apply_to_unit`, `build_battle_with_campaign` (переносит бонусы персонажа в бой).
- `campaign/tower.gd` (`Tower`): `mark_floor_cleared/reset/retry_floor`, сериализация.
- `campaign/expedition.gd` (`Expedition`): `advance/battles_remaining/is_finished`, сериализация.
- `campaign/campaign_state.gd`: поля `tower`, `expedition` (+ round-trip).

**Следствия.** Тесты — `campaign/tests/run_tests8.tscn` (64 пров.: формулы статов/тиров,
бонусы экипировки/карты/пассивок, применение в бою (атака/защита/мин.1), сборка боя с кампанией,
башня (этаж/рекорд/сброс/ретруй), экспедиция (advance/finished), round-trip сохранения).
Итого 438 проверок (47+71+46+29+47+66+68+64). Не сделано: магазин, UI хаба,
ротация цепочки сценариев, эффекты пассивок-триггеров в бою (proc).

---

## ADR-016 (Срез 9): магазин между боями

**Канон (сверено с gen-sp).**

- `shop/generateShopOffers.ts`: `SHOP_ITEM_SLOT_COUNT = 5`, `pickUniqueItemTemplateIds`
  (уникальные предметы без повторов), `ShopOffer = {kind: 'item'|'skill'|'passive', templateId}`.
- `config/skillAcquisition.ts`: PROD-ветка — `shopSkillOfferChance = 0.03`,
  `shopPassiveOfferChance = 0.03`, `shopSkillPrice = 1000`, `shopPassivePrice = 1000`,
  `shopRefreshCost = 100`; `rollShopSkillOffer`/`rollShopPassiveOffer` (rng < chance).

**Решение.**

- `campaign/shop.gd` (`Shop`): константы (канон), `pick_unique_items`, `generate_offers`
  (5 уникальных предметов + опц. skill/passive по шансам), `offer_price` (item — `shop_price`,
  skill/passive — 1000), `refresh` (списывает 100 золота), `buy` (item → `ItemInstance` в
  `character.items`; passive → `PassiveInstance` в `character.passives`; снятие оффера из
  `campaign.shop_offers`), `_skill_pool`/`_passive_pool`.
- `campaign/campaign_state.gd`: поле `shop_offers` (+ round-trip).
- `data/content_db.gd`: `all_card_templates` (пока пусто — карт-шаблонов нет), `all_items`,
  `get_item`, `get_passive`, `all_passives`.

**Замечания.** Пул карт-скиллов пуст (в проекте нет каталога карт-шаблонов), поэтому
skill-оффер не появляется до среза «карты». Покупка предмета требует `character` (инвентарь
персонажа), покупка пассивки — тоже.

**Следствия.** Тесты — `campaign/tests/run_tests9.tscn` (69 пров.: константы, генерация
офферов (5 уникальных предметов, валидные kind, наличие в каталоге), детерминизм по seed,
цены, покупка предмета/пассивки, нехватка золота, refresh, round-trip сохранения).
Итого 507 проверок (47+71+46+29+47+66+68+64+69). Не сделано: UI хаба/магазина, ротация
цепочки сценариев, триггерные пассивки (proc) в бою, продажа предметов.

---

## ADR-017 (Срез 10): сцена хаба (отряд, таверна, магазин, экипировка, пассивки)

**Канон/правила.** Визуал вторичен (AGENTS.md); связь «Call Down, Signal Up»; никакого
`get_parent()`; сцена самодостаточна, зависимости — через `@export`/`@onready`.
Хаб — тонкий тон: логика в сервисах (Tavern/Shop/Equipment/PassiveEquip), сцена только
оркеструет и обновляет UI.

**Решение.**

- `campaign/hub_scene.tscn` + `campaign/hub_scene.gd` (`Control`):
  - `campaign: CampaignState`, `rng: Rng`; `@export initial_gold = 200`, `seed_value = 12345`;
  - программный UI (колонки): Отряд / Таверна / Магазин / Предметы / Пассивки + шапка
    (золото, кнопки «Обновить таверну» (15з), «Обновить магазин» (100з), «Автоотряд»,
    «Новая кампания») + лог-строка;
  - кнопки: нанять кандидата (`Tavern.hire`), обновить таверну/магазин
    (`Tavern.refresh`/`Shop.refresh`), включить/убрать из отряда (`Squad.add_character/
remove_character`), купить оффер (`Shop.buy` в цель-героя), надеть/снять предмет
    (`Equipment.equip_item/unequip_slot`), надеть/снять пассивку
    (`PassiveEquip.equip_passive/unequip_passive`);
  - цель-герой для экипировки/пассивок — первый персонаж (`_target_character()`).

**Следствия.** Тесты — `campaign/tests/run_tests10.tscn` (24 пров.: загрузка сцены хаба
(кампания/золото/отряд/rng), полный поток таверна→найм→магазин→покупка→экипировка→снятие,
автоотряд, цепочка «магазин→предмет→экипировка→бонусы статов»). Итого 531 проверка
(47+71+46+29+47+66+68+64+69+24). Хаб-сцена запускается headless без ошибок.
Не сделано: ротация цепочки сценариев/экспедиции, триггерные пассивки (proc) в бою,
продажа предметов, сохранение из хаба, вкладка «башня/экспедиция» в UI.

---

## ADR-018 (Срез 11): proc-моды, триггерные пассивки, цепочки экспедиций, продажа/сейв

**Канон (сверено с gen-sp).**

- `mods/modPipeline.ts`: `rollProcExtraHits(ctx)` — по каждой op `proc_extra_hit`
  независимый бросок: `rng() <= baseChance*100` → `{ extraHits: op.hits }`;
  `ModCombatContext { carrierTags, modSlots, rng: 1..100 }`.
- `passives/passiveCombatStats.ts`: `applyPassiveAttackBonus` (+attack/magicPower бонусы),
  `mitigatePassiveDefense` (defense-бонус, мин. 1), `rollPassiveCritDamage`.
- `expedition/config.ts`: `ExpeditionChainConfig {kind: static|procedural, partySize,
battleCount, battleScenarioIds?/generatorId?}`; `resolveRangedConfig` =
  `floor(min + rng*(max-min+1))` clamped; `resolvePartySize/resolveBattleCount`.
- `config/skillAcquisition.ts`: продажа = 50% цены (`sellPriceForSkill/Passive`).

**Решение.**

- `combat/combat_controller.gd`: в `attack_melee`/`attack_ranged` после базового удара —
  `ModPipeline.roll_proc_extra_hits` и по каждому extra_hit доп. удар `_apply_attack`
  (пока цель жива); `_apply_attack` учитывает `_trigger_bonus(attacker,"on_strike")` и
  `_trigger_bonus(target,"on_damaged")` (триггерные пассивки по RNG 1..100).
- `campaign/passive_proc.gd` (`PassiveProc`): `equipped_with_trigger`, `roll_triggered`
  (chance `proc_chance` 0..100), `effect_bonus` (stat_flat/stat_pct через StatsEffective).
- `combat/combat_unit.gd`: поля `passives`, `passive_equip`, `base_stats` (+сериализация).
- `campaign/character_battle_stats.gd`: `apply_to_unit` переносит пассивки/базовые статы.
- `data/expedition_chains.gd` (`ExpeditionChains`): каталог цепочек (3 записи: static
  `campaign-main`, procedural-3, тест single); `resolve_ranged`, `resolve_party_size`,
  `resolve_battle_count`, `resolve_scenarios`, `create_expedition`.
- `campaign/shop.gd`: `sell_price_for_item` (50%), `sell_item` (снимает экипировку,
  убирает из инвентаря, начисляет золото).
- `campaign/hub_scene.gd`: колонка «Башня / Экспедиция» (этаж/рекорд, сброс (новый seed),
  этаж пройден, выбор цепочки → `create_expedition`, шаг боя); кнопка «Продать» в
  предметах; кнопки «Сохранить»/«Загрузить» (`SaveManager`, файл `gen67_hub_save.json`).

**Следствия.** Тесты — `campaign/tests/run_tests11.tscn` (140 пров.: proc-моды каталога и
фактическое срабатывание доп. удара в бою по seed, триггерные пассивки (поиск/ролл/бонус),
каталог цепочек, resolve_ranged (в пределах диапазона), create_expedition (static/procedural),
resolve_scenarios, продажа предмета (50%, снятие, удаление), save/load из хаба).
Итого 671 проверка (47+71+46+29+47+66+68+64+69+24+140). Обе сцены (хаб и бой) запускаются
headless без ошибок. Не сделано: UI-отображение боевого журнала proc-событий, экран
награды экспедиции, боевая связка экспедиции (следующий сценарий по цепочке), баланс.

---

## ADR-019 (Срез 12): связка экспедиции в бою, экран итогов, proc-лог, кулдаун дальнего боя

**Канон (сверено с gen-sp).**
- `battle/heroRangedCooldown.ts`: `getHeroRangedCooldown/isHeroRangedReady/
  setHeroRangedCooldown/tickHeroRangedCooldown` + `HERO_BASIC_RANGED_COOLDOWN_TURNS = 1`
  (в `battle/combat.ts`).
- `battle/reducer.ts`: `mitigatePassiveDefense`, `applyPassiveAttackBonus`,
  `rollPassiveCritDamage`; proc-лог (`modProcLog`) — событие proc в журнал боя.
- `balance.ts`: `computeUnitStat = round(base*(1 + 1%*level + 1%*worldPower))` — уже
  в StatsEffective (совпадает).
- `expedition/config.ts`: `resolveScenarios`/battle_count (уже в Срезе 11).

**Решение.**
- `campaign/expedition.gd`: `current_scenario_id()`, `scenario_ids()`, `advance_to_next()`
  (не двигает индекс за границей цепочки).
- `data/expedition_chains.gd`: `resolve_scenarios_chain_id`, `resolve_scenarios_for`.
- `combat/combat_controller.gd`: `start_expedition_battle(expedition, campaign)` (боевой
  сценарий по текущему индексу цепочки с персонажами кампании через
  `CharacterBattleStats.build_battle_with_campaign`), `finish_expedition_battle`
  (синк прогресса), `is_ranged_ready/_set_ranged_cooldown/_tick_ranged_cooldown`
  (кулдаун 1 ход после выстрела героя, тик при `end_turn`, флаг skip).
- `combat/combat_types.gd`: `HERO_BASIC_RANGED_COOLDOWN_TURNS = 1`;
  `combat/combat_state.gd`: `hero_ranged_cooldown`, `skip_hero_cooldown_tick` (сериализуемо).
- `autoloads/event_bus.gd`: сигнал `proc_triggered(unit_id, source, detail)`; контроллер
  эмитит его при proc-extra-hit и триггерных пассивках; `combat/combat_scene.gd` —
  `_proc_label` + `_proc_log` (последние 5 записей) в HUD.
- `campaign/expedition_results.gd` (`ExpeditionResults`): `summary(campaign)` (status/
  chain/battles/lines), `completion_reward` (50 + 10*боёв), `apply_completion_reward`
  (начисляет золото при завершении). Хаб: экран итогов (сводка строк) + награда при
  завершении последнего боя.

**Следствия.** Тесты — `campaign/tests/run_tests12.tscn` (39 пров.: current_scenario_id/
scenario_ids/advance_to_next, start_expedition_battle/finish_expedition_battle,
итоги экспедиции (none/active/finished, lines), награда (80 за 3 боя, нет до завершения),
эмиссия `proc_triggered` при доп. ударе, кулдаун дальнего боя (выстрел → не готов,
второй выстрел 0; тик 2→1→0)). Итого 710 проверок (47+71+46+29+47+66+68+64+69+24+140+39).
Сцены хаба и боя headless без ошибок. Не сделано: переход сцены боя → сцена исхода →
следующий бой (сейчас связка за API контроллера), крит-урон по critChance, defence-фактор
игнора брони босса, расширенный баланс-тюнинг.

---

## ADR-020 (Срез 13): крит-урон, defence-фактор, связка исход→следующий бой, базовые статы

**Канон (сверено с gen-sp).**
- `passives/passiveCombatStats.ts`: `rollPassiveCritDamage` — chance = min(100, critChance)/100,
  крит = `round(damage * 1.5)`; `mitigatePassiveDefense`, `applyPassiveAttackBonus`.
- `passives/enemyPassiveCombat.ts`: `defenseMitigationFactor` — враг с пассивкой
  `boss_ignore_armor` игнорирует 50% защиты (`1 - 0.5`), иначе 1.
- `config/baseStats.ts`: `STARTER_HERO_BASE_STATS` (health 20, defense 2, attack 3, critChance 3),
  `CLASS_STAT_AFFINITY`, `BASE_STAT_BOUNDS`.

**Решение.**
- `combat/combat_controller.gd`: `_roll_crit_multiplier(attacker)` (critChance из base_stats,
  ×1.5, событие `proc_triggered(..., "crit", ...)`); `_defense_mitigation_factor(attacker, target)`
  (враг с экипированной `boss_ignore_armor` → 0.5); в `_apply_attack` —
  `raw = damage + bonus_attack + on_strike`, крит, потом `max(1, raw - round(defense*factor) - on_damaged)`.
- `data/units_catalog.gd`: героям добавлены `defense`/`attack`/`crit_chance` (Воину — канон
  STARTER 2/3/3; остальным — осмысленные значения: маг 0/2/8, лучник 1/3/5, целитель 2/1/3,
  разбойник 1/3/12); `make_unit` кладёт `base_stats`.
- `campaign/character_battle_stats.gd`: сохраняет critChance шаблона при `apply_to_unit`.
- `combat/combat_scene.gd`: связка исход→следующий бой — `_show_outcome_buttons(victory)`
  («Следующий бой цепочки» → `finish_expedition_battle` + награда при завершении,
  «Заново/Повторить бой», «В хаб»); `@export` `start_expedition_on_ready`/`expedition_chain_id`/
  `campaign_seed` + `_boot_battle()` для старта боя по цепочке из сцены.

**Следствия.** Тесты — `campaign/tests/run_tests13.tscn` (70 пров.: base_stats героев,
ролл крита (0→1.0, 100→1.5, 50→оба), крит-урон в атаке (5*1.5=8 + событие), defence-фактор
(1.0/0.5/не экипирован), применение (def 4 → 1; ignore 50% → 3), связка боёв цепочки
(advance→следующий бой→завершение→награда 80), старт боя по цепочке из сцены). Итого
780 проверок (47+71+46+29+47+66+68+64+69+24+140+39+70). Сцены хаба и боя headless без ошибок.
