class_name TestFacetedShapes
extends RefCounted
## Comprehensive unit tests for faceted polyhedral shapes (Phase 2).

const FACETED_BUILDER := preload("res://scripts/core/arrow_hunt_faceted_builder.gd")
const PICKING_SCRIPT := preload("res://scripts/core/arrow_hunt_picking.gd")
const ARROW_FRAMING := preload("res://scripts/camera/arrow_hunt_framing.gd")


static func run() -> Array[String]:
	print("[faceted polyhedral shapes - Phase 2]")
	var failures: Array[String] = []
	_test_all_faceted_recipes_geometry()
	_test_faceted_levels_generation_and_solvability()
	_test_faceted_3d_picking()
	_test_faceted_shape_immutability()
	return failures


static func _test_all_faceted_recipes_geometry() -> void:
	var recipes := [
		{"index": 9, "name": "wedge"},
		{"index": 10, "name": "pyramid"},
		{"index": 11, "name": "triangular_prism"},
		{"index": 12, "name": "gem"},
		{"index": 13, "name": "hexagonal_prism"},
	]
	for r in recipes:
		var shape := FACETED_BUILDER.build_faceted_shape(r.index)
		assert(shape.is_faceted, "shape %s must be marked faceted" % r.name)
		var problems := shape.validate()
		assert(problems.is_empty(), "shape %s has validation problems: %s" % [r.name, str(problems)])
		assert(shape.faceted_regions.size() >= 4, "shape %s must have at least 4 faces" % r.name)
		assert(not shape.mesh_triangles.is_empty(), "mesh of shape %s must not be empty" % r.name)
		assert(shape.mesh_triangles.size() % 3 == 0, "mesh vertices must be triplets of triangles")

		# Verify strict orthonormality and outward orientation of every face
		var center := Vector3.ZERO
		for v in shape.mesh_triangles:
			center += v
		center /= float(shape.mesh_triangles.size())

		for region in shape.faceted_regions:
			assert(region.is_faceted, "region %d must be marked faceted" % region.region_id)
			assert(region.tangent_basis_is_valid(), "tangent basis of region %d is invalid" % region.region_id)
			assert(not region.cells_2d.is_empty(), "region %d must contain cells" % region.region_id)
			var face_centroid := Vector3.ZERO
			for pv in region.polygon_vertices_3d:
				face_centroid += pv
			face_centroid /= float(region.polygon_vertices_3d.size())
			var outward_dot := (face_centroid - center).dot(region.normal_3d)
			assert(outward_dot > 0.0, "normal of face %d must point outward" % region.region_id)

		print("  ok   recipe %s: valid geometry, mesh, and orthonormal bases (%d faces)" % [r.name, shape.faceted_regions.size()])


static func _test_faceted_levels_generation_and_solvability() -> void:
	for level_idx in range(26, 36):
		var level := ArrowHuntGenerator.build_level(level_idx)
		assert(level.shape.is_faceted, "level %d must use a faceted shape" % level_idx)
		var problems := level.validate()
		assert(problems.is_empty(), "faceted level %d has issues: %s" % [level_idx, str(problems)])
		if level.arrows.size() < 20:
			var tile_size := ARROW_FRAMING.projected_tile_size_px(level, Vector2(720, 1280), ARROW_FRAMING.default_orientation())
			assert(tile_size >= ARROW_FRAMING.TILE_MIN_PIXELS, "faceted level %d may reduce density only when its tile reaches 96 px (found %d px)" % [level_idx + 1, roundi(tile_size)])
		else:
			assert(level.arrows.size() <= ArrowHuntGenerator._target_count(level.level_index), "faceted level %d stays within its requested arrow target" % (level_idx + 1))

		# Independent solver verification
		var solve_result := ArrowHuntSolver.solve(level)
		assert(solve_result.solvable, "faceted level %d must be 100%% solvable by construction" % level_idx)
		assert(solve_result.remaining == 0, "all arrows of level %d must be eliminated" % level_idx)
		assert(int(solve_result.get("wave_count", 0)) >= 1, "level %d must clear in at least one wave" % level_idx)
		print("  ok   faceted level %02d (%s): %d arrows, %d waves, 100%% solvable" % [
			level_idx, level.shape.display_name, level.arrows.size(), int(solve_result.get("wave_count", 0))
		])


static func _test_faceted_3d_picking() -> void:
	var shape := FACETED_BUILDER.build_pyramid()
	var regions := shape.faceted_regions

	var south_region: ArrowFaceRegion = null
	for reg in regions:
		if reg.normal_3d.z > 0.5:
			south_region = reg
			break
	assert(south_region != null, "pyramid south region must exist")

	var hit_normal := south_region.normal_3d
	var hit_pos := south_region.local_cell_center(south_region.cells_2d[0])
	var resolved := PICKING_SCRIPT.find_hit_region_3d(regions, hit_normal, hit_pos)
	assert(resolved != null, "find_hit_region_3d must find a region")
	assert(resolved.region_id == south_region.region_id, "find_hit_region_3d must identify exact hit region")

	var perturbed_normal := (hit_normal + Vector3(0.05, 0.05, 0.0)).normalized()
	var resolved_perturbed := PICKING_SCRIPT.find_hit_region_3d(regions, perturbed_normal, hit_pos)
	assert(resolved_perturbed.region_id == south_region.region_id, "3D picking is resilient to slight normal deviations")

	print("  ok   3D picking: exact resolution of inclined planar faces with perturbation resilience")


static func _test_faceted_shape_immutability() -> void:
	var level := ArrowHuntGenerator.build_level(26)
	var initial_triangles_count := level.shape.mesh_triangles.size()
	var initial_bounds_min := level.shape.bounds_min
	var initial_bounds_max := level.shape.bounds_max
	var grid := ArrowHuntGrid.new(level)

	var free_ids := grid.free_arrows_sorted()
	assert(not free_ids.is_empty(), "level must have free arrows")
	var outcome := grid.try_remove(free_ids[0])
	assert(outcome.result == ArrowHuntGrid.RemovalResult.REMOVED, "removal must succeed")

	assert(level.shape.mesh_triangles.size() == initial_triangles_count, "shape mesh must never change")
	assert(level.shape.bounds_min == initial_bounds_min, "shape bounds min must never change")
	assert(level.shape.bounds_max == initial_bounds_max, "shape bounds max must never change")
	print("  ok   immutability: faceted shape strictly preserves geometry after arrow removal")
