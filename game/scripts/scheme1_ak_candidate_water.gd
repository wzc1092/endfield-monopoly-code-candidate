extends RefCounted
# Candidate-only moving surface/strand shading, no vertex/collision movement
# or changes to formal map/economy. Not a fluid simulation.
static func apply(node:Node3D)->Dictionary:
	var surface=ShaderMaterial.new();surface.shader=preload("res://shaders/scheme1_ak_candidate_water.gdshader");surface.set_shader_parameter("surface_mode",true)
	var strand=ShaderMaterial.new();strand.shader=surface.shader;strand.set_shader_parameter("surface_mode",false);strand.set_shader_parameter("water_tint",Vector3(.44,.68,.69))
	var rows:Array=[]
	for m in node.find_children("*","MeshInstance3D",true,false):
		var name=String(m.name);var mode=""
		if name.contains("ClosedRecessedTurquoiseWater") or name.contains("UpperPoolClosedTurquoiseWater") or name.contains("SpringClosedWaterDisc") or name.contains("ALCanalClosedVisibleWater"):mode="surface";m.material_override=surface
		elif name.contains("FallingStream") or name.contains("ClosedJetArc"):mode="strand";m.material_override=strand
		if not mode.is_empty():rows.append({"mesh":name,"mode":mode})
	return {"meshes":rows,"scope":"Candidate TIME-driven ripple/flow fragment shading only; unchanged positions/collisions; not fluid/particle physics or art acceptance."}
