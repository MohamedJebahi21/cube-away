# Exit Vector implemented UI captures

Generated from the current Godot 4.7.2 source on 2026-12-08 with
`tests/capture_layouts.gd`. The desktop Vulkan screenshots cover 13 screens at
three portrait sizes. They are visual review artifacts, not Android device
captures or release evidence.

The current capture set contains 39 full-screen images and four 720 × 720
line-arrow board crops.

This pass regenerated all 39 full-screen captures and four board crops after the
line-arrow polish and Challenge scoring update. The failure card now represents
the third blocked tap with 0/3 mistake stars left; the completion card shows the
two-star reward after one blocked tap. Challenge rewards 3/2/1 stars for 0/1/2
blocked taps, while Assist gives 0 and Zen gives 1. The crops show the
0.90-cell triangular heads, 0.30-cell
strokes, 0.12-cell turn joins, and 0.12-cell face-edge inset. The cube uses an
opaque white material at roughness 0.90 with stable white top and soft-gray side
colors. The default/reset view fits the projected eight-corner cube silhouette
to 88.0% of the safe play-area width and centers it at 0.512 of viewport height.
The daily preview sits in a rounded card, fills about 85% of its preview area, and shares a
width with the elbow summary card; its played total is shown as a stat. The HUD
omits the hidden Assist slot, keeps Reset on one line, and spaces the out-of-stars
choices by 16 px with a centered caption. Home icon buttons and HUD round
controls share the 104 px size, 34 px icons, and 22 px labels. The capture
harness reports silhouette width and center for levels 1, 12, 27, and 36 at all
three reference sizes; each measures 88.0% width and 0.512 vertical center. Its
projected grid-cell diagnostic measures 39.4 px at 720 × 1280, 59.1 px at
1080 × 2400, and 78.8 px at 1440 × 3200 for levels 61+; level 1 measures
101.4/152.2/202.9 px, and levels 27 and 36 measure 49.5/74.2/99.0 px. These
cell measurements do not establish finger-target size; body-wide picking and
physical phone checks remain pending.

Changes shown in this refresh:

- Line-arrow heads are 0.90 cell wide, three times the 0.30-cell stroke; all four
  crop levels pass the 3× capture check.
- Static lines stay 0.12 cell inside face edges. From level 6 onward, generated
  faces reach at least 95% coverage and remain reverse-order solvable.
- The cube keeps an opaque white material and 0.90 roughness. Its top face is
  white and its sides use `#E9EDF2` so they remain distinct from the pale-blue
  sky across mobile rendering paths; the projected eight-corner silhouette is
  fitted to 88% of safe play-area width and vertically centered.
- Turns use 0.12-cell joins. The capture harness reports 88.0% silhouette width
  and 0.512 viewport-height center for all four crop levels at all three sizes.

The harness uses an isolated save fixture: Arrow Hunt level 27 and Classic
level 58 are unlocked, while recorded stars and daily history remain at their
fresh-profile values. Pause, completion, failure, and tutorial overlays are
opened through the live HUD for display. The failure view is a synthetic HUD
preview; the failure capture shows the card opened after the third blocked tap.

The same harness also captures 720 × 720 board crops for line-arrow levels 1,
12, 27, and 36 after rendering the three full-screen sizes. These isolate the
board between the HUD and bottom actions for path and grid inspection. The
supplied `docs/design/reference/cubeaway-frames.png` reference is still pending.
The generated study image has been removed and is not used as a visual reference.
The crop column remains ready for side-by-side comparison when the real reference
is added.

| Level | Supplied cube-and-line reference (pending) | 720 × 720 line-arrow board crop |
|---:|---|---|
| 1 | Awaiting supplied reference | <a href="line-arrow-level-01-720-square.png"><img src="line-arrow-level-01-720-square.png" width="180" alt="Level 1 line-arrow board crop"></a> |
| 12 | Awaiting supplied reference | <a href="line-arrow-level-12-720-square.png"><img src="line-arrow-level-12-720-square.png" width="180" alt="Level 12 line-arrow board crop"></a> |
| 27 | Awaiting supplied reference | <a href="line-arrow-level-27-720-square.png"><img src="line-arrow-level-27-720-square.png" width="180" alt="Level 27 line-arrow board crop"></a> |
| 36 | Awaiting supplied reference | <a href="line-arrow-level-36-720-square.png"><img src="line-arrow-level-36-720-square.png" width="180" alt="Level 36 line-arrow board crop"></a> |

| Screen | 720 × 1280 | 1080 × 2400 | 1440 × 3200 |
|---|---|---|---|
| Splash | [PNG](splash-720x1280.png) | [PNG](splash-1080x2400.png) | [PNG](splash-1440x3200.png) |
| Home | [PNG](home-720x1280.png) | [PNG](home-1080x2400.png) | [PNG](home-1440x3200.png) |
| Game | [PNG](game-720x1280.png) | [PNG](game-1080x2400.png) | [PNG](game-1440x3200.png) |
| Pause | [PNG](pause-720x1280.png) | [PNG](pause-1080x2400.png) | [PNG](pause-1440x3200.png) |
| Level complete | [PNG](complete-720x1280.png) | [PNG](complete-1080x2400.png) | [PNG](complete-1440x3200.png) |
| Out of stars · third blocked tap (0/3 mistake stars left) | [PNG](fail-720x1280.png) | [PNG](fail-1080x2400.png) | [PNG](fail-1440x3200.png) |
| Tutorial | [PNG](tutorial-720x1280.png) | [PNG](tutorial-1080x2400.png) | [PNG](tutorial-1440x3200.png) |
| Level map | [PNG](level-map-720x1280.png) | [PNG](level-map-1080x2400.png) | [PNG](level-map-1440x3200.png) |
| Daily puzzle | [PNG](daily-720x1280.png) | [PNG](daily-1080x2400.png) | [PNG](daily-1440x3200.png) |
| Classic | [PNG](classic-720x1280.png) | [PNG](classic-1080x2400.png) | [PNG](classic-1440x3200.png) |
| Journal | [PNG](journal-720x1280.png) | [PNG](journal-1080x2400.png) | [PNG](journal-1440x3200.png) |
| Skins | [PNG](skins-720x1280.png) | [PNG](skins-1080x2400.png) | [PNG](skins-1440x3200.png) |
| Settings | [PNG](settings-720x1280.png) | [PNG](settings-1080x2400.png) | [PNG](settings-1440x3200.png) |

To regenerate them from the repository root, run:

```powershell
& 'F:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --path . --script res://tests/capture_layouts.gd
```
