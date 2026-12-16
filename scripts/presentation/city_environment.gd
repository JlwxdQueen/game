extends RefCounted

# Exact accepted environment settings, shared by game and isolated art scene.
static func build(parent: Node3D) -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("647b8d")
	sky_material.sky_horizon_color = Color("b7c0bd")
	sky_material.ground_bottom_color = Color("424d51")
	sky_material.ground_horizon_color = Color("a0aaa7")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_color = Color("8495a4")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c4c5c6")
	environment.ambient_light_energy = 0.55
	environment.ambient_light_sky_contribution = 0.0
	environment.ssao_enabled = true
	environment.ssao_radius = 0.95
	environment.ssao_intensity = 2.25
	environment.ssao_detail = 0.85
	environment.ssao_light_affect = 0.65
	environment.ssr_enabled = true
	environment.ssr_max_steps = 32
	environment.glow_enabled = false
	environment.glow_intensity = 0.35
	environment.fog_enabled = false
	environment.fog_light_color = Color("a7b5b7")
	environment.fog_density = 0.00018
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	parent.add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, -30, 0)
	sun.light_color = Color("e2e1dc")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.light_angular_distance = 5.0
	sun.directional_shadow_max_distance = 110.0
	parent.add_child(sun)
