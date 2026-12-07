# Exit Vector implemented UI captures

Generated from the current Godot 4.7.2 source on 2026-12-07 with
`tests/capture_layouts.gd`. The desktop Vulkan screenshots cover 13 screens at
three portrait sizes. They are visual review artifacts, not Android device
captures or release evidence.

This pass refreshes all 39 captures after the Soft Toy redesign and polish
changes. Arrow Hunt frames its shape to 90% of the play area while retaining the
projected tile-size minimum: the 300-level report measured at least 101.8 px at
720 × 1280 (152.7 px at 1080 wide and 203.6 px at 1440 wide). The daily preview
sits in a rounded card, fills about 85% of its preview area, and shares a width
with the elbow summary card; its played total is shown as a stat. The HUD omits
the hidden Assist slot, keeps Reset on one line, and spaces the out-of-moves
choices by 16 px with a centered caption. Home icon buttons and HUD round
controls share the 104 px size, 34 px icons, and 22 px labels. The full
300-level tile-size report remains available from the capture harness.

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
