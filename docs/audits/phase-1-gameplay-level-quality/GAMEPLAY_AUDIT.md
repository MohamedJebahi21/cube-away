# Cube Away — Gameplay Audit

**Audit:** Phase 1 — independent gameplay and level quality  
**Date:** 2026-12-01  
**Scope:** Source, scenes, tests, campaign catalog, existing technical reports, and recorded QA output. This is a static/read-only audit apart from these requested reports.

## Executive verdict

The rule engine is clear and internally consistent, and it has a useful casual puzzle loop: inspect the arrow, find an open ray to the board edge, and remove the cube. The campaign is validated and deterministic. The code does not, however, establish that the 100 levels are enjoyable or that difficulty increases in a way players will feel.

The largest player risks are touch/UI event ownership, a very high touch drag threshold, and the arrow badge disappearing from view when the camera is underneath the board. The largest design risk is that every legal move is safe and the level can always be completed; blind probing costs time but cannot create a bad state. The current evidence supports a well-built casual prototype, not yet a commercially validated puzzle campaign.

**No P0 defect was proven by this source review.** Two P1 interaction/product risks and several P2 issues need targeted reproduction or playtesting before they can be called verified player failures.

## Gameplay path inspected

1. `GameManager._ready()` wires input, board, HUD, audio, progression, and saved settings, then loads a level (`scripts/game/game_manager.gd:30-52`).
2. `LevelCatalog.get_level()` returns a copied cached definition or builds one, applies horizontal exits and structural metadata (`scripts/core/level_catalog.gd:24-41,91-99`).
3. `Board.build()` creates one `CubeView` per cube, starts staggered visual entrances, and leaves the colliders live (`scripts/game/board.gd:22-39`).
4. `TapOrbitInput` classifies touch, drag, and pinch; `GameManager._cell_at_screen()` raycasts layer 1 to identify the hit cube (`scripts/input/tap_orbit_input.gd:44-61,108-161`; `scripts/game/game_manager.gd:209-220,300-322`).
5. `Board.request_remove()` asks `PuzzleGrid` to decide legality before updating visuals or counters (`scripts/game/board.gd:66-91`). A clear cube is removed from logical state before its animation; a blocked cube is kept and animated toward the first blocker.
6. Clearing the board records progression, records, and achievements, then displays a completion overlay (`scripts/game/game_manager.gd:268-288`; `scripts/ui/hud.gd:172-242`).

## Verified strengths

- `PuzzleGrid` is the sole authority for blocker checks and state mutation. A blocked or missing cube does not mutate occupancy (`scripts/core/puzzle_grid.gd:60-91`).
- Cube legality is based on the first occupied cell on the exit ray; empty cells do not block. Level bounds remain fixed after removals.
- Campaign exits are horizontal X/Z directions; the visual arrow and flight vector use the same cube exit (`scripts/core/campaign_level_builder.gd:162-190`; `scripts/game/cube_view.gd:139-159`; `scripts/game/board.gd:66-91`).
- Blocked feedback uses the authoritative blocker, moves up to safe contact distance, restores the original position/material, and is guarded against replaying on the same cube (`scripts/game/cube_view.gd:238-282`).
- The HUD gives immediate blocked and missed-tap explanations. The journal clearly marks the daily puzzle optional and states there is no timer or penalty (`scripts/ui/hud.gd:127-161,581-623`).
- The five hand-authored starting layouts are connected by face adjacency. This was checked by extracting their source cell lists and running a simple six-neighbor connectivity calculation during this audit; it was not a Godot runtime test.
- Daily play preserves campaign position in the recorded smoke test; local records and achievement thresholds have a separate rule module (`scripts/game/game_manager.gd:247-266`; `scripts/core/player_records.gd:15-56`).

## Prioritized gameplay findings

### [P1] Native touch is not scoped to the active HUD/overlay

