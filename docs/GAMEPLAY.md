# NEON TOWER — Gameplay rules

The engine is `lib/features/gameplay/domain/stack_simulation.dart`: pure,
deterministic Dart with a fixed timestep and a seeded generator. Rendering
(`stack_painter.dart`) draws exactly the engine's `Block` data, so what the
player sees is what collides.

## Playfield

- World units: the playfield is `worldWidth` = 100 wide, centred on x = 0
  (edges at -50 and +50). Blocks are `blockHeight` = 8 high.
- The base platform and the first moving block are `startWidth` wide.
- In normal play the moving block's centre bounces between −`travel` and
  +`travel` (42).
- A drop within `perfectTolerance` of the block below is a **Perfect Stack**:
  the block snaps on, the combo grows, and every 3 perfects the tower regrows
  (never wider than `startWidth`).
- Otherwise the overhang is cut off and falls. A drop with no overlap is a
  **miss**, which ends the run.

## Second Chance

**Up to 3 per run** (`GameRules.maxRevives`, 2026-12-07; replaces "once per
run" from Phase 3 D2). There are three ways to pay, all with the same
result: Coins, Gems, or a rewarded ad (the reward is confirmed by the ads
SDK).

**Progressive price**, set by how many Second Chances the run has already
used, whatever paid for them:

| Second Chance | Coins | Gems |
|---|---:|---:|
| 1st | 300 | 3 |
| 2nd | 600 | 6 |
| 3rd | 1,200 | 12 |

- `EconomyConfig`: `secondChanceCoins` / `secondChanceGems` (base price) ×
  `secondChancePriceGrowth`^used (default 2).
- The growth factor is remote-configurable (1–4). Older documents without
  the key keep 2.
- In-app purchase prices are not affected.

**Counting rules:**

- The counter goes up only when a revive happens, exactly once each time.
- An unaffordable payment does not consume a Second Chance; neither does an
  ad that is closed before its reward, fails to show, or has no fill.
- Each attempt has its own rewarded-ad ticket, so the 2nd and 3rd can also be
  paid with an ad. A duplicate reward callback for the same attempt is
  ignored.
- After 3, no further Second Chance is offered in that run. A new run starts
  at 0.

**Effect of each Second Chance:**

- The **top platform and the next moving block become 5× wider**
  (`reviveWidthFactor`), centred on the platform's own centre.
- The width is capped at **90 % of the playfield** (`reviveMaxWidthShare`).
- A platform that would cross an edge is shifted back inside. For the rest of
  the run the moving block never leaves the playfield.
- Each Second Chance multiplies the current width again, up to the cap: for
  example 6 → 30 → 90. After a Second Chance on a normal-width tower the
  platform is usually at the cap, so the run is much easier to continue.
- Rendering, collision and stacking all use the same `Block` data, so they
  always agree. The widened platform flashes and emits a particle burst.
- A new run starts with the normal dimensions.

**Fairness (unchanged):**

- A level completed after any Second Chance earns at most 1 star.
- An Infinity run after any Second Chance never sets a best score.
- A Second Chance is never needed to progress.

**Popup:** `SecondChancePanel`:

- it shows "Second Chance *n* of 3", the explanation, the fairness note and
  up to 4 buttons;
- its text is about 13 % smaller than the other result panels
  (`textScale = 0.87`, on top of the player's iOS text size);
- it always uses the compact spacing (`ResultPanel.dense`).

The other popups are unchanged.

**Tests:**

- `test/features/gameplay/domain/stack_simulation_test.dart`, group
  *second chance*:
  - 3 per run, then blocked;
  - counters exact, and no change without a revive;
  - ×5 widening and repeated widening, the cap, shifting back inside, bounds
    on every step;
  - collision on the widened platform, persistence, a new run resets, normal
    play unchanged;
  - determinism.
- `test/features/wallet/wallet_test.dart`: 300 → 600 → 1,200 Coins, 3 → 6 →
  12 Gems; growth bounds; older documents.
- `test/features/gameplay/presentation/second_chance_test.dart`:
  - Coins, Gems and the ad give an identical ×5;
  - mixed payments: 300 Coins, then 6 Gems, then an ad;
  - an ad closed early, failing, or with no fill consumes nothing;
  - with insufficient funds the buttons are disabled;
  - the popup fits iPhone SE, 13 mini, 15, 16 Pro Max and a very short
    screen, in English and French.
- The 1-star and best-score rules: `levels_screens_test.dart`,
  `infinity_test.dart` and `rewards_test.dart`.

## End-of-run panels

`ResultPanel` is used by Second Chance, level complete or failed, and the
Infinity result:

- it is at most 420 wide and its height follows its content;
- below 720 of available height it switches to compact spacing and a smaller
  title;
- titles and button labels stay on one line and shrink to fit instead of
  being cut;
- it scrolls only when a screen is too short for its content.
