class_name TestArrowHuntData
extends RefCounted


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[données Arrow Hunt et surfaces]")
	_test_shape_validation(failures)
	_test_face_bases(failures)
	_test_single_voxel_surfaces(failures)
	_test_coplanar_merging_and_holes(failures)
	_test_local_coordinates(failures)
	_test_level_validation(failures)
	_test_rule_code_is_scene_independent(failures)
	_test_arrow_hunt_grid_and_solver(failures)
	_test_shape_immutability_on_removal(failures)
	_test_sweep_edge_cases(failures)
	_test_screen_space_picking(failures)
	_test_trackball_pole_crossing(failures)
	return failures


static func _test_shape_validation(failures: Array[String]) -> void:
	var valid := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	_check(failures, valid.validate().is_empty(), "une forme voxel connexe est valide")
	_check(failures, valid.dimensions() == Vector3i(2, 1, 1), "les dimensions utilisent les bornes voxel inclusives")
	var disconnected := ArrowHuntShape.new([Vector3i.ZERO, Vector3i(2, 0, 0)], "split")
	_check(failures, not disconnected.validate().is_empty(), "les voxels disjoints sont rejetés")
	var duplicated := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.ZERO], "duplicate")
	_check(failures, _has_problem(duplicated.validate(), "double"), "les cellules voxel en double sont rejetées")
	var oversized := ArrowHuntShape.new([
		Vector3i.ZERO, Vector3i(6, 0, 0), Vector3i(5, 0, 0),
		Vector3i(4, 0, 0), Vector3i(3, 0, 0), Vector3i(2, 0, 0), Vector3i.RIGHT,
	], "oversized")
	_check(failures, _has_problem(oversized.validate(), "maximale"), "les dimensions au-dessus de la limite sont rejetées")


static func _test_face_bases(failures: Array[String]) -> void:
	for normal in ArrowHuntSurfaceBuilder.FACE_NORMALS:
		var axes := ArrowHuntSurfaceBuilder.tangent_axes(normal)
		_check(failures, not axes.is_empty(), "la normale %s a des axes tangents locaux" % str(normal))
		if axes.is_empty():
			continue
		var region := ArrowFaceRegion.new(0, normal, 0, axes.u, axes.v, [Vector2i.ZERO])
		_check(failures, region.tangent_basis_is_valid(), "la normale %s a une base orthogonale directe" % str(normal))


static func _test_single_voxel_surfaces(failures: Array[String]) -> void:
	var regions := ArrowHuntSurfaceBuilder.extract_regions(ArrowHuntShape.new([Vector3i.ZERO], "unit cube"))
	_check(failures, regions.size() == 6, "un voxel expose six régions de face à une cellule")
	var normals: Dictionary = {}
	for region in regions:
		normals[region.normal] = true
		_check(failures, region.cells_2d.size() == 1, "une région de face unitaire contient une cellule de surface")
		_check(
			failures,
			ArrowHuntSurfaceBuilder.is_exposed_face_cell(ArrowHuntShape.new([Vector3i.ZERO]), region.normal, region.plane_coordinate, region.cells_2d[0]),
			"la cellule locale de la face %s correspond au voxel exposé" % str(region.normal)
		)
	_check(failures, normals.size() == 6, "l'extraction représente les six normales cardinales")


static func _test_coplanar_merging_and_holes(failures: Array[String]) -> void:
	var bar := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	var bar_regions := ArrowHuntSurfaceBuilder.extract_regions(bar)
	var merged_front := _find_region(bar_regions, Vector3i(0, 0, 1), 1)
	_check(failures, merged_front != null and merged_front.cells_2d.size() == 2, "les faces voxel coplanaires voisines fusionnent en une région")

	var l_shape := ArrowHuntShape.new([
		Vector3i.ZERO, Vector3i.RIGHT, Vector3i(2, 0, 0),
		Vector3i(0, 1, 0), Vector3i(2, 1, 0),
	], "surface outline with a hole")
	var l_front := _find_region(ArrowHuntSurfaceBuilder.extract_regions(l_shape), Vector3i(0, 0, 1), 1)
	_check(failures, l_front != null and l_front.cells_2d.size() == 5, "un contour plan connexe conserve une région autour du trou")
	_check(failures, l_front != null and not l_front.contains_cell(Vector2i(1, 1)), "la fusion coplanaire ne remplit pas le trou")

	var split_shape := ArrowHuntShape.new([
		Vector3i.ZERO,
		Vector3i(0, 0, -1), Vector3i(1, 0, -1), Vector3i(2, 0, -1),
		Vector3i(2, 0, 0),
	], "rear connected split face")
	var split_front_regions: Array[ArrowFaceRegion] = []
	for region in ArrowHuntSurfaceBuilder.extract_regions(split_shape):
		if region.normal == Vector3i(0, 0, 1) and region.plane_coordinate == 1:
			split_front_regions.append(region)
	_check(failures, split_shape.is_voxel_connected(), "un pont arrière peut garder la forme connexe")
	_check(failures, split_front_regions.size() == 2, "les zones coplanaires séparées restent des régions distinctes")


