@tool
extends EditorScenePostImport
## Post-import script for the Quaternius gun FBXs (story 028). Their material colours are Blender's linear values,
## which the FBX importer stores as sRGB albedo, so the guns render near black. This converts each
## StandardMaterial3D albedo from linear to sRGB once, at import, so the viewmodel, the weapon box and the tossed
## gun all get the pack's intended colours. Set it as `import_script/path` in a model's `.import` file.


func _post_import(scene: Node) -> Object:
	var done: Dictionary = {}
	_fix(scene, done)
	return scene


## Converts the albedo of every StandardMaterial3D under node, each material once.
func _fix(node: Node, done: Dictionary) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var mat: StandardMaterial3D = mesh.surface_get_material(s) as StandardMaterial3D
			if mat != null and not done.has(mat.get_instance_id()):
				done[mat.get_instance_id()] = true
				mat.albedo_color = mat.albedo_color.linear_to_srgb()
	for child: Node in node.get_children():
		_fix(child, done)
