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

Offered once after a miss. Three ways to pay, all with the same result:

- 300 Coins;
- 3 Gems;
- a rewarded ad (the reward is confirmed by the ads SDK).

Prices come from `EconomyConfig` and are unchanged.

**Effect (2026-12-07):**

- The **top platform becomes 3× wider** (`reviveWidthFactor`). It grows
  around its own centre, which is the tower's axis at that point.
- The **next moving block gets the same width**.
- The width is capped at **90 % of the playfield** (`reviveMaxWidthShare`):
  a 50-wide platform would otherwise become 150 wide, larger than the
  playfield, and the block must still move.
- A platform that would cross an edge is **shifted back inside** the
  playfield.
- For the rest of that run the moving block's travel is limited, so the block
  **never leaves the playfield**. Normal play, without Second Chance, keeps
  the original travel unchanged.
- The wider size carries on to later blocks as usual. A misaligned drop can
  still cut it.
- A new run starts with the normal dimensions, because each run is a new
  simulation.
- On screen, the widened platform flashes and emits a particle burst.

**Fairness (unchanged):**

- At most one Second Chance per run.
- A level completed after a Second Chance earns at most 1 star.
- An Infinity run after a Second Chance never sets a best score.

**Tests:**

- `test/features/gameplay/domain/stack_simulation_test.dart`, group
  *second chance*: width ×3, the cap, shifting back inside, bounds on every
  step, collision on the widened platform, persistence, next run, normal
  play unchanged, determinism.
- `test/features/gameplay/presentation/second_chance_test.dart`: Coins, Gems
  and the rewarded ad give the same widened tower; the panel fits iPhone SE,
  13 mini, 15, 16 Pro Max and a very short screen, in English and French,
  with no overflow, no "…" and no scrolling.

## End-of-run panels

`ResultPanel` is used by Second Chance, level complete or failed, and the
Infinity result:

- it is at most 420 wide and its height follows its content;
- below 720 of available height it switches to compact spacing and a smaller
  title;
- titles and button labels stay on one line and shrink to fit instead of
  being cut;
- it scrolls only when a screen is too short for its content.