static func _test_local_coordinates(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "bar")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var selected := _find_region(regions, Vector3i(0, 0, 1), 1)
	var round_trip := false
	if selected != null:
		for cell in selected.cells_2d:
			var world_center := selected.local_cell_center(cell)
			round_trip = round_trip or selected.world_point_to_cell(world_center) == cell
	_check(failures, round_trip, "les centres locaux de face se remappent depuis les coordonnées monde")

	var repeated := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var signature_a := _region_signature(regions)
	var signature_b := _region_signature(repeated)
	_check(failures, signature_a == signature_b, "l'ordre d'extraction des faces est déterministe")


static func _test_level_validation(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "cube")
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = regions
	var region: ArrowFaceRegion = regions[0]
	level.arrows.append(SurfaceArrow.new(1, region.region_id, region.cells_2d[0], Vector2i.RIGHT))
	_check(failures, level.validate().is_empty(), "un niveau Arrow Hunt minimal est valide")
	var bar_shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT], "barre")
	var hidden_level := ArrowHuntLevel.new()
	hidden_level.shape = bar_shape
	var hidden_region := ArrowFaceRegion.new(
		0, Vector3i.RIGHT, 1, Vector3i(0, 0, -1), Vector3i.UP, [Vector2i(-1, 0)]
	)
	hidden_level.face_regions = [hidden_region]
	hidden_level.arrows = [SurfaceArrow.new(1, 0, Vector2i(-1, 0), Vector2i.RIGHT)]
	_check(failures, _has_problem(hidden_level.validate(), "pas une face exposée"), "une région enfouie dans la forme est rejetée")
	level.arrows.append(SurfaceArrow.new(2, region.region_id, region.cells_2d[0], Vector2i.UP))
	_check(failures, _has_problem(level.validate(), "plusieurs flèches"), "deux flèches ne peuvent pas occuper la même cellule de face")
	level.arrows[1].cell_2d = Vector2i(5, 5)
	_check(failures, _has_problem(level.validate(), "hors de sa région"), "une flèche hors de sa région est rejetée")
	level.arrows[1].cell_2d = region.cells_2d[0]
	level.arrows[1].direction_2d = Vector2i.ONE
	_check(failures, _has_problem(level.validate(), "cardinale"), "les directions diagonales locales sont rejetées")


static func _test_rule_code_is_scene_independent(failures: Array[String]) -> void:
	var paths := [
		"res://scripts/core/arrow_hunt_shape.gd",
		"res://scripts/core/arrow_face_region.gd",
		"res://scripts/core/surface_arrow.gd",
		"res://scripts/core/arrow_hunt_level.gd",
		"res://scripts/core/arrow_hunt_surface_builder.gd",
	]
	var scene_independent := true
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			scene_independent = false
			continue
		var source := file.get_as_text()
		file.close()
		if source.contains("Camera3D") or source.contains("camera") or source.contains("get_world_3d"):
			scene_independent = false
	_check(failures, scene_independent, "les données et surfaces Arrow Hunt ne lisent ni caméra ni scène")


