# Level System

## Definition and loading

`LevelDefinition` (`scripts/core/level_definition.gd`) is the level data object: name, one-based display number, zero-based chapter index, chapter/difficulty labels, design note, inclusive `Vector3i` bounds, and `Array[GridCube]`. `validate()` reports inverted bounds, an empty level, null entries, out-of-bounds cubes, invalid/vertical exits, duplicate IDs, and duplicate cells.

`GameManager._start_level()` asks `LevelCatalog.get_level(_current_level_index)` for a definition, validates it, falls back to Level 1 on invalid/missing data, then builds the board, camera framing, background colors, and HUD. Level indices in code are zero-based; labels shown to players are one-based.

## Authored and generated levels

There are 100 levels, grouped into five chapters of 20. Levels 1–5 store their occupied cells and solver-verified horizontal directions in explicit arrays in `scripts/core/level_01.gd` through `level_05.gd`. `LevelCatalog.get_level()` preserves those directions unchanged. Levels 6–100 use deterministic connected-shape recipes and layer-specific signed X/Z potentials in `scripts/core/campaign_level_builder.gd`.

Levels 6–100 are built by `CampaignLevelBuilder.build()` in `scripts/core/campaign_level_builder.gd`. The recipes are deterministic and use no random number generator. Chapter dimensions grow from `4×4×3` through `5×5×5`; target cube counts begin at 27, 42, 62, 82, and 102 at each chapter boundary. Cube count then increases by one per level, ending at 121 on level 100. Each chapter cycles through five motifs: Crossing paths, Rising staircase, Stacked towers, Open bridge, and Layered core. The motif scorer ranks frontier cells, and a coordinate/variation tie-break makes the result deterministic. Cells are grown from a seed using six-neighbor frontier cells, so each generated occupied shape is connected.

Exit generation chooses a sign pattern, then considers one decreasing X direction and one decreasing Z direction. Where possible it picks directions whose rays contain a blocker; otherwise it selects one of the decreasing directions. Because arrows move toward decreasing signed-coordinate potential, the dependency graph is acyclic. `TestCampaign._greedy_clear()` independently simulates removing clear cubes and verifies every level empties.

## Difficulty and catalog

`LevelMetrics.analyze()` simulates simultaneous clear waves and measures dependency depth, initial-choice ratio, blocked-ray constraint density, horizontal direction coverage, branching blockers, and a lower bound on legal solution-order choices. `difficulty_score()` combines normalized depth (40%), start-choice scarcity (25%), constraint density (15%), direction variety (10%), and branching density (10%). `LevelCatalog` maps that structural score to a difficulty label. This is a transparent proxy, not player-telemetry or human-playtest calibration. The per-level measurements are in `docs/LEVEL_CATALOG.md`.

## Unlocking and persistence

Progress is zero-based in `GameManager`: `_current_level_index` is the level currently loaded and `_highest_unlocked` is the highest accessible index. The level selector disables indices greater than highest unlocked. Completing a level raises highest unlocked to the next level if one exists; it does not automatically replace the current level until the player presses Next. Choosing a level updates and persists the current index.

`SaveManager` stores two game integers and three settings booleans in `user://progress.cfg` using `ConfigFile`:

| Section | Key | Meaning |
|---|---|---|
| `game` | `current_level_index` | Level loaded on next launch |
| `game` | `highest_unlocked_level` | Highest selectable level index |
| `settings` | `sound_enabled` | Audio toggle |
| `settings` | `haptics_enabled` | Vibration toggle |
| `settings` | `reduced_motion_enabled` | Reduced-motion toggle |

Missing/unreadable data defaults to level 1, with sound and haptics on and reduced motion off. Loaded values are type-checked and clamped to the catalog. The current arrangement of removed cubes is not saved; reopening starts that level from its original definition. Settings and campaign progress are local to the app install; there is no cloud sync or account system. The file records `meta/schema_version` (currently 1), writes atomically through a temporary file, keeps the previous save as `.bak`, and recovers from an unreadable primary file. There is no migration path for older key layouts yet.

## Full campaign structure

| Chapter | Levels | Dimension range used by generated recipes | Difficulty labels |
|---|---:|---|---|
| Getting Started | 1–20 | authored levels; generated 4×4×3 | score mean 0.619 |
| Building Skills | 21–40 | 4×4×4 | score mean 0.728 |
| Advanced Thinking | 41–60 | 5×5×4 | score mean 0.768 |
| Expert Challenges | 61–80 | 5×5×5 | score mean 0.824 |
| Master Challenges | 81–100 | 5×5×5 | score mean 0.882 |

Generated motifs repeat in five recipe families, with deterministic geometry variants. Each vertical layer uses a signed X/Z potential; all four horizontal arrow directions appear throughout the campaign while arrows never cross layers. Chapter mean structural scores rise from 0.619 in Getting Started to 0.882 in Master Challenges. This trend is measured, but perceived difficulty still needs human playtesting. See [CODEBASE_ARCHITECTURE.md](CODEBASE_ARCHITECTURE.md) for component dependencies and [TECHNICAL_AUDIT.md](TECHNICAL_AUDIT.md) for remaining validation caveats.
