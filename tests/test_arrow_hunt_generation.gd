class_name TestArrowHuntGeneration
extends RefCounted

const RECIPE_LEVELS: Array[int] = [3, 6, 9, 12, 15, 18]


static func run() -> Array[String]:
	var failures: Array[String] = []
	print("[génération Arrow Hunt — 50 graines par recette]")
	_test_tutorials_and_fixtures(failures)
	for recipe_index in RECIPE_LEVELS.size():
		_test_recipe_samples(recipe_index, RECIPE_LEVELS[recipe_index], failures)
	return failures


static func _test_tutorials_and_fixtures(failures: Array[String]) -> void:
	for level_index in 3:
		var level := ArrowHuntGenerator.build_level(level_index)
		var expected_count := 8 + level_index
		var metrics := ArrowHuntGenerator.measure(level)
		print("  tutoriel=%d flèches=%d vagues=%d chaîne=%d" % [level_index + 1, expected_count, metrics.wave_count, metrics.chain_depth])
		_check(failures, level.arrows.size() == expected_count, "tutoriel %d contient %d flèches" % [level_index + 1, expected_count])
		_check(failures, level.shape.dimensions() == Vector3i(3, 3, 3), "tutoriel %d est un cube plein 3x3x3" % (level_index + 1))
		_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "tutoriel %d est résoluble" % (level_index + 1))
	var fixtures := ArrowHuntGenerator.build_validation_fixtures()
	var names: Dictionary = {}
	for i in fixtures.size():
		var fixture: ArrowHuntLevel = fixtures[i]
		names[fixture.shape.display_name] = true
		var validation := fixture.validate()
		_check(failures, validation.is_empty(), "la fixture %s est valide" % fixture.shape.display_name)
		_check(failures, bool(ArrowHuntSolver.solve(fixture).solvable), "la fixture %s est résoluble" % fixture.shape.display_name)
		var m := fixture.difficulty
		print("  [DEMO %d] forme=%s graine=%d flèches=%d vagues=%d chaîne=%d densité=%.2f résoluble=%s" % [
			i + 1, fixture.shape.display_name, fixture.seed, fixture.arrows.size(),
			m.wave_count, m.chain_depth, float(m.get("density", 0.0)), str(m.solvable)
		])
	_check(failures, fixtures.size() == 5 and names.size() == 5, "cinq fixtures couvrent cinq formes distinctes")
	for level_index in range(3, 20):
		var level := ArrowHuntGenerator.build_level(level_index)
		var metrics := ArrowHuntGenerator.measure(level)
		print("  niveau=%02d recette=%s flèches=%d vagues=%d chaîne=%d" % [level_index + 1, level.shape.display_name, level.arrows.size(), metrics.wave_count, metrics.chain_depth])
		_check(failures, level.arrows.size() <= 150, "le niveau %d reste sous 150 flèches" % (level_index + 1))
		_check(failures, level.validate().is_empty(), "le niveau %d passe sa validation de contenu" % (level_index + 1))
		_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "le niveau %d est résoluble" % (level_index + 1))
		if level.arrows.size() >= 60:
			for normal in ArrowHuntLevel.FACE_NORMALS:
				var side_capacity := 0
				var side_count := 0
				for region in level.face_regions:
					if region.normal == normal: side_capacity += region.cells_2d.size()
				for arrow in level.arrows:
					var region := level.face_regions[arrow.region_id]
					if region.normal == normal: side_count += 1
				if side_capacity >= 10:
					_check(failures, side_count >= 10, "le côté %s reçoit au moins dix flèches au niveau %d" % [str(normal), level_index + 1])
				elif side_capacity >= 6:
					_check(failures, side_count >= 6, "le côté %s reçoit six flèches au niveau %d" % [str(normal), level_index + 1])
	_test_thematic_shapes(failures)
	_test_scoring_rules(failures)
	_test_arrow_hunt_save_namespace(failures)


static func _test_recipe_samples(recipe_index: int, level_index: int, failures: Array[String]) -> void:
	var total_waves := 0
	var total_chain := 0
	var total_arrows := 0
	var min_waves := 999
	var max_waves := 0
	var min_chain := 999
	var max_chain := 0
	for sample in 50:
		var seed_value := 900001 + recipe_index * 5003 + sample * 97
		var level := ArrowHuntGenerator.build_level(level_index, seed_value)
		var metrics := ArrowHuntGenerator.measure(level)
		var repeated := ArrowHuntGenerator.build_level(level_index, seed_value)
		_check(failures, _signature(level) == _signature(repeated), "recette %d graine %d est déterministe" % [recipe_index + 1, sample])
		_check(failures, bool(metrics.solvable), "recette %d graine %d est résoluble" % [recipe_index + 1, sample])
		var waves := int(metrics.wave_count)
		var chain := int(metrics.chain_depth)
		total_waves += waves
		total_chain += chain
		total_arrows += int(metrics.arrow_count)
		min_waves = mini(min_waves, waves)
		max_waves = maxi(max_waves, waves)
		min_chain = mini(min_chain, chain)
		max_chain = maxi(max_chain, chain)
	print("  recette=%s graines=50 flèches_moy=%.1f vagues=%d..%d (moy %.2f) chaîne=%d..%d (moy %.2f)" % [
		ArrowHuntGenerator.RECIPE_NAMES[recipe_index], float(total_arrows) / 50.0,
		min_waves, max_waves, float(total_waves) / 50.0,
		min_chain, max_chain, float(total_chain) / 50.0,
	])


