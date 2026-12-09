if ("Hevko" in getroottable())
{
	IncludeScript("hevko/events/kill_events", getroottable())

	::Hevko.RegisterKillEvents("weapon_rifle_ak47", {
		author = "Anokianx"
		streakWindow = 5.0
		maxStreak = 5
		streakOnCommon = false
		streakOnCommonHeadshot = true
		streakOnSpecial = true
		streakOnBoss = true
		streakSounds = [
			"weapons/rifle_ak47/your_mod/kill_s1.wav",
			"weapons/rifle_ak47/your_mod/kill_s2.wav",
			"weapons/rifle_ak47/your_mod/kill_s3.wav",
			"weapons/rifle_ak47/your_mod/kill_s4.wav",
			"weapons/rifle_ak47/your_mod/kill_s5.wav"
		]
		bossSound = "weapons/rifle_ak47/your_mod/kill_boss.wav"
		headshotParticle = "your_headshot_kill_fx"
		specialParticle = "your_special_kill_fx"
		bossParticle = "your_boss_kill_fx"
		killVar = "$hevko_kill"
		killDuration = 0.70
		killMaterials = [
			"models/weapons/v_models/your_mod/glow_layer"
		]
	})
}
