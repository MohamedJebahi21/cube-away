class_name ArrowHuntLevel
extends RefCounted
## Données fixes d'un niveau Arrow Hunt, sans état de caméra ni de scène.

enum RuleMode { LEGACY, ARROW_HUNT }

const MAX_ARROWS := 240
const FACE_NORMALS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
	Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]

var rule_mode := RuleMode.ARROW_HUNT
var level_index := 0
var seed := 0
var shape: ArrowHuntShape
var face_regions: Array[ArrowFaceRegion] = []
var arrows: Array[SurfaceArrow] = []
var difficulty: Dictionary = {}


func validate() -> Array[String]:
	var problems: Array[String] = []
	if rule_mode != RuleMode.ARROW_HUNT:
		problems.append("level is not in Arrow Hunt mode")
	if shape == null:
		problems.append("level does not reference a shape")
		return problems
	problems.append_array(shape.validate())
	if arrows.is_empty():
		problems.append("level contains no arrows")
	if arrows.size() > MAX_ARROWS:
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
