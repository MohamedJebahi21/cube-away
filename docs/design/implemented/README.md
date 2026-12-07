# Exit Vector implemented UI captures

Generated from the current Godot 4.7.2 source on 2026-12-07 with
`tests/capture_layouts.gd`. The desktop Vulkan screenshots cover 13 screens at
three portrait sizes. They are visual review artifacts, not Android device
captures or release evidence.

The current capture set contains 39 full-screen images and four 720 × 720
line-arrow board crops.

This pass refreshes all 39 captures after the Soft Toy polish and the Arrow Hunt
line-arrow render migration. The game views show the new black path meshes on a
white, lightly beveled cube with a pale-blue scene background. The daily preview
sits in a rounded card, fills about 85% of its preview area, and shares a width
with the elbow summary card; its played total is shown as a stat. The HUD omits
the hidden Assist slot, keeps Reset on one line, and spaces the out-of-moves
choices by 16 px with a centered caption. Home icon buttons and HUD round
controls share the 104 px size, 34 px icons, and 22 px labels. The capture
harness reports projected grid-cell size as a diagnostic; after line arrows
introduced 8×8–10×10 faces, the smallest measured cell is 37.9 px at 720 × 1280
(levels 61+), 56.9 px at 1080 × 2400, and 75.9 px at 1440 × 3200. These cell
measurements do not establish finger-target size; body-wide picking and physical
phone checks remain pending.

The harness uses an isolated save fixture: Arrow Hunt level 27 and Classic
level 58 are unlocked, while recorded stars and daily history remain at their
fresh-profile values. Pause, completion, failure, and tutorial overlays are
opened through the live HUD for display. The failure view is a synthetic HUD
preview; normal blocked taps are separately exercised by the Challenge rules
test to reach the out-of-moves condition.

The same harness also captures 720 × 720 board crops for line-arrow levels 1,
12, 27, and 36 after rendering the three full-screen sizes. These isolate the
board between the HUD and bottom actions for path and grid inspection. The
repository contains the supplied Soft Toy game screen reference, but no
separate white-cube/black-line reference frame under `docs/design/reference`;
the table links the available Game mockup beside each generated board crop.

| Level | Supplied Game reference | 720 × 720 line-arrow board crop |
|---:|---|---|
| 1 | <a href="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png"><img src="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png" width="180" alt="Supplied Game screen reference"></a> | <a href="line-arrow-level-01-720-square.png"><img src="line-arrow-level-01-720-square.png" width="180" alt="Level 1 line-arrow board crop"></a> |
| 12 | <a href="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png"><img src="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png" width="180" alt="Supplied Game screen reference"></a> | <a href="line-arrow-level-12-720-square.png"><img src="line-arrow-level-12-720-square.png" width="180" alt="Level 12 line-arrow board crop"></a> |
| 27 | <a href="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png"><img src="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png" width="180" alt="Supplied Game screen reference"></a> | <a href="line-arrow-level-27-720-square.png"><img src="line-arrow-level-27-720-square.png" width="180" alt="Level 27 line-arrow board crop"></a> |
| 36 | <a href="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png"><img src="../screens/Exit%20Vector%20-%20Game%20%28game-toy%29%20screen.png" width="180" alt="Supplied Game screen reference"></a> | <a href="line-arrow-level-36-720-square.png"><img src="line-arrow-level-36-720-square.png" width="180" alt="Level 36 line-arrow board crop"></a> |

| Screen | 720 × 1280 | 1080 × 2400 | 1440 × 3200 |
|---|---|---|---|
| Splash | [PNG](splash-720x1280.png) | [PNG](splash-1080x2400.png) | [PNG](splash-1440x3200.png) |
| Home | [PNG](home-720x1280.png) | [PNG](home-1080x2400.png) | [PNG](home-1440x3200.png) |
| Game | [PNG](game-720x1280.png) | [PNG](game-1080x2400.png) | [PNG](game-1440x3200.png) |
| Pause | [PNG](pause-720x1280.png) | [PNG](pause-1080x2400.png) | [PNG](pause-1440x3200.png) |
| Level complete | [PNG](complete-720x1280.png) | [PNG](complete-1080x2400.png) | [PNG](complete-1440x3200.png) |
| Out of moves preview | [PNG](fail-720x1280.png) | [PNG](fail-1080x2400.png) | [PNG](fail-1440x3200.png) |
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