**Location:** `scripts/input/tap_orbit_input.gd:44-52,108-139`; `scripts/ui/hud.gd:410,485,628`; `scripts/game/game_manager.gd:209-220`  
**Evidence:** Every screen touch enters `_input()` and can emit `tap_requested` on release. The handler does not check whether the touch began over a `Control`, whether the completion/journal/selector overlay is open, or whether a UI control claimed the gesture. The overlays set `mouse_filter = MOUSE_FILTER_STOP`, but that does not prevent a node's earlier `_input()` callback from running. The emitted board tap is handled before the later GUI event path.  
**Player impact:** A touch intended for a HUD button or an overlay may also select the cube behind it or rotate the camera. This risks unintended removals and makes menus feel unreliable. The code path is confirmed; whether a particular Android build produces a visible double-action needs an engine/device reproduction.  
**Recommendation:** Give each gesture one owner. Exclude touches that start on interactive UI, and suppress board interaction while a modal overlay is active. Test presses, drags, and releases on every HUD button and overlay while cubes sit underneath.  
**Automated verification:** Yes: dispatch native touch events at HUD and overlay coordinates, assert the intended control fires once, and assert board count/camera remain unchanged.  
**Human/device verification:** Yes, on Android with touch-to-mouse emulation enabled.

### [P1] Camera arrow information is unavailable from the underside

**Location:** `scripts/game/cube_view.gd:113-159`; `scripts/camera/orbit_camera.gd:14-15,40-48`; `tests/test_gestures.gd:102-111`  
**Evidence:** Each badge is placed flat on the cube's top face. The camera pitch is allowed to reach ±89°, and the gesture suite explicitly confirms looking underneath the board. From below, the top-facing arrow is on the far side of the cube and cannot be read.  
**Player impact:** The player can orbit to inspect or tap from below but loses the directional information needed to decide which cube is removable. This is a mismatch between the camera's permitted range and the puzzle's only move cue.  
**Recommendation:** Either keep the camera in a range where top badges remain readable, or provide a second, non-occluded direction cue when the top face is hidden. Avoid a cue that floats independently from the cube or disagrees with its exit direction.  
**Automated verification:** Partly: test cue visibility/orientation under camera pitch and yaw in a rendered scene. Source-only geometry can prove the badge is top-mounted, not its exact readability threshold.  
**Human/device verification:** Yes: inspect at shallow, edge-on, and underside angles on a phone.

### [P1] The core rules make every legal choice safe, limiting strategic stakes

**Location:** `scripts/core/puzzle_grid.gd:60-91`; `scripts/game/board.gd:66-91`; `scripts/core/campaign_level_builder.gd:162-190`; `scripts/core/level_01.gd:1-11`  
**Evidence:** A successful action only deletes occupancy. That can make another ray clearer, never more blocked. All generated exits descend a layer-specific signed X/Z potential, and the levels are solver-cleared. There is no timer, resource, failure state, or move penalty. The introductory level's own source comment states that nothing can deadlock.  
**Player impact:** Experimenting is safe and blocked taps teach the player what is in the way. That supports a relaxed untangling game, but it also means players do not need to plan a move order to avoid a future failure; they can probe cubes until the board empties. This is a product-position risk, not a rules bug.  
**Recommendation:** First test the intended relaxed experience with new and experienced puzzle players. Measure whether they scan and predict routes or simply tap until feedback reveals a move. If deeper reasoning is desired, design a small set of explicitly authored challenge levels with meaningful choices, then validate them before expanding the generator. Do not add timers or failure penalties by default.  
**Automated verification:** Yes for the invariant that removals never add blockers and all reachable states can clear; no for enjoyment or perceived depth.  
**Human/playtest verification:** Required.

### [P2] Touch input trades camera responsiveness for a very broad tap window

