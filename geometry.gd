extends RefCounted


static func box(
	parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color, unlit := false
) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	return add_mesh(parent, at, shape, tint, unlit)


static func cylinder(
	parent: Node3D, at: Vector3, top: float, bottom: float, height: float, segments: int,
	tint: Color
) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = segments
	shape.rings = 0
	return add_mesh(parent, at, shape, tint)


static func add_mesh(
	parent: Node3D, at: Vector3, shape: Mesh, tint: Color, unlit := false
) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.86
	if unlit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = material
	piece.position = at
	parent.add_child(piece)
	return piece
