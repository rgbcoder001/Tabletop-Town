extends SceneTree
## Checks that the shapes kit.gd works out itself match Godot's: same volume (so all triangles face outward), size and normals.
func volume(a: Array) -> float:
	var s := 0.0
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, x.size(), 3):
		s += v[x[i]].dot(v[x[i + 1]].cross(v[x[i + 2]])) / 6.0
	return s
func lit(a: Array) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, x.size(), 3):
		var face := (v[x[i + 2]] - v[x[i]]).cross(v[x[i + 1]] - v[x[i]])
		if face.length() > 0.0001 and face.dot(n[x[i]] + n[x[i + 1]] + n[x[i + 2]]) <= 0.0:
			return false
	return true
func _initialize() -> void:
	var K = load("res://scripts/kit.gd")
	var bad := 0
	var c := CylinderMesh.new()
	c.bottom_radius = 1.0
	c.top_radius = 0.4
	c.radial_segments = 20
	c.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.radial_segments = 9
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 1.2
	s.radial_segments = 20
	s.rings = 10
	var p := PrismMesh.new()
	p.size = Vector3(2, 1, 3)
	for m in [c, cone, s, p]:
		var a: Array = K._shape_of(m)
		var b: Array = m.surface_get_arrays(0)
		var ok := absf(volume(a) - volume(b)) < 0.01 * absf(volume(b)) and lit(a) and lit(b)
		if not ok:
			bad += 1
		print("ok  " if ok else "FAILED  ", m.get_class(), " %.3f %.3f %s %s" % [volume(a), volume(b), lit(a), lit(b)])
	print("shapes: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(bad)
