# 3D Rendering

## Engine and scene setup

The project is Godot 4.7.2, GDScript, with `config/features` including `4.7` and `Mobile`; `project.godot` selects the Mobile renderer. `scenes/main.tscn` is the entry scene. Its root `Main` runs `scripts/game/game_manager.gd` and contains `WorldEnvironment`, two directional lights, `Board`, `CameraRig/Camera3D`, `InputController`, and the `HUD` CanvasLayer instance.

The scene has no floor or ground mesh. This is intentional: a fixed Y floor intersected low cube rows on vertically larger levels. The background is a sky shader, not a world floor.

## Coordinates, geometry, and occlusion

Logical cells are integer `Vector3i` coordinates. The inclusive bounds center is calculated by `Board._compute_center()`. `Board.cell_to_world()` places cell centers on a 1.0-unit lattice. Cube visual size is 0.99 units with a 0.018 bevel, leaving a narrow nominal gap between adjacent cubes. The mesh is a watertight chamfered `ArrayMesh` produced by `CubeMesh.beveled()`, cached by size/bevel, with flat polygon normals.

`scenes/cube.tscn` gives each cube a `StaticBody3D` on collision layer 1 and a 0.99-unit `BoxShape3D`; collision mask is zero because these shapes are used for ray picking, not rigid-body simulation. The body mesh is opaque and depth-tested by the engine's normal 3D rendering path. Overlapping geometry is occluded by depth. The puzzle does not use transparent cube surfaces or reveal internal geometry.

Each `CubeView` builds a `Visual` node, a beveled body mesh, and a white top-face direction badge. The badge is a thin cylinder plus a flat arrow assembled from box/prism meshes. Body material is per-cube because its albedo changes on hover; the body mesh is shared. Disc/arrow materials and mesh primitives are static caches. The default palette has a single light tone, so every cube shares one body colour; the optional high-contrast palette maps `palette_index` onto a stronger set.

## Materials, lighting, and shadows

The body material sets alpha to 1, `TRANSPARENCY_DISABLED`, per-pixel shading, roughness 1, metallic 0, `SPECULAR_SCHLICK_GGX`, disabled emission at rest, and no rim. Hover brightens albedo slightly. Blocked feedback leaves the body untouched and temporarily swaps the selected cube's direction-arrow material for the red blocked material; the idle arrow material is restored afterwards. The badge disc and dark arrow are unshaded, roughness 1, metallic 0, specular-disabled, and transparency-disabled; the disc has a small emission contribution for contrast. Arrow meshes do not cast shadows.

`KeyLight` is a warm directional light with shadows, modest blur, and a 32-unit shadow distance. `FillLight` is a cool, shadowless directional light. The environment provides ambient light and ACES tone mapping. Note that unshaded cube bodies do not receive this lighting, so they remain flat, reliable colors rather than gaining physically shaded faces.

## Camera and selection rendering

`CameraRig` rotates around the board; the child `Camera3D` uses a 42-degree FOV and sits on local +Z. `OrbitCamera.frame_bounds()` computes a conservative distance based on all level dimensions. Ray picking originates from `Camera3D.project_ray_origin()` and `project_ray_normal()` at the pointer position; the ray extends 500 units and intersects only layer 1. Because colliders follow each `CubeView` root, top, side, or bottom camera views can select exposed cube surfaces. Occluded cubes remain unpickable until visible.

The arrow is fixed in cube-local space with `Directions.badge_yaw()` for the four horizontal axes. It does not rotate with the camera independently; its projected appearance changes naturally as the camera orbits. `Directions.badge_yaw_at_camera_point()` and related projection helpers exist, but the current `CubeView._build_exit_badge()` path uses `badge_yaw()`, not the camera-projection helper. Do not describe the runtime badge as using a per-frame perspective solver.

## Background and HUD effects

`shaders/orbit_sky.gdshader` calculates zenith-to-horizon-to-nadir color interpolation from view direction and adds a soft azimuthal arc. `GameManager._apply_level_background()` updates four shader uniforms (`zenith_color`, `horizon_color`, `nadir_color`, `arc_color`) to one fixed cool palette. It is a single procedural sky, not a set of level images, and it does not vary by difficulty.

`HUD._build_vignette()` adds `shaders/vignette.gdshader` as a full-screen transparent `ColorRect` behind interface content. It uses screen UV distance and smoothstep to darken the edges. The HUD is a `CanvasLayer` and does not cover the gameplay input globally; its controls have their own mouse filters.

## Rendering cost and known limits

The main mesh is cached and repeated primitive badge meshes/materials are reused, avoiding per-cube geometry generation. However, each cube still creates multiple `MeshInstance3D` nodes (body, disc, arrow shaft, arrow head) and a physics body/collider. At 121 cubes this is several hundred draw/scene objects; no GPU instancing, LOD, or profiling report exists. Maximum-level performance on representative Android hardware has not been measured. The current Samsung gameplay check confirms the scene renders and the blocked arrow flash, but it is not a frame-time benchmark.