static func _signature(level: ArrowHuntLevel) -> String:
	var output := "%d:%d:%s|" % [level.level_index, level.seed, str(level.shape.cells)]
	for arrow in level.arrows:
		output += "%d,%d,%s,%s;" % [arrow.arrow_id, arrow.region_id, str(arrow.cell_2d), str(arrow.direction_2d)]
	return output


static func _test_thematic_shapes(failures: Array[String]) -> void:
	var expected_names: Array[String] = ["coeur", "canard", "tasse"]
	for offset in expected_names.size():
		for level_index in [20 + offset, 23 + offset]:
			for seed_value in [7919 + level_index * 104729, 40001 + offset * 101, 90001 + offset * 307]:
				var level := ArrowHuntGenerator.build_level(level_index, seed_value)
				_check(failures, level.shape.display_name == expected_names[offset], "le niveau %d utilise la silhouette %s" % [level_index + 1, expected_names[offset]])
				_check(failures, level.validate().is_empty(), "la silhouette %s produit un niveau valide" % expected_names[offset])
				_check(failures, bool(ArrowHuntSolver.solve(level).solvable), "la silhouette %s reste entièrement résoluble" % expected_names[offset])


static func _test_scoring_rules(failures: Array[String]) -> void:
	var scoring := ArrowHuntScoring
	var count := 20
	var budget := scoring.move_limit(count)
	_check(failures, budget > count and budget <= count + scoring.MAX_EXTRA_MOVES, "le budget challenge garde une marge plafonnée")
	_check(failures, scoring.stars_for_moves(count, count) == 3, "une résolution sans erreur rapporte trois étoiles")
	_check(failures, scoring.stars_for_moves(count, count + 3) == 3, "quelques erreurs tolérées gardent trois étoiles")
	_check(failures, scoring.stars_for_moves(count, count + 6) == 2, "un parcours moyen rapporte deux étoiles")
	_check(failures, scoring.stars_for_moves(count, budget) == 1, "une résolution au budget rapporte une étoile")


static func _test_arrow_hunt_save_namespace(failures: Array[String]) -> void:
	var before := SaveManager.load_progress()
	_check(failures, int(before.get("arrow_hunt_unlocked_level", -1)) == 0, "la progression Arrow Hunt absente vaut zéro")
	_check(failures, bool(before.get("arrow_hunt_zen_mode", false)), "le mode détente est activé par défaut pour préserver les règles sans pénalité")
	var campaign_current := int(before.get("current_level", 0))
	var campaign_unlocked := int(before.get("highest_unlocked", 0))
	SaveManager.save_arrow_hunt_progress(4)
	var after := SaveManager.load_progress()
	_check(failures, int(after.arrow_hunt_unlocked_level) == 4, "la progression Arrow Hunt est persistée dans sa clé dédiée")
	_check(failures, int(after.current_level) == campaign_current and int(after.highest_unlocked) == campaign_unlocked, "la progression Arrow Hunt ne change pas la campagne")
	var previous_stars := int(SaveManager.load_progress().arrow_hunt_total_stars)
	var new_total := SaveManager.record_arrow_hunt_result(0, 3)
	_check(failures, new_total >= previous_stars + 3, "les étoiles Arrow Hunt sont enregistrées dans la progression séparée")
	var replay_total := SaveManager.record_arrow_hunt_result(0, 1)
	_check(failures, replay_total == new_total, "une rejouabilité ne réduit pas le meilleur score enregistré")
	_check(failures, SaveManager.set_arrow_hunt_skin(0), "le style de base est toujours sélectionnable")
	_check(failures, not SaveManager.set_arrow_hunt_skin(3), "un style premium reste verrouillé avant son seuil")
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, false)
	_check(failures, not bool(SaveManager.load_progress().arrow_hunt_zen_mode), "le choix du mode challenge est sauvegardé")
	SaveManager.save_setting(SaveManager.KEY_ARROW_HUNT_ZEN, true)
	SaveManager.save_arrow_hunt_progress(0)


static func _check(failures: Array[String], condition: bool, label: String) -> void:
	if condition:
		return
	print("  FAIL ", label)
	failures.append(label)
