# Run before tools/bake_window.py. Export the actual HD triangles in candle space.
extends SceneTree

func _initialize():
	var scene = load("res://Main.tscn").instantiate()
	var table = scene.get_node("Table/MeshInstance3D")
	var candle = scene.get_node("Candle/MeshInstance3D")
	var transform = (candle.get_parent().transform * candle.transform).affine_inverse() * (table.get_parent().transform * table.transform)
	var triangles = preload("res://models/table_hd.res").get_faces()
	var coords = PackedVector3Array()
	for vertex in triangles:
		var p = transform * vertex
		coords.append(Vector3(p.x,-p.z,p.y))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var file = FileAccess.open("res://build/wax_table.bin",FileAccess.WRITE)
	file.store_buffer(coords.to_byte_array())
	file.close()
	scene.free()
	quit()