static func _test_arrow_hunt_grid_and_solver(failures: Array[String]) -> void:
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "fixture")
	var region := ArrowFaceRegion.new(
		0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1),
		[Vector2i.ZERO, Vector2i.RIGHT, Vector2i(2, 0)]
	)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = [region]
	level.arrows = [
		SurfaceArrow.new(10, 0, Vector2i.ZERO, Vector2i.RIGHT),
		SurfaceArrow.new(20, 0, Vector2i.RIGHT, Vector2i.RIGHT),
	]
	var grid := ArrowHuntGrid.new(level)
	_check(failures, int(grid.sweep(10).blocker_id) == 20, "le balayage trouve le premier obstacle actif de la région")
	var blocked := grid.try_remove(10)
	_check(failures, int(blocked.result) == ArrowHuntGrid.RemovalResult.BLOCKED and grid.is_active(10), "une tentative bloquée ne modifie pas l'état")
	var second := grid.try_remove(20)
	_check(failures, int(second.result) == ArrowHuntGrid.RemovalResult.REMOVED and not bool(second.completed), "le retrait libre valide l'état avant la vue")
	_check(failures, grid.is_free(10), "retirer le bloqueur libère immédiatement le couloir")
	var first := grid.try_remove(10)
	_check(failures, int(first.result) == ArrowHuntGrid.RemovalResult.REMOVED and bool(first.completed), "le dernier retrait signale la victoire une seule fois")
	var duplicate := grid.try_remove(10)
	_check(failures, int(duplicate.result) == ArrowHuntGrid.RemovalResult.MISSING and not bool(duplicate.get("completed", false)), "un identifiant retiré ne produit pas une seconde victoire")
	var solution := ArrowHuntSolver.solve(level)
	_check(failures, bool(solution.solvable) and solution.wave_count == 2, "le solveur résout le niveau en vagues déterministes")
	_check(failures, solution.waves[0] == [20] and solution.waves[1] == [10], "les vagues conservent l'ordre légal des dépendances")
	_check(failures, int(solution.chain_depth) == 1, "la profondeur de dépendance est mesurée séparément des vagues")

	var hole_region := ArrowFaceRegion.new(1, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), [Vector2i.ZERO, Vector2i(2, 0)])
	var hole_level := ArrowHuntLevel.new()
	hole_level.shape = shape
	hole_level.face_regions = [hole_region]
	hole_level.arrows = [SurfaceArrow.new(1, 1, Vector2i.ZERO, Vector2i.RIGHT), SurfaceArrow.new(2, 1, Vector2i(2, 0), Vector2i.LEFT)]
	var hole_grid := ArrowHuntGrid.new(hole_level)
	_check(failures, hole_grid.is_free(1) and hole_grid.is_free(2), "un trou coupe le balayage et n'est pas franchi")
	var independent_region := ArrowFaceRegion.new(2, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1), [Vector2i.RIGHT])
	var split_level := ArrowHuntLevel.new()
	split_level.shape = shape
	split_level.face_regions = [region, independent_region]
	split_level.arrows = [SurfaceArrow.new(1, 0, Vector2i.ZERO, Vector2i.RIGHT), SurfaceArrow.new(2, 2, Vector2i.RIGHT, Vector2i.LEFT)]
	_check(failures, ArrowHuntGrid.new(split_level).is_free(1), "une flèche située dans une région distincte ne bloque pas")


static func _test_screen_space_picking(failures: Array[String]) -> void:
	var candidates: Array[Dictionary] = [
		{"arrow_id": 8, "region_id": 4, "cell": Vector2i.ZERO, "screen_point": Vector2(0.0, 0.0)},
		{"arrow_id": 3, "region_id": 4, "cell": Vector2i.RIGHT, "screen_point": Vector2(3.0, 0.0)},
		{"arrow_id": 1, "region_id": 9, "cell": Vector2i.ZERO, "screen_point": Vector2(2.9, 0.0)},
	]
	var screen_pick := ArrowHuntPicking.nearest_screen_candidate(candidates, 4, Vector2(2.8, 0.0), 10.0)
	var uv_pick := ArrowHuntPicking.nearest_face_uv_candidate(candidates, 4, Vector2i.ZERO, 2.0)
	_check(failures, screen_pick == 3 and uv_pick == 8, "le picking écran suit la proximité foreshortened et ignore une autre face")
	_check(failures, ArrowHuntPicking.nearest_screen_candidate(candidates, 99, Vector2.ZERO, 10.0) == -1, "le picking écran refuse toute face non touchée")
	var bridge_level := ArrowHuntGenerator.build_level(15)
	var reg0 := bridge_level.face_regions[0]
	var reg1 := bridge_level.face_regions[1]
	var hit0 := ArrowHuntPicking.find_hit_region(bridge_level.face_regions, reg0.normal, reg0.plane_coordinate, reg0.local_cell_center(reg0.cells_2d[0]))
	var hit1 := ArrowHuntPicking.find_hit_region(bridge_level.face_regions, reg1.normal, reg1.plane_coordinate, reg1.local_cell_center(reg1.cells_2d[0]))
	_check(failures, hit0 != null and hit0.region_id == reg0.region_id, "find_hit_region résout la première région coplanaire")
	_check(failures, hit1 != null and hit1.region_id == reg1.region_id, "find_hit_region résout la seconde région coplanaire disjointe")