**Location:** `scripts/input/tap_orbit_input.gd:17-20,108-161`; `tests/test_gestures.gd:153-182`  
**Evidence:** Native touch remains a tap through 90 viewport pixels and 1,200 ms. A single-finger drag does not rotate until it crosses 90 pixels; when it crosses, only that event's `relative` delta is sent to the camera, so earlier movement is discarded. The tests explicitly assert a 70-pixel drift still taps and exercise a 130-pixel drag, but do not exercise gradual threshold crossing or a drag that starts on a HUD control.  
**Player impact:** Short drags can feel ignored before the camera starts moving, and a long/slow tap can select the original press target after substantial drift. This directly threatens the game's core rotate-and-inspect action.  
**Recommendation:** Use a smaller platform-appropriate gesture slop, accumulate movement while a tap is pending, and apply the accumulated delta once the gesture is unambiguously a drag. Preserve the original press point for a true tap. Test just below/above the threshold and across different viewport scales.  
**Automated verification:** Yes for event sequences and camera delta accounting.  
**Human/device verification:** Required for tuning physical feel and Android coordinate scaling.

### [P2] Intro visuals can be tiny while their full-size colliders are already selectable

**Location:** `scripts/game/board.gd:30-39`; `scripts/game/cube_view.gd:207-215,238-249,284-300`  
**Evidence:** Board construction starts staggered scale-in animations while the scene collider is already active. The largest board can stagger entrances over 0.85 seconds; each entrance takes another 0.30 seconds. A successful tap or blocked response cancels the intro and restores the visual to full size.  
**Player impact:** During the opening moment, a player may select a cube that is still nearly invisible, or see it pop to full size when the response starts.  
**Recommendation:** Either make cubes selectable only once their entrance is visible, or make the entrance short/simultaneous enough that the board is ready before interaction.  
**Automated verification:** Yes: tap a late-stagger cube before/after its visible entrance and assert input matches visible geometry.  
**Human/device verification:** Helpful for confirming whether the entrance delay is noticeable on real hardware.

### [P2] First-run rules are a static sentence rather than a demonstrated interaction

**Location:** `scripts/ui/hud.gd:392-404`; `scripts/core/level_01.gd:1-11`  
**Evidence:** The initial instruction is “Follow an arrow to an open edge to clear a cube.” There is no tutorial step, highlighted example, or explicit explanation that occupied cubes along that straight direction block movement. A blocked tap provides the explanation after the player discovers it.  
**Player impact:** The objective is present but the key rule is learned by trial and error. A new player may not know how to interpret the badge or whether to rotate the board.  
**Recommendation:** Add one optional, skippable first-level teaching beat that points to one clear arrow and then demonstrates a blocked arrow and its blocker. Keep the normal campaign free of repeated tutorial interruptions.  
**Automated verification:** Tests can verify the tutorial state and skip/continue transitions.  
**Human/playtest verification:** Required to confirm comprehension and that the teaching beat is brief.

## Experience notes

- **Blocked feedback:** The explanatory text is specific, and the cube returns. The sequence totals about 0.68 seconds (0.22 slide + 0.22 hold + 0.24 return) before its animation guard clears. This may make repeated probing feel slow, but that needs playtesting.
- **Successful removal:** A cube flies along its exit vector; distance is calculated from the level bounds. This is satisfying if the badge stays readable while inspecting.
- **Completion/progression:** Completion and chapter copy are present. Level transitions are immediate scene rebuilds; no transition/loading state is implemented. Whether that feels abrupt is not established by source.
- **Daily/journal:** Optional and non-punitive, with basic completion records and thresholds. These features support replay but do not fix a weak core challenge curve.
- **Audio/haptics:** Source calls exist, but quality, timing, mute/background behavior, and device feel were not tested during this audit.

## Test evidence and limits

No Godot test command was executed in this audit. Existing stored QA logs from the prior implementation phase report passing puzzle/campaign/player-record, scene smoke, gesture, and 300 synthetic tap-stress tests. These are prior-run records, not a fresh independent test run. They do not cover touch-to-GUI arbitration, gradual 90 px drags, or the first-frame collider/intro mismatch. No Android device or emulator test was performed in this audit.
