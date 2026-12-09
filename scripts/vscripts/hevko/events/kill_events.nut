if ("Hevko" in getroottable() && !("KillEvents" in ::Hevko))
{
	local kev = {
		AUTHOR = "Anokianx"
		Configs = {}
		Players = {}
		PrecachedSnd = {}
		PrecachedPt = {}
		RecentVictims = {}
		ActiveParticles = []
	}

	local NON_GUN_WEAPONS = {
		inferno = true
		molotov = true
		pipe_bomb = true
		vomitjar = true
		entityflame = true
		world = true
		trigger_hurt = true
		prop_physics = true
		env_explosion = true
		insect_swarm = true
	}

	local SPECIAL_NAMES = {
		smoker = true
		boomer = true
		hunter = true
		spitter = true
		jockey = true
		charger = true
	}

	local function PrecacheSndList(sounds)
	{
		if (!sounds) return
		foreach (s in sounds)
		{
			if (s && s.len() > 0 && !(s in kev.PrecachedSnd))
			{
				try { PrecacheSound(s) } catch (e) {}
				kev.PrecachedSnd[s] <- true
			}
		}
	}

	local function PrecachePtOne(effName)
	{
		if (!effName || effName.len() == 0) return
		if (effName in kev.PrecachedPt) return
		try
		{
			PrecacheEntityFromTable({
				classname = "info_particle_system"
				effect_name = effName
			})
		}
		catch (e) {}
		kev.PrecachedPt[effName] <- true
	}

	local function PrecacheCfg(cfg)
	{
		PrecacheSndList(cfg.streakSounds)
		PrecacheSndList(cfg.precacheSounds)
		if (cfg.commonSound.len() > 0) PrecacheSndList([cfg.commonSound])
		if (cfg.headshotSound.len() > 0) PrecacheSndList([cfg.headshotSound])
		if (cfg.specialSound.len() > 0) PrecacheSndList([cfg.specialSound])
		if (cfg.bossSound.len() > 0) PrecacheSndList([cfg.bossSound])
		PrecachePtOne(cfg.commonParticle)
		PrecachePtOne(cfg.headshotParticle)
		PrecachePtOne(cfg.specialParticle)
		PrecachePtOne(cfg.bossParticle)
	}

	local function PrecacheAll()
	{
		kev.PrecachedSnd.clear()
		kev.PrecachedPt.clear()
		foreach (_, cfg in kev.Configs)
		{
			PrecacheCfg(cfg)
		}
	}

	local function PlaySoundFor(player, wav, vol, pitch)
	{
		if (!player || !player.IsValid() || !wav || wav.len() == 0) return
		if (!(wav in kev.PrecachedSnd))
		{
			try { PrecacheSound(wav) } catch (e) {}
			kev.PrecachedSnd[wav] <- true
		}
		local ok = false
		try
		{
			EmitAmbientSoundOn(wav, vol, 75, pitch, player)
			ok = true
		}
		catch (e) {}
		if (!ok)
		{
			try { EmitSoundOn(wav, player) } catch (e2) {}
		}
	}

	local function PruneParticles(maxCount)
	{
		local alive = []
		foreach (pt in kev.ActiveParticles)
		{
			if (pt && pt.IsValid()) alive.append(pt)
		}
		while (alive.len() >= maxCount && alive.len() > 0)
		{
			local oldPt = alive[0]
			alive.remove(0)
			if (oldPt && oldPt.IsValid())
			{
				try
				{
					DoEntFire("!self", "Stop", "", 0.0, null, oldPt)
					DoEntFire("!self", "Kill", "", 0.02, null, oldPt)
				}
				catch (e) {}
			}
		}
		kev.ActiveParticles = alive
	}

	local function SpawnWorldParticle(effName, pos, stopTime, killTime, maxActive)
	{
		if (!effName || effName.len() == 0 || pos == null) return null
		PrecachePtOne(effName)
		PruneParticles(maxActive)
		local pt = null
		try
		{
			pt = SpawnEntityFromTable("info_particle_system", {
				effect_name = effName
				origin = pos
				angles = "0 0 0"
				start_active = "1"
			})
		}
		catch (e) { pt = null }
		if (!pt || !pt.IsValid()) return null
		try
		{
			DoEntFire("!self", "Start", "", 0.02, null, pt)
			DoEntFire("!self", "Stop", "", stopTime, null, pt)
			DoEntFire("!self", "Kill", "", killTime, null, pt)
		}
		catch (e) {}
		kev.ActiveParticles.append(pt)
		return pt
	}

	local function ResolveKillKey(wep)
	{
		if (!wep || !wep.IsValid()) return null
		local cls = wep.GetClassname()
		if (cls == "weapon_melee")
		{
			local mname = NetProps.GetPropString(wep, "m_strMapSetScriptName")
			if (mname && mname.len() > 0)
			{
				local mkey = cls + ":" + mname
				if (mkey in kev.Configs) return mkey
			}
		}
		if (cls in kev.Configs) return cls
		return null
	}

	local function ResolveAttackerMatch(attacker, params)
	{
		if (!attacker || !attacker.IsValid() || !attacker.IsPlayer() || !attacker.IsSurvivor()) return null
		if (("blast" in params) && params.blast) return null
		if (("minigun" in params) && params.minigun) return null
		local wep = attacker.GetActiveWeapon()
		local activeKey = ResolveKillKey(wep)
		if (activeKey == null) return null
		if (("weapon" in params) && params.weapon != null)
		{
			local pw = ""
			try { pw = params.weapon.tostring().tolower() } catch (e) { pw = "" }
			if (pw.len() > 0)
			{
				if (pw in NON_GUN_WEAPONS) return null
				local pref = "weapon_" + pw
				local ok = (activeKey == pref || activeKey == pw || activeKey == ("weapon_melee:" + pw) || (activeKey == "weapon_melee" && pw == "melee"))
				if (!ok) return null
			}
		}
		local cfg = kev.Configs[activeKey]
		if (!cfg.includeBots && IsPlayerABot(attacker)) return null
		return { key = activeKey, cfg = cfg, wep = wep }
	}

	local function GetPlayerState(player)
	{
		local pid = player.GetEntityIndex()
		if (!(pid in kev.Players))
		{
			kev.Players[pid] <- {
				player = player
				activeKey = null
				vmEnt = null
				ctrlKey = null
				kCtrls = []
				lastK = "0.000"
				killStart = -100.0
				killUntil = -100.0
				killDur = 0.65
				streak = 0
				lastStreakTime = -100.0
				lastSoundTime = -100.0
				lastCommonSoundTime = -100.0
				lastHsPtTime = -100.0
				lastSpPtTime = -100.0
			}
		}
		local st = kev.Players[pid]
		st.player = player
		return st
	}

	local function ReleaseList(list, resetVal)
	{
		if (!list) return
		foreach (c in list)
		{
			if (c && c.IsValid())
			{
				if (resetVal != null)
				{
					DoEntFire("!self", "SetMaterialVar", resetVal, 0.0, null, c)
					DoEntFire("!self", "Kill", "", 0.06, null, c)
				}
				else
				{
					DoEntFire("!self", "Kill", "", 0.0, null, c)
				}
			}
		}
	}

	local function ReleasePlayerCtrls(st, resetVal)
	{
		ReleaseList(st.kCtrls, resetVal)
		st.kCtrls = []
		st.vmEnt = null
		st.ctrlKey = null
		st.lastK = "0.000"
	}

	local function EnsurePlayerCtrls(st, vm, key, cfg)
	{
		if (!vm || !vm.IsValid()) return false
		if (cfg.killMaterials.len() == 0) return false
		if (st.vmEnt == vm && st.ctrlKey == key && st.kCtrls.len() > 0)
		{
			local ok = true
			foreach (c in st.kCtrls)
			{
				if (!c || !c.IsValid()) { ok = false; break }
			}
			if (ok) return true
		}
		ReleasePlayerCtrls(st, "0.000")
		st.vmEnt = vm
		st.ctrlKey = key
		foreach (mat in cfg.killMaterials)
		{
			local ck = ::Hevko.SpawnControl(vm, { material = mat, varName = cfg.killVar }, "0.000")
			if (ck) st.kCtrls.append(ck)
		}
		return true
	}

	local function CheckVictimTier(victimIdx, tier, now)
	{
		if (victimIdx <= 0) return true
		if (victimIdx in kev.RecentVictims)
		{
			local prev = kev.RecentVictims[victimIdx]
			if ((now - prev.t) < 0.40 && prev.tier >= tier) return false
		}
		kev.RecentVictims[victimIdx] <- { t = now, tier = tier }
		if (kev.RecentVictims.len() > 48)
		{
			local stale = []
			foreach (k, v in kev.RecentVictims)
			{
				if ((now - v.t) > 1.0) stale.append(k)
			}
			foreach (k in stale) kev.RecentVictims.rawdelete(k)
		}
		return true
	}

	local function DispatchKill(attacker, match, victim, victimIdx, targetType, isHeadshot, isSpecial, isBoss, ztype, now)
	{
		local cfg = match.cfg
		local st = GetPlayerState(attacker)

		local tier = 1
		if (isBoss) tier = 4
		else if (isSpecial) tier = 3
		else if (isHeadshot) tier = 2

		local qualifiesStreak = false
		if (isBoss && cfg.streakOnBoss) qualifiesStreak = true
		else if (isSpecial && cfg.streakOnSpecial) qualifiesStreak = true
		else if (isHeadshot && cfg.streakOnCommonHeadshot) qualifiesStreak = true
		else if (cfg.streakOnCommon) qualifiesStreak = true

		local willPt = false
		if (isBoss && cfg.bossParticle.len() > 0) willPt = true
		else if (isSpecial && cfg.specialParticle.len() > 0) willPt = true
		else if (isHeadshot && cfg.headshotParticle.len() > 0) willPt = true
		else if (cfg.commonParticle.len() > 0) willPt = true

		local willCommonSnd = (tier == 1 && cfg.commonSound.len() > 0)
		local willCb = (cfg.onKill != null && (qualifiesStreak || isSpecial || isBoss || cfg.notifyAllCommon))
		if (!qualifiesStreak && !willPt && !willCb && !willCommonSnd && !isSpecial && !isBoss) return
		if (!CheckVictimTier(victimIdx, tier, now)) return

		local pos = null
		if (victim && victim.IsValid())
		{
			try { pos = victim.GetOrigin() } catch (e) { pos = null }
		}
		if (pos != null && pos.LengthSqr() > 1.0)
		{
			local zOff = cfg.commonOffsetZ
			if (targetType == "tank") zOff = cfg.tankOffsetZ
			else if (targetType == "witch") zOff = cfg.witchOffsetZ
			else if (isSpecial) zOff = cfg.specialOffsetZ
			else if (isHeadshot) zOff = cfg.headshotOffsetZ
			pos = Vector(pos.x, pos.y, pos.z + zOff)
		}
		else
		{
			pos = null
		}

		if (qualifiesStreak)
		{
			if ((now - st.lastStreakTime) > cfg.streakWindow)
			{
				st.streak = 0
			}
			st.streak += 1
			if (isBoss && cfg.bossSetsMaxStreak && st.streak < cfg.maxStreak)
			{
				st.streak = cfg.maxStreak
			}
			if (st.streak > cfg.maxStreak)
			{
				st.streak = cfg.maxStreak
			}
			st.lastStreakTime = now
		}

		local effName = ""
		local ptStop = cfg.particleStopTime
		local ptLife = cfg.particleLifetime
		local allowPt = false
		if (isBoss && cfg.bossParticle.len() > 0)
		{
			effName = cfg.bossParticle
			ptStop = cfg.bossParticleStopTime
			ptLife = cfg.bossParticleLifetime
			allowPt = true
		}
		else if (isSpecial && cfg.specialParticle.len() > 0)
		{
			if ((now - st.lastSpPtTime) >= cfg.specialParticleCooldown)
			{
				effName = cfg.specialParticle
				st.lastSpPtTime = now
				allowPt = true
			}
		}
		else if (isHeadshot && cfg.headshotParticle.len() > 0)
		{
			if ((now - st.lastHsPtTime) >= cfg.headshotParticleCooldown)
			{
				effName = cfg.headshotParticle
				st.lastHsPtTime = now
				allowPt = true
			}
		}
		else if (cfg.commonParticle.len() > 0)
		{
			if ((now - st.lastHsPtTime) >= cfg.headshotParticleCooldown)
			{
				effName = cfg.commonParticle
				st.lastHsPtTime = now
				allowPt = true
			}
		}
		if (allowPt && effName.len() > 0 && pos != null)
		{
			SpawnWorldParticle(effName, pos, ptStop, ptLife, cfg.maxActiveParticles)
		}

		if (!IsPlayerABot(attacker))
		{
			if (isBoss && cfg.bossSound.len() > 0)
			{
				PlaySoundFor(attacker, cfg.bossSound, cfg.bossSoundVolume, 100)
				st.lastSoundTime = now
			}
			else if (qualifiesStreak)
			{
				local cd = isSpecial ? cfg.specialSoundCooldown : cfg.soundCooldown
				if ((now - st.lastSoundTime) >= cd)
				{
					local wav = ""
					local vol = cfg.streakVolume
					if (isSpecial && cfg.specialSound.len() > 0 && cfg.streakSounds.len() == 0)
					{
						wav = cfg.specialSound
					}
					else if (cfg.streakSounds.len() > 0)
					{
						local idx = st.streak - 1
						if (idx < 0) idx = 0
						if (idx >= cfg.streakSounds.len()) idx = cfg.streakSounds.len() - 1
						wav = cfg.streakSounds[idx]
					}
					else if (isHeadshot && cfg.headshotSound.len() > 0)
					{
						wav = cfg.headshotSound
					}
					if (wav.len() > 0)
					{
						local pitch = 100
						if (cfg.streakPitchStep != 0 && cfg.streakSounds.len() == 1)
						{
							pitch = 100 + (st.streak - 1) * cfg.streakPitchStep
							if (pitch > 220) pitch = 220
							if (pitch < 50) pitch = 50
						}
						PlaySoundFor(attacker, wav, vol, pitch)
						if (isSpecial && cfg.specialSound.len() > 0 && cfg.streakSounds.len() > 0)
						{
							PlaySoundFor(attacker, cfg.specialSound, cfg.specialSoundVolume, 100)
						}
						st.lastSoundTime = now
					}
				}
			}
			else if (willCommonSnd)
			{
				if ((now - st.lastCommonSoundTime) >= cfg.commonSoundCooldown && (now - st.lastSoundTime) >= 0.30)
				{
					PlaySoundFor(attacker, cfg.commonSound, cfg.commonSoundVolume, 100)
					st.lastCommonSoundTime = now
				}
			}
		}

		if (cfg.killDuration > 0.0 && (qualifiesStreak || isSpecial || isBoss))
		{
			st.killStart = now
			st.killDur = cfg.killDuration
			st.killUntil = now + cfg.killDuration
		}

		if (cfg.onKill != null && (qualifiesStreak || isSpecial || isBoss || cfg.notifyAllCommon))
		{
			local info = {
				targetType = targetType
				streak = st.streak
				maxStreak = cfg.maxStreak
				isHeadshot = isHeadshot
				isSpecial = isSpecial
				isBoss = isBoss
				zombieType = ztype
				pos = pos
				victim = victim
				now = now
			}
			try { cfg.onKill(attacker, match.wep, info) } catch (e) {}
		}
	}

	local function OnPlayerDeath(params)
	{
		if (!("attacker" in params)) return
		local attacker = null
		try { attacker = GetPlayerFromUserID(params.attacker) } catch (e) { attacker = null }
		local match = ResolveAttackerMatch(attacker, params)
		if (match == null) return

		local vic = null
		local vIdx = -1
		if (("userid" in params) && params.userid != 0)
		{
			try { vic = GetPlayerFromUserID(params.userid) } catch (e) { vic = null }
		}
		if ((!vic || !vic.IsValid()) && ("entityid" in params) && params.entityid > 0)
		{
			try { vic = EntIndexToHScript(params.entityid) } catch (e) { vic = null }
			vIdx = params.entityid
		}
		if (!vic || !vic.IsValid() || vic == attacker) return
		if (vIdx <= 0)
		{
			try { vIdx = vic.GetEntityIndex() } catch (e) { vIdx = -1 }
		}
		if (vic.IsPlayer())
		{
			local isSurv = false
			try { isSurv = vic.IsSurvivor() } catch (e) { isSurv = false }
			if (isSurv) return
		}

		local ztype = -1
		try { ztype = vic.GetZombieType() } catch (e) { ztype = -1 }
		if (ztype < 0)
		{
			try { ztype = NetProps.GetPropInt(vic, "m_zombieClass") } catch (e) { ztype = -1 }
		}
		if (ztype == 9) return

		local vname = ""
		if (("victimname" in params) && params.victimname != null)
		{
			try { vname = params.victimname.tostring().tolower() } catch (e) { vname = "" }
		}
		local vcls = ""
		try { vcls = vic.GetClassname().tolower() } catch (e) { vcls = "" }

		local targetType = "common"
		local isSpecial = false
		local isBoss = false
		if (ztype == 8 || vname == "tank")
		{
			targetType = "tank"
			isSpecial = true
			isBoss = true
		}
		else if (ztype == 7 || vname == "witch" || vcls == "witch")
		{
			targetType = "witch"
			isSpecial = true
			isBoss = true
		}
		else if ((ztype >= 1 && ztype <= 6) || (vname in SPECIAL_NAMES))
		{
			targetType = "special"
			isSpecial = true
		}

		local isHs = (("headshot" in params) && params.headshot != 0 && params.headshot != false)
		if (!isHs && ("type" in params))
		{
			try
			{
				if ((params.type & 1073741824) != 0) isHs = true
			}
			catch (e) {}
		}
		DispatchKill(attacker, match, vic, vIdx, targetType, isHs, isSpecial, isBoss, ztype, Time())
	}

	local function OnInfectedDeath(params)
	{
		if (!("attacker" in params)) return
		local attacker = null
		try { attacker = GetPlayerFromUserID(params.attacker) } catch (e) { attacker = null }
		local match = ResolveAttackerMatch(attacker, params)
		if (match == null) return

		local vic = null
		local vIdx = -1
		if (("infected_id" in params) && params.infected_id > 0)
		{
			vIdx = params.infected_id
			try { vic = EntIndexToHScript(vIdx) } catch (e) { vic = null }
		}
		else if (("entityid" in params) && params.entityid > 0)
		{
			vIdx = params.entityid
			try { vic = EntIndexToHScript(vIdx) } catch (e) { vic = null }
		}
		local isHs = (("headshot" in params) && params.headshot != 0 && params.headshot != false)
		local targetType = "common"
		local isSpecial = false
		local isBoss = false
		if (vic && vic.IsValid())
		{
			local vcls = ""
			try { vcls = vic.GetClassname().tolower() } catch (e) { vcls = "" }
			if (vcls == "witch")
			{
				targetType = "witch"
				isSpecial = true
				isBoss = true
			}
		}
		DispatchKill(attacker, match, vic, vIdx, targetType, isHs, isSpecial, isBoss, isBoss ? 7 : 0, Time())
	}

	local function OnWitchKilled(params)
	{
		if (!("userid" in params)) return
		local attacker = null
		try { attacker = GetPlayerFromUserID(params.userid) } catch (e) { attacker = null }
		local match = ResolveAttackerMatch(attacker, params)
		if (match == null) return

		local vic = null
		local vIdx = -1
		if (("witchid" in params) && params.witchid > 0)
		{
			vIdx = params.witchid
			try { vic = EntIndexToHScript(vIdx) } catch (e) { vic = null }
		}
		local isHs = (("oneshot" in params) && params.oneshot != 0 && params.oneshot != false)
		DispatchKill(attacker, match, vic, vIdx, "witch", isHs, true, true, 7, Time())
	}

	local function OnTankKilled(params)
	{
		if (!("attacker" in params)) return
		local attacker = null
		try { attacker = GetPlayerFromUserID(params.attacker) } catch (e) { attacker = null }
		local match = ResolveAttackerMatch(attacker, params)
		if (match == null) return

		local vic = null
		local vIdx = -1
		if (("userid" in params) && params.userid != 0)
		{
			try { vic = GetPlayerFromUserID(params.userid) } catch (e) { vic = null }
			if (vic && vic.IsValid())
			{
				try { vIdx = vic.GetEntityIndex() } catch (e) { vIdx = -1 }
			}
		}
		DispatchKill(attacker, match, vic, vIdx, "tank", false, true, true, 8, Time())
	}

	local function OnReset(_params)
	{
		foreach (_, st in kev.Players)
		{
			ReleasePlayerCtrls(st, null)
		}
		kev.Players.clear()
		kev.RecentVictims.clear()
		PruneParticles(0)
		PrecacheAll()
	}

	local function KillTick(_dt, now)
	{
		local anyActive = false
		local p = null
		while ((p = Entities.FindByClassname(p, "player")) != null)
		{
			if (!p.IsValid() || !p.IsSurvivor() || IsPlayerABot(p)) continue
			local pid = p.GetEntityIndex()
			local wep = p.GetActiveWeapon()
			local key = ResolveKillKey(wep)
			if (key == null)
			{
				if (pid in kev.Players)
				{
					local oldSt = kev.Players[pid]
					oldSt.activeKey = null
					oldSt.killUntil = -100.0
					if (oldSt.vmEnt != null) ReleasePlayerCtrls(oldSt, "0.000")
				}
				continue
			}
			local cfg = kev.Configs[key]
			if (cfg.killMaterials.len() == 0) continue
			local st = GetPlayerState(p)
			if (st.activeKey != key)
			{
				st.activeKey = key
				st.killUntil = -100.0
			}
			local vm = NetProps.GetPropEntity(p, "m_hViewModel")
			if (!vm || !vm.IsValid()) continue
			EnsurePlayerCtrls(st, vm, key, cfg)
			local kVal = (now < st.killUntil && st.killDur > 0.0) ? ((st.killUntil - now) / st.killDur) : 0.0
			if (kVal < 0.0) kVal = 0.0
			if (kVal > 1.0) kVal = 1.0
			local kStr = format("%.3f", kVal)
			if (kStr != st.lastK)
			{
				st.lastK = kStr
				foreach (c in st.kCtrls) ::Hevko.SetControlValue(c, kStr)
			}
			if (kVal > 0.001) anyActive = true
		}

		local stale = []
		foreach (pid, st in kev.Players)
		{
			if (!st.player || !st.player.IsValid())
			{
				ReleasePlayerCtrls(st, null)
				stale.append(pid)
			}
		}
		foreach (pid in stale) kev.Players.rawdelete(pid)
		return anyActive
	}

	::Hevko.KillEvents <- kev

	::Hevko.RegisterKillEvents <- function(classname, spec)
	{
		local cfg = {
			author = ("author" in spec) ? spec.author : "Anokianx"
			includeBots = ("includeBots" in spec) ? spec.includeBots : false
			streakWindow = ("streakWindow" in spec) ? spec.streakWindow.tofloat() : 5.0
			maxStreak = ("maxStreak" in spec) ? spec.maxStreak.tointeger() : 5
			streakOnCommon = ("streakOnCommon" in spec) ? spec.streakOnCommon : false
			streakOnCommonHeadshot = ("streakOnCommonHeadshot" in spec) ? spec.streakOnCommonHeadshot : true
			streakOnSpecial = ("streakOnSpecial" in spec) ? spec.streakOnSpecial : true
			streakOnBoss = ("streakOnBoss" in spec) ? spec.streakOnBoss : true
			bossSetsMaxStreak = ("bossSetsMaxStreak" in spec) ? spec.bossSetsMaxStreak : true
			notifyAllCommon = ("notifyAllCommon" in spec) ? spec.notifyAllCommon : false
			streakSounds = ("streakSounds" in spec) ? spec.streakSounds : []
			streakVolume = ("streakVolume" in spec) ? spec.streakVolume.tofloat() : 0.90
			streakPitchStep = ("streakPitchStep" in spec) ? spec.streakPitchStep.tointeger() : 0
			commonSound = ("commonSound" in spec) ? spec.commonSound : ""
			commonSoundVolume = ("commonSoundVolume" in spec) ? spec.commonSoundVolume.tofloat() : 0.45
			commonSoundCooldown = ("commonSoundCooldown" in spec) ? spec.commonSoundCooldown.tofloat() : 0.42
			headshotSound = ("headshotSound" in spec) ? spec.headshotSound : ""
			specialSound = ("specialSound" in spec) ? spec.specialSound : ""
			specialSoundVolume = ("specialSoundVolume" in spec) ? spec.specialSoundVolume.tofloat() : 0.92
			bossSound = ("bossSound" in spec) ? spec.bossSound : ""
			bossSoundVolume = ("bossSoundVolume" in spec) ? spec.bossSoundVolume.tofloat() : 1.00
			soundCooldown = ("soundCooldown" in spec) ? spec.soundCooldown.tofloat() : 0.24
			specialSoundCooldown = ("specialSoundCooldown" in spec) ? spec.specialSoundCooldown.tofloat() : 0.06
			commonParticle = ("commonParticle" in spec) ? spec.commonParticle : ""
			headshotParticle = ("headshotParticle" in spec) ? spec.headshotParticle : ""
			specialParticle = ("specialParticle" in spec) ? spec.specialParticle : ""
			bossParticle = ("bossParticle" in spec) ? spec.bossParticle : ""
			headshotParticleCooldown = ("headshotParticleCooldown" in spec) ? spec.headshotParticleCooldown.tofloat() : 0.16
			specialParticleCooldown = ("specialParticleCooldown" in spec) ? spec.specialParticleCooldown.tofloat() : 0.05
			commonOffsetZ = ("commonOffsetZ" in spec) ? spec.commonOffsetZ.tofloat() : 38.0
			headshotOffsetZ = ("headshotOffsetZ" in spec) ? spec.headshotOffsetZ.tofloat() : 54.0
			specialOffsetZ = ("specialOffsetZ" in spec) ? spec.specialOffsetZ.tofloat() : 42.0
			witchOffsetZ = ("witchOffsetZ" in spec) ? spec.witchOffsetZ.tofloat() : 40.0
			tankOffsetZ = ("tankOffsetZ" in spec) ? spec.tankOffsetZ.tofloat() : 56.0
			particleStopTime = ("particleStopTime" in spec) ? spec.particleStopTime.tofloat() : 1.60
			particleLifetime = ("particleLifetime" in spec) ? spec.particleLifetime.tofloat() : 2.40
			bossParticleStopTime = ("bossParticleStopTime" in spec) ? spec.bossParticleStopTime.tofloat() : 2.20
			bossParticleLifetime = ("bossParticleLifetime" in spec) ? spec.bossParticleLifetime.tofloat() : 3.20
			maxActiveParticles = ("maxActiveParticles" in spec) ? spec.maxActiveParticles.tointeger() : 12
			killVar = ("killVar" in spec) ? spec.killVar : "$hevko_kill"
			killDuration = ("killDuration" in spec) ? spec.killDuration.tofloat() : 0.65
			killMaterials = ("killMaterials" in spec) ? spec.killMaterials : []
			precacheSounds = ("precacheSounds" in spec) ? spec.precacheSounds : []
			onKill = ("onKill" in spec) ? spec.onKill : null
		}
		kev.Configs[classname] <- cfg
		PrecacheCfg(cfg)
	}

	local function EnsureFallbackThink()
	{
		local ent = Entities.FindByName(null, "hevko_kill_events_think")
		if (!ent || !ent.IsValid())
		{
			ent = SpawnEntityFromTable("info_target", { targetname = "hevko_kill_events_think" })
		}
		if (!ent || !ent.IsValid()) return
		ent.ValidateScriptScope()
		local sc = ent.GetScriptScope()
		sc["HevkoKillEventsThink"] <- function()
		{
			local busy = false
			try { busy = KillTick(0.05, Time()) } catch (e) {}
			return busy ? 0.05 : 0.16
		}
		AddThinkToEnt(ent, "HevkoKillEventsThink")
	}

	local useCoreTick = ("RegisterTickHook" in ::Hevko)
	if (useCoreTick)
	{
		::Hevko.RegisterTickHook("hevko_kill_events", KillTick)
	}
	else
	{
		EnsureFallbackThink()
	}

	::HevkoKillEventsListener <- {
		function OnGameEvent_round_start(params)
		{
			OnReset(params)
			if (!useCoreTick) EnsureFallbackThink()
		}
		function OnGameEvent_map_transition(params) { OnReset(params) }
		function OnGameEvent_player_death(params) { OnPlayerDeath(params) }
		function OnGameEvent_infected_death(params) { OnInfectedDeath(params) }
		function OnGameEvent_witch_killed(params) { OnWitchKilled(params) }
		function OnGameEvent_tank_killed(params) { OnTankKilled(params) }
	}
	__CollectEventCallbacks(::HevkoKillEventsListener, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener)
}
