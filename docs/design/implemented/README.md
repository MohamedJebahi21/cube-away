# Exit Vector implemented UI captures

Generated from the current Godot 4.7.2 source on 2026-12-07 with
`tests/capture_layouts.gd`. The desktop Vulkan screenshots cover 13 screens at
three portrait sizes. They are visual review artifacts, not Android device
captures or release evidence.

This pass refreshes all 39 captures after the Soft Toy redesign fixes. The
Arrow Hunt board now uses the level-based arrow curve, frames its shape between
the HUD and bottom controls, and keeps projected tiles at least 96.9 px wide at
720 × 1280 across the 300-level capture report. The screenshots also reflect
content-sized pause, completion, failure, and tutorial overlays; the optional
Assist control; 104 px round controls with 34 px icons and 22 px captions; cocoa
level-map shape labels; and the daily puzzle preview filling its card.

The harness uses an isolated save fixture: Arrow Hunt level 27 and Classic
level 58 are unlocked, while recorded stars and daily history remain at their
fresh-profile values. Pause, completion, failure, and tutorial overlays are
opened through the live HUD for display. The failure view is a synthetic HUD
preview; normal blocked taps are separately exercised by the Challenge rules
test to reach the out-of-moves condition.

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
