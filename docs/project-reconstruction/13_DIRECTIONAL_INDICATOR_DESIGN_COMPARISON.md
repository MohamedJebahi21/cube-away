# Directional Indicator Design Comparison

**Status:** Read-only design audit; no gameplay or rendering implementation was changed.  
**Engine baseline:** Godot 4.7.2.  
**Decision:** Prototype the hybrid approach first, but do not approve it for release until it passes the visibility, overlap, and device checks below.

## Finding

The current top-face arrow is correctly mapped to each campaign cube's horizontal exit direction, but a top-face-only cue cannot remain visible throughout the supported camera range. It is edge-on near the horizon, faces away from the camera from below, and is covered by cubes above it. A camera-projection rotation helper cannot solve those line-of-sight failures.

The strongest candidate to prototype is **E, a hybrid cue**: keep the top arrow as the normal cue, add a small direction marker to exposed vertical faces, and use a screen-facing fallback only when a cube that can be acted on has no sufficiently visible cue. This avoids permanent billboards on every cube, but it is only a hypothesis. On dense levels, fallback labels may overlap; if they do, the design must change rather than hide or weaken the direction cue.

## Evidence from this project

- [OrbitCamera](../../scripts/camera/orbit_camera.gd) allows pitch from −89° to +89° and does not clamp yaw. Negative pitch views the board from above; positive pitch views it from below.
- [CubeView](../../scripts/game/cube_view.gd) places a fixed, flat arrow on the top face. It uses shared opaque materials and meshes, which keeps the current cue inexpensive and visually consistent.
- [Directions](../../scripts/core/directions.gd) maps the four horizontal campaign directions to world-space arrow orientations. Its projection-aware helpers are not used to build the production badge. Rotating the badge in its face plane cannot reveal an occluded face.
- [CampaignLevelBuilder](../../scripts/core/campaign_level_builder.gd) keeps exits horizontal. A read-only enumeration of the 100 catalog levels found 7,120 cubes and no vertical exit directions.
- A read-only geometry scan found a same-column upper cube above **5,239 of 7,120 cubes (73.6%)** across the campaign. Every level contains at least one vertical stack.
- The densest sampled level is **Level 100 — Layered core 04**: 121 cubes in 5×5×5 bounds, with 96 cubes (79.3%) having another cube above in the same column. The mockup uses its actual cells, directions, and palette indices.
- [Project display settings](../../project.godot) specify a 1280×720 landscape base viewport and `expand`; [main.tscn](../../scenes/main.tscn) sets the camera FOV to 42°. The arrow itself has fixed world dimensions and no viewport-height scaling.
- The existing arrow-visibility assertion in [test_gestures.gd](../../tests/test_gestures.gd) remains unchanged. It checks the pitch-range assumption, not visual visibility at every yaw, depth, or resolution.

### Occlusion interpretation

At a near top-down view, the upper cube occupies the same screen footprint as the lower cube's top badge. A lower cube may become visible from an oblique view or as blockers are removed, but the top arrow is still not guaranteed to be visible whenever the cube itself can be seen and selected. This is why the acceptance condition must be based on **visible, actionable cubes**, not only on whether the cube exists in the level.

Near a level camera angle, the top face becomes a thin strip. In a below-board view, it faces away. Additionally, when a horizontal exit points nearly along the camera's line of sight, its projected arrow length approaches zero. The player then needs a cue that does not rely only on a projected 3D arrow.

## Visual comparison on actual level geometry

![Five directional cue concepts shown on the same actual Level 100 geometry. This is a diagrammatic SVG mockup, not an in-engine screenshot or a performance result.](13_DIRECTIONAL_INDICATOR_DESIGN_COMPARISON.svg)

The amber outline marks one real five-cube vertical column in Level 100. In the side and hybrid concepts, the direction labels are schematic screen-facing overlays used to show the layout pressure; they are not implemented game visuals. The comparison keeps the level geometry constant so the trade-offs come from the cue treatment.

