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
		problems.append("le niveau n'est pas en mode Arrow Hunt")
	if shape == null:
		problems.append("le niveau ne référence aucune forme")
		return problems
	problems.append_array(shape.validate())
	if arrows.is_empty():
		problems.append("le niveau ne contient aucune flèche")
	if arrows.size() > MAX_ARROWS:
		problems.append("le niveau dépasse le plafond de %d flèches" % MAX_ARROWS)

	var regions_by_id: Dictionary = {}
	for region in face_regions:
		if region == null:
			problems.append("le niveau contient une région de face nulle")
			continue
		if regions_by_id.has(region.region_id):
			problems.append("identifiant de région dupliqué %d" % region.region_id)
		regions_by_id[region.region_id] = region
		if not region.is_faceted:
			if not FACE_NORMALS.has(region.normal):
				problems.append("la région %d a une normale non cardinale" % region.region_id)
		if not region.tangent_basis_is_valid():
			problems.append("la région %d a une base tangente invalide" % region.region_id)
		if region.cells_2d.is_empty():
			problems.append("la région %d ne contient aucune cellule de face" % region.region_id)
		var region_cells: Dictionary = {}
		for cell in region.cells_2d:
			if region_cells.has(cell):
				problems.append("cellule de face dupliquée %s dans la région %d" % [str(cell), region.region_id])
			region_cells[cell] = true
			if not region.is_faceted and not ArrowHuntSurfaceBuilder.is_exposed_face_cell(shape, region.normal, region.plane_coordinate, cell):
				problems.append("la cellule %s de la région %d n'est pas une face exposée" % [str(cell), region.region_id])

	var arrow_ids: Dictionary = {}
	var arrow_cells: Dictionary = {}
	for arrow in arrows:
		if arrow == null:
			problems.append("le niveau contient une flèche nulle")
			continue
		if arrow_ids.has(arrow.arrow_id):
			problems.append("identifiant de flèche dupliqué %d" % arrow.arrow_id)
		arrow_ids[arrow.arrow_id] = true
		if not arrow.has_cardinal_direction():
			problems.append("la flèche %d n'a pas une direction locale cardinale" % arrow.arrow_id)
		var region := regions_by_id.get(arrow.region_id) as ArrowFaceRegion
		if region == null:
			problems.append("la flèche %d référence une région inconnue" % arrow.arrow_id)
			continue
		if not region.contains_cell(arrow.cell_2d):
			problems.append("la flèche %d est hors de sa région de face" % arrow.arrow_id)
		var placement_key := "%d:%d:%d" % [arrow.region_id, arrow.cell_2d.x, arrow.cell_2d.y]
		if arrow_cells.has(placement_key):
			problems.append("plusieurs flèches occupent la cellule %s" % str(arrow.cell_2d))
		arrow_cells[placement_key] = true
	return problems
