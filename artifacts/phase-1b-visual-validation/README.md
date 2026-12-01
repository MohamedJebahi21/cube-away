# Phase 1B visual validation — Level 100

## Captures

The ten PNGs in this directory are matched Godot renders of Level 100 at 1920×1080. Each baseline/hybrid pair uses the same camera pose. The cue toggle state is visible in the HUD. The capture runner waits for the cube intro animation to finish and uses an isolated test save profile.

| Pose | Yaw | Pitch | Files |
| --- | ---: | ---: | --- |
| Default elevated | −32° | −46° | `level100-default-baseline.png`, `level100-default-hybrid.png` |
| Low angle | 18° | −5° | `level100-low-angle-baseline.png`, `level100-low-angle-hybrid.png` |
| Top down | 0° | −82° | `level100-top-down-baseline.png`, `level100-top-down-hybrid.png` |
| Intermediate | 137.5° | −37° | `level100-intermediate-baseline.png`, `level100-intermediate-hybrid.png` |
| Worst estimated cue overlap | 245.5° | −8.9° | `level100-worst-overlap-baseline.png`, `level100-worst-overlap-hybrid.png` |

`matched-captures.csv` records visibility, center-ray selectability, visual cube identifiability, directional-cue readability, fallback count, estimated overlap, and whether each cue-center ray resolves to the cue's owner cube. These are separate measurements; ray selectability does not imply visual identification.

## Findings

- The top-down pair shows the top-face arrows remain readable without additional labels.
- At the low angle, the baseline exposes 25 visible, center-selectable, visually identifiable cubes but has no readable direction cue under the current geometric criterion. Hybrid supplies direction cues for those cubes.
- At the default angle, the hybrid raises the machine-counted readable direction cues from 21 to 43. Its cue-center rays still resolve to their own cubes.
- At the captured worst-overlap pose, the hybrid has 23 estimated overlapping label pairs. The largest estimated overlap covers 71.0% of the smaller label footprint for neighboring cubes with different directions (`+X` and `+Z`). Both cue-center rays resolve to their own cubes, but this does not establish that players can distinguish them.
- Across the 1° sweep on Levels 1, 83, and 100, the maximum estimated overlap counts were 1, 19, and 27 pairs respectively. The largest Level 100 overlap estimate was 71.1% at yaw 245.5°, pitch −8.9°, at 1920×1080. See `camera-sweep-overlap-summary.csv`.

The overlap estimator uses a fixed 56×40 px rectangle per text label, then reports intersection area as a share of the smaller rectangle. It is an estimate of crowding, not a pixel-perfect glyph mask. The rendered captures confirm that labels crowd together at the measured worst pose.

## Performance sample

`performance.csv` compares 60 full-board indicator updates at Level 100 on a desktop NVIDIA GeForce RTX 3050, Godot 4.7.2, Forward Mobile renderer, 1920×1080. The baseline indicator refresh is a no-op. Hybrid refresh evaluates projected cube samples and visibility rays. Median refresh cost was 0.001 ms (baseline) and 5.625 ms (hybrid); p95 was 0.002 ms and 6.015 ms. Mean 3D draw calls were 432 and 474, with 42 additional visible labels on average.

These measurements describe this desktop scene and renderer. They are not Android performance results or full-frame GPU timings.

## Safeguards and remaining validation

- Normal game startup remains baseline. The toggle is visible only in debug builds and is not persisted.
- The visual indicators read the authored exit direction. Puzzle rules, removal, exit vectors, level data, progression, and production save code remain independent of them.
- Visual captures and automated tests use isolated test storage. The existing gesture assertion was left unchanged; its known top-badge-visibility assertion still fails.
- No player direction-identification study or Android device test has been run. Use `human-direction-identification-protocol.md` and record actual observations in `human-direction-identification-results.csv` before making a production decision.

The hybrid remains a prototype. The Level 100 overlap and untested player comprehension are unresolved.
