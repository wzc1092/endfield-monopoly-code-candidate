extends RefCounted

# Candidate-only ground/water layers. They never become playable cells,
# click targets or automatic navigation; gameplay still reads the board graph.
static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color=color;result.roughness=.94
	return result

static func build(finished: bool=false, regional_material: Material=null) -> Node3D:
	var garden := Node3D.new();garden.name="AE_SeparateGroundWaterBanks"
	var ground := MeshInstance3D.new();ground.name="OpenTerrainSurface"
	var plane := PlaneMesh.new();plane.size=Vector2(8.25,8.25);ground.mesh=plane
	ground.position=Vector3(-19.375,-.084,.625)
	var soil := material(Color.WHITE)
	var noise := FastNoiseLite.new();noise.seed=101;noise.frequency=.035
	var image := Image.create(256,256,false,Image.FORMAT_RGB8)
	for x in range(256):
		for y in range(256):
			var value := (noise.get_noise_2d(x,y)+1)*.5
			image.set_pixel(x,y,Color(.24,.28,.18).lerp(Color(.40,.42,.30),value))
	soil.albedo_texture=ImageTexture.create_from_image(image)
	ground.material_override=soil;garden.add_child(ground)
	if finished and regional_material!=null:ground.material_override=regional_material
	var bank_material := material(Color(.52,.52,.46))
	var ponds := [
		PackedVector2Array([Vector2(-22.1,-.4),Vector2(-22,-2.3),Vector2(-20.8,-2.9),Vector2(-20.65,-1.6),Vector2(-20.7,.2),Vector2(-21.2,.75),Vector2(-21.8,.5)]),
		PackedVector2Array([Vector2(-20.4,-.4),Vector2(-18.9,-1.7),Vector2(-17,-2.5),Vector2(-15.65,-1.7),Vector2(-15.7,.5),Vector2(-16.2,1.2),Vector2(-17.55,1),Vector2(-18.1,1.7),Vector2(-17.65,3.65),Vector2(-18.5,4.25),Vector2(-20.45,3.1)])]
	for index in range(ponds.size()):
		var polygon: PackedVector2Array=ponds[index]
		if finished: polygon=rounded_polygon(polygon,.23)
		var surface := MeshInstance3D.new();surface.name="IndependentWater_"+str(index)
		var arrays: Array=[];arrays.resize(Mesh.ARRAY_MAX)
		var vertices := PackedVector3Array();var normals := PackedVector3Array();var uvs := PackedVector2Array()
		for point in polygon:
			vertices.append(Vector3(point.x,.015,point.y));normals.append(Vector3.UP);uvs.append(point*.2)
		var indices := Geometry2D.triangulate_polygon(polygon)
		for i in range(0,indices.size(),3):
			var a := vertices[indices[i]];var b := vertices[indices[i+1]];var c := vertices[indices[i+2]]
			# Godot's visible front face uses clockwise winding; normals remain up.
			if (b-a).cross(c-a).y>0:
				var swap := indices[i+1];indices[i+1]=indices[i+2];indices[i+2]=swap
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
		var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);surface.mesh=mesh
		var water := ShaderMaterial.new();water.shader=preload("res://shaders/map_f_scenic_water.gdshader")
		water.set_shader_parameter("base_color",Color("5d9d91"));water.set_shader_parameter("deep_color",Color("347c78"));water.set_shader_parameter("ripple_strength",.18)
		# Retain the existing opaque water shader and its back-face culling.
		surface.material_override=water;garden.add_child(surface)
		for edge in range(polygon.size()):
			var a: Vector2=polygon[edge];var b: Vector2=polygon[(edge+1)%polygon.size()]
			var border := MeshInstance3D.new();border.name="StoneShore_"+str(index)+"_"+str(edge)
			var box := BoxMesh.new();box.size=Vector3(a.distance_to(b)+.08,.14,.16);border.mesh=box
			border.position=Vector3((a.x+b.x)/2,-.004,(a.y+b.y)/2);border.rotation.y=-atan2(b.y-a.y,b.x-a.x)
			border.material_override=bank_material;garden.add_child(border)
	return garden

static func rounded_polygon(input: PackedVector2Array, radius: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(input.size()):
		var corner: Vector2=input[i]
		var previous: Vector2=input[(i-1+input.size())%input.size()]
		var next: Vector2=input[(i+1)%input.size()]
		var distance := minf(radius,minf(corner.distance_to(previous),corner.distance_to(next))*.22)
		var a := corner+(previous-corner).normalized()*distance
		var b := corner+(next-corner).normalized()*distance
		for step in range(4):
			var t := step/3.0
			result.append((1-t)*(1-t)*a+2*(1-t)*t*corner+t*t*b)
	return result
