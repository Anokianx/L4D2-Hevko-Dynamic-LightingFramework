::Hevko2_0_0.Install({
	id = "example.health_delta"
	version = "1.0.0"
	api = 2
	requires = ["health_delta"]
}, function(mod)
{
	mod.RegisterWeapon("weapon_rifle", {
		author = "Anokianx"
		provider = "health_delta"
		mode = "scalar"
		varName = "$hevko_t"
		defaultValue = "0.000"
		lerpSpeed = 4.2
		thresholds = {
			step = 20.0
		}
		materials = [
			"models/weapons/v_models/your_mod/glow_layer"
		]
	})
})
