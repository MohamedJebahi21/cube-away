class_name ArrowHuntLevel
extends RefCounted
## Immutable Arrow Hunt level data, with no camera or scene state.

const LINE_ARROW_SCRIPT := preload("res://scripts/core/line_arrow.gd")

enum RuleMode { LEGACY, ARROW_HUNT }

const MAX_ARROWS := 120
const FACE_NORMALS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
	Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]

var rule_mode := RuleMode.ARROW_HUNT
var level_index := 0
var seed := 0
var shape: ArrowHuntShape
var face_regions: Array[ArrowFaceRegion] = []
# `arrows` remains for old callers and historical saved-run fixtures. New Arrow
# Hunt levels populate `line_arrows` exclusively.
var arrows: Array[SurfaceArrow] = []
var line_arrows: Array = []
var solution_order: Array[int] = []
var difficulty: Dictionary = {}


func arrow_count() -> int:
	return line_arrows.size() if not line_arrows.is_empty() else arrows.size()


func validate() -> Array[String]:
	var problems: Array[String] = []
	if rule_mode != RuleMode.ARROW_HUNT:
		problems.append("level is not in Arrow Hunt mode")
	if shape == null:
		problems.append("level does not reference a shape")
		return problems
	problems.append_array(shape.validate())
	if arrows.is_empty() and line_arrows.is_empty():
		problems.append("level contains no arrows")
	var arrow_count := line_arrows.size() if not line_arrows.is_empty() else arrows.size()
	if arrow_count > MAX_ARROWS:
		problems.append("level exceeds the limit of %d arrows" % MAX_ARROWS)

	var regions_by_id: Dictionary = {}
	for region in face_regions:
		if region == null:
			problems.append("level contains a null face region")
			continue
		if regions_by_id.has(region.region_id):
			problems.append("duplicate face region ID %d" % region.region_id)
		regions_by_id[region.region_id] = region
		if not region.is_faceted:
			if not FACE_NORMALS.has(region.normal):
				problems.append("region %d has a non-cardinal normal" % region.region_id)
		if not region.tangent_basis_is_valid():
			problems.append("region %d has an invalid tangent basis" % region.region_id)
		if region.cells_2d.is_empty():
			problems.append("region %d contains no face cells" % region.region_id)
		var region_cells: Dictionary = {}
		for cell in region.cells_2d:
			if region_cells.has(cell):
				problems.append("duplicate face cell %s in region %d" % [str(cell), region.region_id])
			region_cells[cell] = true
			if not region.is_faceted and not ArrowHuntSurfaceBuilder.is_exposed_face_cell(shape, region.normal, region.plane_coordinate, cell):
				problems.append("cell %s in region %d is not an exposed face" % [str(cell), region.region_id])

	var arrow_ids: Dictionary = {}
	var arrow_cells: Dictionary = {}
	for line_arrow_value in line_arrows:
		var line_arrow: Variant = line_arrow_value
		if line_arrow == null:
			problems.append("level contains a null line arrow")
			continue
		if arrow_ids.has(line_arrow.arrow_id):
			problems.append("duplicate arrow ID %d" % line_arrow.arrow_id)
		arrow_ids[line_arrow.arrow_id] = true
		var region := regions_by_id.get(line_arrow.region_id) as ArrowFaceRegion
		if region == null:
			problems.append("line arrow %d references an unknown region" % line_arrow.arrow_id)
		else:
			problems.append_array(line_arrow.validation_problems(region))
		for cell in line_arrow.cells:
			var placement_key := "%d:%d:%d" % [line_arrow.region_id, cell.x, cell.y]
			if arrow_cells.has(placement_key):
				problems.append("multiple arrows occupy cell %s" % str(cell))
			arrow_cells[placement_key] = true
	# `arrows` may mirror each line's head for legacy presentation code. Those
	# adapters do not participate in validation or occupancy when lines exist.
	if line_arrows.is_empty():
		for arrow in arrows:
			if arrow == null:
				problems.append("level contains a null arrow")
				continue
			if arrow_ids.has(arrow.arrow_id):
				problems.append("duplicate arrow ID %d" % arrow.arrow_id)
			arrow_ids[arrow.arrow_id] = true
			if not arrow.has_cardinal_direction():
				problems.append("arrow %d does not have a cardinal local direction" % arrow.arrow_id)
			var region := regions_by_id.get(arrow.region_id) as ArrowFaceRegion
			if region == null:
				problems.append("arrow %d references an unknown region" % arrow.arrow_id)
				continue
			if not region.contains_cell(arrow.cell_2d):
				problems.append("arrow %d is outside its face region" % arrow.arrow_id)
			var placement_key := "%d:%d:%d" % [arrow.region_id, arrow.cell_2d.x, arrow.cell_2d.y]
			if arrow_cells.has(placement_key):
				problems.append("multiple arrows occupy cell %s" % str(arrow.cell_2d))
			arrow_cells[placement_key] = true
	return problems
