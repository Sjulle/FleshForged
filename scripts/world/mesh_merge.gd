class_name MeshMerge
extends RefCounted
## Merges many small meshes into one mesh per material (Phase 5, phone
## performance: every MeshInstance3D is a draw call, and a spine prop was ~150
## of them). Used by the props (`PropBase._merge_static`) and the enemy bodies
## (their rigid parts). Only meshes with a `material_override` are merged.
## Each vertex carries its part's own local position (CUSTOM0) and scale
## (CUSTOM1), so `shaders/prop.gdshader` keeps its noise, lumps and swell the
## same as on the separate parts. Bulk array work is native; only the index
## offsets loop.


## Merges the meshes under `root` (in `root`'s space) and returns the new
## merged MeshInstance3Ds (added to `root`). Nodes in `keep` (and what's under
## them) stay as they are. `deep`: also walk into child Node3Ds (they must
## not move later); otherwise only `root`'s direct mesh children.
static func merge(root: Node3D, keep: Array = [], deep: bool = true) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	if OS.is_debug_build() and "--nomerge" in OS.get_cmdline_user_args():  # Debug: compare the look.
		return made
	var groups := {}  # Material -> [[MeshInstance3D, Transform3D in root's space]]
	_collect(root, Transform3D.IDENTITY, keep, deep, groups)
	var cache := {}  # Mesh -> its surface arrays (shared meshes are read once).
	for mat in groups:
		var list: Array = groups[mat]
		if list.size() < 2:
			continue
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var local := PackedVector3Array()
		var scales := PackedVector3Array()
		var indices := PackedInt32Array()
		var layers := 0
		for entry in list:
			var mi: MeshInstance3D = entry[0]
			var xf: Transform3D = entry[1]
			layers |= mi.layers
			if not cache.has(mi.mesh):
				var surfaces := []
				for s in mi.mesh.get_surface_count():
					surfaces.append(mi.mesh.surface_get_arrays(s))
				cache[mi.mesh] = surfaces
			var normal_xf := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
			var part_scale := xf.basis.get_scale().abs()
			for arrays: Array in cache[mi.mesh]:
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var count := v.size()
				var base := verts.size()
				verts.append_array(xf * v)
				var n = arrays[Mesh.ARRAY_NORMAL]
				normals.append_array(normal_xf * (n as PackedVector3Array) if n != null and (n as PackedVector3Array).size() == count
						else _filled_vec3(count, Vector3.UP))
				var c = arrays[Mesh.ARRAY_COLOR]
				if c != null and (c as PackedColorArray).size() == count:
					colors.append_array(c)
				else:
					var white := PackedColorArray()
					white.resize(count)
					white.fill(Color.WHITE)
					colors.append_array(white)
				local.append_array(v)
				scales.append_array(_filled_vec3(count, part_scale))
				var idx = arrays[Mesh.ARRAY_INDEX]
				var src: PackedInt32Array = idx if idx != null and (idx as PackedInt32Array).size() > 0 else PackedInt32Array(range(count))
				var start := indices.size()
				indices.resize(start + src.size())
				for k in src.size():
					indices[start + k] = src[k] + base
			mi.get_parent().remove_child(mi)
			mi.free()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_CUSTOM0] = local.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = scales.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
				| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var merged := MeshInstance3D.new()
		merged.mesh = mesh
		merged.material_override = mat
		merged.layers = layers
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(merged)
		made.append(merged)
	return made


static func _filled_vec3(count: int, value: Vector3) -> PackedVector3Array:
	var a := PackedVector3Array()
	a.resize(count)
	a.fill(value)
	return a


static func _collect(node: Node, xf: Transform3D, keep: Array, deep: bool, groups: Dictionary) -> void:
	for child in node.get_children():
		if child in keep or not child is Node3D:
			continue
		var mi := child as MeshInstance3D
		if mi != null and mi.material_override != null and mi.mesh != null and mi.visible \
				and mi.material_overlay == null and child.get_child_count() == 0:
			var mat := mi.material_override
			if not groups.has(mat):
				groups[mat] = []
			groups[mat].append([mi, xf * mi.transform])
		elif deep:
			_collect(child, xf * (child as Node3D).transform, keep, deep, groups)