static func _test_trackball_pole_crossing(failures: Array[String]) -> void:
	var orientation := Basis.from_euler(Vector3(deg_to_rad(-34.0), deg_to_rad(-32.0), 0.0)).get_rotation_quaternion()
	for delta in [Vector2(0.0, -1200.0), Vector2(0.0, 2400.0), Vector2(680.0, -1700.0), Vector2(-1360.0, 3400.0)]:
		orientation = ArrowHuntTrackball.rotate_pixels(orientation, delta)
		var axes := ArrowHuntTrackball.projection_axes(orientation)
		_check(failures, ArrowHuntTrackball.is_finite_orientation(orientation), "l'orbite reste normalisée au franchissement des pôles")
		_check(failures, (axes.right as Vector3).is_finite() and (axes.up as Vector3).is_finite(), "les axes projetés restent finis après roulis")
	var arrow_direction := Vector3(ArrowHuntSurfaceBuilder.tangent_axes(Vector3i.RIGHT).u)
	_check(failures, arrow_direction.is_equal_approx(Vector3(0.0, 0.0, -1.0)), "la rotation caméra ne modifie pas le vecteur monde de la flèche")


static func _find_region(regions: Array[ArrowFaceRegion], normal: Vector3i, plane: int) -> ArrowFaceRegion:
	for region in regions:
		if region.normal == normal and region.plane_coordinate == plane:
			return region
	return null


static func _region_signature(regions: Array[ArrowFaceRegion]) -> String:
	var parts: Array[String] = []
	for region in regions:
		parts.append("%d:%s:%d:%s" % [region.region_id, str(region.normal), region.plane_coordinate, str(region.cells_2d)])
	return ";".join(parts)


static func _has_problem(problems: Array[String], fragment: String) -> bool:
	for problem in problems:
		if problem.contains(fragment):
			return true
	return false


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		failures.append(label)


static func _test_shape_immutability_on_removal(failures: Array[String]) -> void:
	# Vérifie que le retrait de flèches ne modifie en aucun cas la forme sous-jacente.
	var shape := ArrowHuntShape.new([Vector3i.ZERO, Vector3i.RIGHT, Vector3i.UP], "shape_immutability")
	var initial_cells := shape.cells.duplicate()
	var initial_dims := shape.dimensions()
	var regions := ArrowHuntSurfaceBuilder.extract_regions(shape)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = regions
	var reg: ArrowFaceRegion = regions[0]
	level.arrows = [
		SurfaceArrow.new(1, reg.region_id, reg.cells_2d[0], Vector2i.RIGHT),
	]
	var grid := ArrowHuntGrid.new(level)
	var res := grid.try_remove(1)
	_check(failures, int(res.result) == ArrowHuntGrid.RemovalResult.REMOVED, "le retrait de flèche réussit")
	_check(failures, shape.cells == initial_cells, "les cellules de la forme restent strictement inchangées après retrait")
	_check(failures, shape.dimensions() == initial_dims, "les dimensions de la forme restent strictement inchangées après retrait")
	_check(failures, shape.display_name == "shape_immutability", "le nom de la forme reste inchangé")


static func _test_sweep_edge_cases(failures: Array[String]) -> void:
	# Cas limites du balayage : bordure orientée vers l'extérieur, flèche longeant l'arête, diagonales
	var shape := ArrowHuntShape.new([Vector3i.ZERO], "cube_edge_cases")
	var region := ArrowFaceRegion.new(
		0, Vector3i.UP, 1, Vector3i.RIGHT, Vector3i(0, 0, -1),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	)
	var level := ArrowHuntLevel.new()
	level.shape = shape
	level.face_regions = [region]
	# Flèche en (1, 1) orientée vers RIGHT (hors région au pas 1)
	# Flèche en (0, 0) orientée vers RIGHT (balaye (1, 0))
	# Flèche en (0, 1) diagonale par rapport à (1, 0)
	level.arrows = [
		SurfaceArrow.new(100, 0, Vector2i(1, 1), Vector2i.RIGHT), # bordure immédiate vers l'extérieur
		SurfaceArrow.new(101, 0, Vector2i(0, 0), Vector2i.RIGHT), # longe le bord Y=0 vers (1, 0)
		SurfaceArrow.new(102, 0, Vector2i(1, 0), Vector2i.DOWN),  # bloque (0, 0) car en (1, 0)
		SurfaceArrow.new(103, 0, Vector2i(0, 1), Vector2i.LEFT),  # en diagonale de 102, libre vers la gauche
	]
	var grid := ArrowHuntGrid.new(level)
	# 100 est en bordure et pointe vers l'extérieur => libre immédiatement
	_check(failures, grid.is_free(100), "flèche en bordure orientée vers l'extérieur est libre immédiatement")
	# 101 pointe vers (1, 0) où se trouve 102 => bloquée
	_check(failures, not grid.is_free(101), "flèche longeant une ligne est bloquée par l'obstacle devant elle")
	_check(failures, int(grid.sweep(101).blocker_id) == 102, "l'obstacle identifié est exactement 102")
	# 103 est en diagonale de 102 et sur sa propre ligne => libre vers UP
	_check(failures, grid.is_free(103), "flèches en contact diagonal ne se bloquent pas")