| Approach | Potential benefit | Failure mode on real levels | Cost and interaction risk |
| --- | --- | --- | --- |
| **A. Existing top-face arrow** | Small, familiar, clear at the default elevated view; current shared meshes/materials are inexpensive. | Fails at shallow and below-board angles; stacked cubes hide lower top faces; projected cue shrinks with zoom and short viewports. | Lowest rendering and interaction cost. It remains the baseline, not an all-angle solution. |
| **B. Multi-face indicators** | A visible side face can keep a cue available at low camera angles. | Neighboring cubes cover side faces too. Interior cubes in a dense block have no exposed side face; duplicating cues on many faces can clutter the silhouette. | More geometry/material work. Keep indicator meshes non-colliding; avoid per-face interactive controls. |
| **C. Camera-facing indicators** | Screen-facing glyphs avoid top-face foreshortening and can use a minimum pixel size. | A billboard attached close to a cube is still hidden by an upper cube. Raising or offsetting every billboard exposes it but causes overlap and weakens the visual connection to its cube. | Potentially one extra visual instance per cube. A HUD overlay must ignore pointer input so cube raycasts remain authoritative. |
| **D. Cube-edge cues** | An edge stripe or corner tag can become a compact, coherent visual language and need not occupy the top face. | Edges between adjacent cubes can be buried; interior cubes have few exposed edges. Edge position alone may not identify one of four exits without a learned legend. | Could be low cost if included in a shared mesh; directional semantics and contrast need user testing. |
| **E. Hybrid** | Retains the recognizable top arrow, gains side-face coverage, and can reserve a readable fallback for cases the geometry cannot show. | Fallback labels can collide on Level 100; a fallback that appears only after a tap would not meet the pre-tap readability requirement. | Highest coordination complexity. Use a shared atlas/instanced geometry where practical and keep fallback overlays non-interactive. |

### Reference concepts

The five external images supplied with the brief are useful visual references for the concept families. They are not evidence that a design will work with Cube Away's camera, level density, or touch interaction.

