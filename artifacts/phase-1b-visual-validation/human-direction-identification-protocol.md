# Human direction-identification test

## Purpose

Compare whether players identify the exit direction of an actionable cube more accurately and quickly with baseline or hybrid cues. This tests human understanding; automated raycasts and projected-label overlap do not answer it.

## Procedure

1. Use the same Level 100 board, camera pose, target cell, and display size for each baseline/hybrid pair. Counterbalance which mode each participant sees first.
2. Include default, low-angle, top-down, intermediate, and worst-overlap views. Randomize target order within each mode.
3. Select only cubes that are currently actionable under the unchanged puzzle rules. The facilitator points to the target without adding an on-screen marker.
4. Before the participant taps, ask: “Which direction will this cube leave?” Record the first answer and time from the question to the answer. Do not give correctness feedback during the trial.
5. After recording the answer, let the participant tap the target. Record whether the tap selected the intended cube separately from whether the direction answer was correct.
6. Record uncertainty, hesitation, and any confusion between directions or between neighboring cubes. Use a participant code rather than a name.

## Analysis

Report direction accuracy, wrong-direction category, target-association errors, hesitation notes, and response-time median/range by mode and camera pose. Keep tap-selection accuracy separate from direction-identification accuracy. Do not infer a production pass from the screen-space estimate alone.

No player observations have been entered yet. Record actual trials only in `human-direction-identification-results.csv`.
