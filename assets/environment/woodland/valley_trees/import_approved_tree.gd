@tool
extends EditorScenePostImport

const FOLIAGE_SHADER := preload("res://assets/environment/woodland/foliage.gdshader")
const BARK_NORMAL := "res://assets/environment/woodland/textures/valley_root/T_ValleyRootBark_NormalGL.png"
const FOLIAGE_WIND_AMPLITUDE := 0.07


func _post_import(scene: Node) -> Object:
	var leaf_materials: Dictionary[Material, ShaderMaterial] = {}
	for child in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (child as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var source := mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null or not source.resource_name.begins_with("tree_"):
				continue
			# GLB loads the color channel without enabling it on the imported material.
			source.vertex_color_use_as_albedo = bool(mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR)
			if source.resource_name.begins_with("tree_wood"):
				_apply_bark_detail(source)
			if not source.resource_name.begins_with("tree_foliage"):
				continue
			if not leaf_materials.has(source):
				leaf_materials[source] = _breeze_material(source, mesh.get_aabb().end.y)
			mesh.surface_set_material(surface, leaf_materials[source])
	return scene


func _apply_bark_detail(material: BaseMaterial3D) -> void:
	if material.normal_texture != null:
		return
	var normal := load(BARK_NORMAL) as Texture2D if ResourceLoader.exists(BARK_NORMAL) else null
	if normal == null:
		# Fresh imports can process the model before the PNG.
		var image := Image.load_from_file(BARK_NORMAL)
		if image == null or image.is_empty():
			return
		image.generate_mipmaps(true)
		normal = ImageTexture.create_from_image(image)
		normal.resource_path = BARK_NORMAL
	material.normal_texture = normal
	material.normal_enabled = true
	material.normal_scale = 0.48
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.65


func _breeze_material(source: BaseMaterial3D, canopy_top: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FOLIAGE_SHADER
	material.resource_name = source.resource_name
	material.set_shader_parameter("base_color", source.albedo_color)
	material.set_shader_parameter("roughness", source.roughness)
	material.set_shader_parameter("shininess", source.metallic_specular)
	material.set_shader_parameter("plant_height", maxf(canopy_top, 0.07))
	material.set_shader_parameter("wind_amplitude", FOLIAGE_WIND_AMPLITUDE)
	material.set_shader_parameter("vertex_tint", 1.0 if source.vertex_color_use_as_albedo else 0.0)
	if source.albedo_texture != null:
		material.set_shader_parameter("color_map", source.albedo_texture)
		material.set_shader_parameter("use_color_map", true)
	if source.normal_enabled and source.normal_texture != null:
		material.set_shader_parameter("normal_map", source.normal_texture)
		material.set_shader_parameter("normal_strength", source.normal_scale)
	return material
