class_name ArrowHuntShape
extends RefCounted
## Définition des cellules occupées d'une forme voxel connexe ou d'un polyèdre facetté.

const MAX_DIMENSION := 6

var cells: Array[Vector3i] = []
var bounds_min := Vector3i.ZERO
var bounds_max := Vector3i.ZERO
var display_name := "Forme voxel"

# Phase 2 : support des formes polyédriques facettées à faces inclinées
var is_faceted := false
var mesh_triangles := PackedVector3Array()
var faceted_regions: Array[ArrowFaceRegion] = []


func _init(p_cells: Array[Vector3i] = [], p_display_name: String = "Forme voxel") -> void:
	display_name = p_display_name
	cells = p_cells.duplicate()
	if cells.is_empty():
		return
	bounds_min = cells[0]
	bounds_max = cells[0]
	for cell in cells:
		bounds_min = Vector3i(mini(bounds_min.x, cell.x), mini(bounds_min.y, cell.y), mini(bounds_min.z, cell.z))
		bounds_max = Vector3i(maxi(bounds_max.x, cell.x), maxi(bounds_max.y, cell.y), maxi(bounds_max.z, cell.z))


func contains(cell: Vector3i) -> bool:
	return cell in cells


func dimensions() -> Vector3i:
	return bounds_max - bounds_min + Vector3i.ONE if (not cells.is_empty() or is_faceted) else Vector3i.ZERO


func validate() -> Array[String]:
	var problems: Array[String] = []
	if is_faceted:
		if mesh_triangles.is_empty():
			problems.append("la forme facettée ne contient aucun triangle de maillage")
		if faceted_regions.is_empty():
			problems.append("la forme facettée ne contient aucune région de face")
		for region in faceted_regions:
			if not region.tangent_basis_is_valid():
				problems.append("la région facettée %d a une base tangente invalide" % region.region_id)
		return problems

	if cells.is_empty():
		problems.append("la forme ne contient aucune cellule")
		return problems
	var occupied: Dictionary = {}
	for cell in cells:
		if occupied.has(cell):
			problems.append("la forme contient une cellule voxel en double %s" % str(cell))
		occupied[cell] = true
	var size := dimensions()
	if size.x > MAX_DIMENSION or size.y > MAX_DIMENSION or size.z > MAX_DIMENSION:
		problems.append("la forme dépasse la dimension maximale de %d voxels" % MAX_DIMENSION)
	if not is_voxel_connected():
		problems.append("la forme n'est pas connexe par ses faces")
	return problems


func is_voxel_connected() -> bool:
	if cells.is_empty():
		return false
	var occupied: Dictionary = {}
	for cell in cells:
		occupied[cell] = true
	var visited: Dictionary = {cells[0]: true}
	var pending: Array[Vector3i] = [cells[0]]
	var directions: Array[Vector3i] = [
		Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP,
		Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK,
	]
	while not pending.is_empty():
		var current: Vector3i = pending.pop_back()
		for step in directions:
			var neighbor := current + step
			if occupied.has(neighbor) and not visited.has(neighbor):
				visited[neighbor] = true
				pending.append(neighbor)
	return visited.size() == occupied.size()
