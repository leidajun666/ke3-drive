class_name MatUtil
extends RefCounted
## 材质工厂


static func flat(color: Color, roughness: float = 0.9, metallic: float = 0.0, cull_off: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if cull_off:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func emissive(color: Color, energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func glass(color: Color = Color(0.12, 0.16, 0.2, 0.86)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.12
	m.metallic = 0.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
