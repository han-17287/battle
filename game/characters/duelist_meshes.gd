extends RefCounted

static var _rounded: SphereMesh
static var _cube: BoxMesh
static var _gem: PrismMesh
static var _plates: Dictionary = {}
static var _cloth: Dictionary = {}

static func rounded() -> SphereMesh:
	if _rounded == null:
		_rounded = SphereMesh.new()
		_rounded.radius = 0.5
		_rounded.height = 1.0
		_rounded.radial_segments = 12
		_rounded.rings = 5
	return _rounded

static func cube() -> BoxMesh:
	if _cube == null:
		_cube = BoxMesh.new()
	return _cube

static func gem() -> PrismMesh:
	if _gem == null:
		_gem = PrismMesh.new()
		_gem.size = Vector3.ONE
	return _gem

static func plate(kind: StringName) -> ArrayMesh:
	if _plates.has(kind):
		return _plates[kind]
	var points := PackedVector2Array()
	match kind:
		&"chest":
			points = PackedVector2Array([Vector2(-0.5, 0.39), Vector2(-0.34, 0.5), Vector2(0.34, 0.5),
				Vector2(0.50, 0.39), Vector2(0.45, -0.16), Vector2(0.23, -0.36),
				Vector2(0, -0.50), Vector2(-0.23, -0.36), Vector2(-0.45, -0.16)])
		&"shield":
			points = PackedVector2Array([Vector2(-0.50, 0.34), Vector2(-0.36, 0.48), Vector2(0, 0.44),
				Vector2(0.36, 0.48), Vector2(0.50, 0.34), Vector2(0.44, -0.12),
				Vector2(0.24, -0.36), Vector2(0, -0.54), Vector2(-0.24, -0.36), Vector2(-0.44, -0.12)])
		&"diamond":
			points = PackedVector2Array([Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0.5, 0), Vector2(0, -0.5)])
		_:
			points = PackedVector2Array([Vector2(-0.5, 0.31), Vector2(-0.5, 0.08), Vector2(0, -0.39),
				Vector2(0.5, 0.08), Vector2(0.5, 0.31), Vector2(0, -0.15)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	if kind == &"chevron":
		var face := Geometry2D.triangulate_polygon(points)
		for i in range(0, face.size(), 3):
			for index in [face[i + 2], face[i + 1], face[i]]:
				surface.add_vertex(Vector3(points[index].x, points[index].y, -0.36))
	else:
		for i in range(points.size()):
			var a := _edge(points[i], 1.0, 0.12)
			var b := _edge(points[(i + 1) % points.size()], 1.0, 0.12)
			var c := _edge(points[i], 0.83, -0.32)
			var d := _edge(points[(i + 1) % points.size()], 0.83, -0.32)
			_triangle(surface, a, d, b)
			_triangle(surface, c, d, a)
			_triangle(surface, d, c, Vector3(0, 0.025, -0.49))
	surface.generate_normals()
	var mesh := surface.commit()
	_plates[kind] = mesh
	return mesh

static func _edge(point: Vector2, gain: float, depth: float) -> Vector3:
	return Vector3(point.x * gain, point.y * gain, depth)

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

static func cloth_piece(lower: bool) -> ArrayMesh:
	if _cloth.has(lower):
		return _cloth[lower]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for i in range(steps):
		var a := i * 2.0 / steps - 1.0
		var b := (i + 1) * 2.0 / steps - 1.0
		var top_a := _fold(a, 0.0, lower)
		var top_b := _fold(b, 0.0, lower)
		var bottom_a := _fold(a, 1.0, lower)
		var bottom_b := _fold(b, 1.0, lower)
		_triangle(surface, top_a, bottom_b, top_b)
		_triangle(surface, top_a, bottom_a, bottom_b)
	surface.generate_normals()
	var mesh := surface.commit()
	_cloth[lower] = mesh
	return mesh

static func _fold(side: float, t: float, lower: bool) -> Vector3:
	var spread := lerpf(0.78 if lower else 0.48, 1.0 if lower else 0.78, t)
	var bend := 0.08 * sin(side * PI * 3.3) + (1.0 - absf(side)) * 0.13
	return Vector3(side * spread * 0.5, -t + (0.08 * absf(side) * t if lower else 0.0), bend)
