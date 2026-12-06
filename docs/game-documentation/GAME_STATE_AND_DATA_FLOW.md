# Game State and Data Flow

## State ownership

| State | Owner | Lifetime / persistence |
|---|---|---|
| Current level index, highest unlocked index | `GameManager` | In memory during session; saved in `user://progress.cfg` |
| Level metadata, fixed bounds, initial cube definitions | `LevelDefinition` from `LevelCatalog` | Rebuilt whenever a level starts; definitions are deterministic |
| Occupied cells and remaining count | `PuzzleGrid._cells` | Authoritative during a level; reset from level data on restart/reopen |
| Cube node position, hover, intro/removal/block animation | Individual `CubeView` | Presentation-only transient state; not saved |
| Selected cube | No persistent selected-cube field | Tap resolves a cell and immediately requests a move; selection feedback is hover/warning only |
| Camera yaw/pitch/distance | `OrbitCamera` | In memory; not saved. Reset to defaults/level framing by HUD action |
| Touch state and pending gesture | `TapOrbitInput` | Transient per gesture; cleared on level start by `reset_gesture()` |
| Sound/haptics/reduced-motion preferences | `AudioManager`, `Board`, `OrbitCamera`, and `SaveManager` | Loaded at startup and persisted on toggle |
| Completion overlay and HUD counters | `HUD` | Derived from the live board; reset when a level starts |
| Current difficulty sky colors | `WorldEnvironment` `ShaderMaterial` | Applied from level metadata at start; not saved |
| Arrow Hunt occupancy and removals | `ArrowHuntGrid` | Authoritative during a run; deterministic generated level plus removed-arrow ID snapshot in `user://progress.cfg` |
| Arrow Hunt move count and run mode | `ArrowHuntMode` | Persisted with the active run; restored on relaunch. Camera orientation and gesture positions remain transient |
| Arrow Hunt unlocked level, stars, Zen preference, selected style | `SaveManager` | Saved locally in `user://progress.cfg` |

`project.godot` gives `user://` the stable custom directory name `exit_vector`. On first load, `SaveManager` looks for the previous project-title-based `progress.cfg` (or its backup) and migrates it into the new directory without deleting the original. Android backup is enabled by both export presets; it follows Android platform/account settings and is not a game-operated cloud-sync service.

## Tap-to-resolution trace

```mermaid
sequenceDiagram
  actor Player
  participant Input as TapOrbitInput
  participant GM as GameManager
  participant Camera as OrbitCamera/Camera3D
  participant Board
  participant Grid as PuzzleGrid
  participant View as CubeView
  participant HUD

  Player->>Input: touch down/up (or mouse press/release)
  Input->>Input: classify tap vs drag/pinch
  Input-->>GM: tap_requested(screen_position)
  GM->>Camera: project_ray_origin + project_ray_normal
  GM->>Board: raycast layer 1 through physics world
  Board-->>GM: CubeView.cell() or no hit
  alt no cube hit
    GM->>HUD: show_missed_tap_feedback()
  else cube hit
    GM->>Board: request_remove(cell)
    Board->>Grid: try_remove(cell)
    alt path is clear
      Grid->>Grid: erase occupied cell
      Board->>View: fly_out(exit_vector)
      Board-->>GM: cube_removed(cell, remaining)
      GM->>HUD: set_counts(remaining, total)
      opt no cubes remain
        Board-->>GM: cleared()
        GM->>GM: save unlock/progress; play completion feedback
        GM->>HUD: show_complete(...)
      end
    else blocked by first occupied cell
      Grid-->>Board: BLOCKED; occupancy unchanged
      Board->>Grid: find_blocker(cell)
      Board->>View: play_blocked(blocker world position, direction)
      GM->>HUD: show_blocked_feedback()
    end
  end
```

## Level start and restart

At startup `GameManager._ready()` constructs `AudioManager` and `AdManager`, connects signals among `TapOrbitInput`, `Board`, and `HUD`, then calls `SaveManager.load_progress()`. `_start_level()` fetches the definition, calls `validate()`, falls back to Level 1 if needed, rebuilds the board, frames the camera, updates the shader and HUD, hides completion, resets any input gesture, and clears hover state.

`_restart_level()` rebuilds the same definition and resets the camera. It does not restore an intermediate board snapshot because none is persisted. `Board.build()` reconstructs `PuzzleGrid` from the level's original `GridCube` array.

## Completion, advance, and persistence

When the last successful request leaves `remaining_count() == 0`, `Board.cleared` fires after `cube_removed`. `GameManager._on_board_cleared()` raises the highest unlocked index by one if another level exists, saves current/highest values, plays completion sound/haptics, detects whether the just-finished index ends a 20-level chapter, displays the appropriate HUD overlay, and calls the ad adapter. The adapter returns immediately while ads are disabled.

The current index remains the completed level until Next is pressed. Next increments and saves current/highest. On app reopen, the saved current level is reconstructed from scratch; there is no per-cube completion persistence.

## Arrow Hunt flow

`ArrowHuntMode._load_level()` asks `ArrowHuntGenerator` for deterministic level content, creates an `ArrowHuntGrid`, and restores validated removed-arrow IDs, move count, and mode when a matching run snapshot exists. A daily snapshot resumes only for the same UTC date. Successful removals persist after the grid changes and before animation begins, and app pause/focus loss/window close also saves. Restarting, completing, or changing mode clears the snapshot. `ArrowHuntGrid.restore_removed_ids()` rejects IDs that do not belong to the generated level. A screen tap is resolved to an arrow id by `ArrowHuntPicking`; the grid decides whether the arrow path is clear. On success the model changes first, then the renderer updates and a pooled view animates out. A blocked selection returns the first blocking sweep and the coordinator plays a bounce/feedback response. The clear-move accessibility action chooses from `ArrowHuntGrid.free_arrows_sorted()` and follows the same `_try_remove()` path.

Arrow Hunt progression, Zen/challenge preference, and cosmetic style selection share `SaveManager`'s local configuration file but remain under Arrow Hunt-specific keys. The logical campaign level index is not reused as Arrow Hunt progression.
