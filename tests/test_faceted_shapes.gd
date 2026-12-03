class_name TestFacetedShapes
extends RefCounted
## Tests unitaires approfondis pour les formes polyédriques facettées (Phase 2).

const FACETED_BUILDER := preload("res://scripts/core/arrow_hunt_faceted_builder.gd")
const PICKING_SCRIPT := preload("res://scripts/core/arrow_hunt_picking.gd")


static func run() -> Array[String]:
	print("[formes polyédriques facettées - Phase 2]")
	var failures: Array[String] = []
	_test_all_faceted_recipes_geometry()
	_test_faceted_levels_generation_and_solvability()
	_test_faceted_3d_picking()
	_test_faceted_shape_immutability()
	return failures


static func _test_all_faceted_recipes_geometry() -> void:
	var recipes := [
		{"index": 9, "name": "coin"},
		{"index": 10, "name": "pyramide"},
		{"index": 11, "name": "prisme_triangulaire"},
		{"index": 12, "name": "gemme"},
		{"index": 13, "name": "prisme_hexagonal"},
	]
	for r in recipes:
		var shape := FACETED_BUILDER.build_faceted_shape(r.index)
		assert(shape.is_faceted, "la forme %s doit être marquée facettée" % r.name)
		var problems := shape.validate()
		assert(problems.is_empty(), "la forme %s a des problèmes de validation: %s" % [r.name, str(problems)])
		assert(shape.faceted_regions.size() >= 4, "la forme %s doit avoir au moins 4 faces" % r.name)
		assert(not shape.mesh_triangles.is_empty(), "le maillage de la forme %s ne doit pas être vide" % r.name)
		assert(shape.mesh_triangles.size() % 3 == 0, "les sommets de maillage doivent être des triplets de triangles")

		# Vérifie l'orthonormalité stricte et l'orientation extérieure de chaque face
		var center := Vector3.ZERO
		for v in shape.mesh_triangles:
			center += v
		center /= float(shape.mesh_triangles.size())

		for region in shape.faceted_regions:
			assert(region.is_faceted, "la région %d doit être marquée facettée" % region.region_id)
			assert(region.tangent_basis_is_valid(), "la base tangente de la région %d est invalide" % region.region_id)
			assert(not region.cells_2d.is_empty(), "la région %d doit contenir des cellules" % region.region_id)
			var face_centroid := Vector3.ZERO
			for pv in region.polygon_vertices_3d:
				face_centroid += pv
			face_centroid /= float(region.polygon_vertices_3d.size())
			var outward_dot := (face_centroid - center).dot(region.normal_3d)
			assert(outward_dot > 0.0, "la normale de la face %d doit pointer vers l'extérieur" % region.region_id)

		print("  ok   recette %s : géométrie, maillage et bases orthonormales valides (%d faces)" % [r.name, shape.faceted_regions.size()])


static func _test_faceted_levels_generation_and_solvability() -> void:
	for level_idx in range(26, 36):
		var level := ArrowHuntGenerator.build_level(level_idx)
		assert(level.shape.is_faceted, "le niveau %d doit utiliser une forme facettée" % level_idx)
		var problems := level.validate()
		assert(problems.is_empty(), "le niveau facetté %d présente des anomalies: %s" % [level_idx, str(problems)])
		assert(level.arrows.size() >= 20, "le niveau %d doit avoir un quota suffisant de flèches (trouvé %d)" % [level_idx, level.arrows.size()])

		# Vérification par le solveur indépendant
		var solve_result := ArrowHuntSolver.solve(level)
		assert(solve_result.solvable, "le niveau facetté %d doit être 100%% résoluble par construction" % level_idx)
		assert(solve_result.remaining == 0, "toutes les flèches du niveau %d doivent être éliminées" % level_idx)
		assert(int(solve_result.get("wave_count", 0)) >= 2, "le niveau %d doit comporter au moins 2 vagues de résolution" % level_idx)
		print("  ok   niveau facetté %02d (%s) : %d flèches, %d vagues, résoluble à 100%%" % [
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
	assert(south_region != null, "la région sud de la pyramide doit exister")

	var hit_normal := south_region.normal_3d
	var hit_pos := south_region.local_cell_center(south_region.cells_2d[0])
	var resolved := PICKING_SCRIPT.find_hit_region_3d(regions, hit_normal, hit_pos)
	assert(resolved != null, "find_hit_region_3d doit trouver une région")
	assert(resolved.region_id == south_region.region_id, "find_hit_region_3d doit identifier exactement la région touchée")

	var perturbed_normal := (hit_normal + Vector3(0.05, 0.05, 0.0)).normalized()
	var resolved_perturbed := PICKING_SCRIPT.find_hit_region_3d(regions, perturbed_normal, hit_pos)
	assert(resolved_perturbed.region_id == south_region.region_id, "le picking 3D résiste aux légères déviations de normale")

	print("  ok   sélection 3D : résolution exacte des faces planes inclinées et résistance aux perturbations")


static func _test_faceted_shape_immutability() -> void:
	var level := ArrowHuntGenerator.build_level(26)
	var initial_triangles_count := level.shape.mesh_triangles.size()
	var initial_bounds_min := level.shape.bounds_min
	var initial_bounds_max := level.shape.bounds_max
	var grid := ArrowHuntGrid.new(level)

	var free_ids := grid.free_arrows_sorted()
	assert(not free_ids.is_empty(), "le niveau doit avoir des flèches libres")
	var outcome := grid.try_remove(free_ids[0])
	assert(outcome.result == ArrowHuntGrid.RemovalResult.REMOVED, "le retrait doit réussir")

	assert(level.shape.mesh_triangles.size() == initial_triangles_count, "le maillage de la forme ne doit jamais changer")
	assert(level.shape.bounds_min == initial_bounds_min, "les bornes min de la forme ne doivent jamais changer")
	assert(level.shape.bounds_max == initial_bounds_max, "les bornes max de la forme ne doivent jamais changer")
	print("  ok   immutabilité : la forme facettée conserve strictement sa géométrie après retrait de flèches")