- A — [Tap it 3D: Tap blocks out](https://images.openai.com/static-rsc-4/9LV8XhLXbqgKEkmLv4KyQJCbPLK3ok3reNEhTWFGWgZv9ccrrJDrVUO_9isRwpNQr3GnMPDa_K_F1EK93w1kD_ZPQNXOb6i2CUqYqVQslx5IWNKUetHxYib5US-TPkiaC35i68l0Op-h8qQIRtCKGwq10y9MsDHjrb0zoFItOt4?purpose=inline)
- A — [Tap It Away 3D](https://images.openai.com/static-rsc-4/KrIMlJ68mCCDVtaDNJWCcepJSHI_xkCd1F2csbkYLcSP5sxwE0tS15duxxQptx5mJMwua0-qIivQU13ArjWZdSZpSf2zPof7Kb7t2t340tm_PoKHDJprRVSwhYeHPgI5R6PXFs040Z5hqcAXhlYZ4X5KWw3zGR7rwsCw_Cz22KU?purpose=inline)
- B — [cubedise 2](https://images.openai.com/static-rsc-4/p31l3oSAV2eqIynKyvtw4wYmCZvbQCDnTkjLr23EyTCbGCG9KTc3ed45OGd5POPgCApyG2wPrTe1p_lPY773rmnw1_Ka6nbdZixhDGhvrTbJboRv5Rz63luQ7t0U4iiZ-XRMZk3znV2tULGhUc9BeLBa73eEBeZLrV2wG2H36i0?purpose=inline)
- C — [Arrow Puzzle 3D: Arrows Out](https://images.openai.com/static-rsc-4/-BX1lKmnCmQMsSwzPxMoAzP_n94Aqm2VKa5YMuZZ9foB3w-czkMwQ8nGjeWyC7_VDD9rrwX1OJ2NIyhfo6uDNENieRCrti6EbGGWLRuzMum-s9qDLPlmYNEk2EGeWYtB5PwB0XDbsspcvb5Bfao3TN4YlX6XwpNUeQ9Dw7fzP_A?purpose=inline)
- D — [Tap Away 3D: Block Cube Puzzle](https://images.openai.com/static-rsc-4/dhjOyabPjLSkOUSkjO_KusSNwt4T5WuybeRQ1BDejOGwsd4yCOv7Jk1m89NCo7TLWkz0HsjD2xvRPQ5ppkHWiVsrCu39jg-UZBkH_hQIn8t_8NUV925LG5uatiXhC3lkal0JWnoYZgK2ZXWeVDlDTe1VR-MmKbvOkoEi6veZQQA?purpose=inline)

## Camera and resolution evaluation matrix

These are proposed coverage points for the next prototype review. They have not been rendered on physical devices in this audit.

| Dimension | Proposed coverage |
| --- | --- |
| Campaign geometry | Level 1 as a sparse baseline; Level 83 (82/104 cubes stacked by a higher same-column cube); Level 100 (96/121); include actual cubes that can be selected from a visible side while their top badge is hidden. |
| Camera yaw | 0° through 330° in 30° steps, plus 15°/45° diagonals for arrow-to-camera alignments. |
| Camera pitch | −89°, −82°, −60°, −46°, −30°, −15°, −5°, 0°, +5°, +15°, +30°, +46°, +60°, +82°, +89°. Negative is above-board; positive is below-board. |
| Camera distance | Minimum 4.6; default 5.9; one representative framed distance; maximum 14.0. |
| Viewport height | 360, 480, 720, and 1080 logical/rendered pixels. Record the actual viewport size used for each capture. |
| Landscape aspect | 4:3, 16:9, 19.5:9, and 21:9 at each selected height. |
| Direction and palette | All four horizontal exits, across all six cube colors; include arrows aligned toward and away from the camera. |

The mockup cannot establish pixel size, z-buffer behavior, or frame cost. The next prototype should capture the actual Godot scene at the matrix points and record each cue's projected width/height in pixels, screen-space overlap, and whether the cube can be ray-selected. Treat cues below 16 px in their short dimension as a review flag for the prototype; this is a project review threshold, not a general accessibility standard.

## Recommendation and fallback

Prototype **E, the hybrid approach**, first. Keep the current top arrow where it works, add direction cues to exposed side faces, and use a compact screen-facing fallback only for cubes that are visible and actionable while their primary cue fails an occlusion or minimum-size check. The fallback must display a direction-specific glyph or label, remain visibly anchored to its cube, and never intercept the tap. Do not show duplicate fallback labels indiscriminately across every cube.

This approach addresses the three independent failures with the least permanent visual duplication. The cost is that its visibility fallback needs collision-aware placement and a clear suppression rule. The Level 100 mockup shows why that rule must be validated: five stacked labels are already busy, and a dense board has many more candidate cues.

**Fallback if E is too crowded:** prototype B with a top badge plus direction markers only on exposed vertical faces, then re-run the actionable-cube visibility matrix. If any visible/selectable cube has no legible cue, B does not pass; retain a compact, explicit direction label in the fallback rather than shipping an invisible arrow. Do not remove or weaken the existing assertion to make the suite green.

## Small implementation plan (not started)

1. **Build a temporary visual prototype:** add behind a development-only toggle; leave level data, exit rules, save handling, and camera limits unchanged.
2. **Measure cue visibility:** enumerate real cube positions at the matrix points; report projected cue size, z-occlusion, and overlap with nearby cues. Include at least one lower cube that remains ray-selectable while its top badge is hidden.
3. **Measure interaction and cost:** confirm every cue is non-colliding and pointer-transparent; compare draw calls and frame time on Level 100 against the current baseline.
4. **Review actual renders:** capture the same levels and angles at 360p, 480p, 720p, and 1080p heights across the landscape aspect set; check the six palette colors and all four exits.
5. **Run a direction-identification playtest:** ask players to name the exit direction before tapping representative cubes. Record wrong answers and hesitation, not only whether the puzzle can be cleared.
6. **Decide after evidence:** accept E only if it stays legible without cue collisions or intrusive overlays. Otherwise compare the B fallback and revise the visual language before production implementation.

## Scope and verification

This deliverable adds only the report and its SVG mockup. No game source, camera limit, level definition, or test assertion was modified. A temporary Godot read-only catalog scan exported the Level 100 cells, direction enums, and palette indices for the mockup; the export and renderer were kept outside the project. The SVG is a diagrammatic visualization, not a screenshot or a runtime/performance benchmark. No Android device validation was performed.
