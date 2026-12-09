if ("Hevko" in getroottable() && !("WeaponEvents" in ::Hevko))
{
	local wev = {
		AUTHOR = "Anokianx"
		Configs = {}
		Players = {}
		Precached = {}
	}

	local function PrecacheList(sounds)
	{
		if (!sounds) return
		foreach (s in sounds)
		{
			if (!(s in wev.Precached))
			{
				try { PrecacheSound(s) } catch (e) {}
				wev.Precached[s] <- true
			}
		}
	}

	local function PrecacheAll()
	{
		wev.Precached.clear()
		foreach (_, cfg in wev.Configs)
		{
			PrecacheList(cfg.precacheSounds)
		}
	}

	local function ResolveEventKey(wep)
	{
		if (!wep || !wep.IsValid()) return null
		local cls = wep.GetClassname()
		if (cls == "weapon_melee")
		{
			local mname = NetProps.GetPropString(wep, "m_strMapSetScriptName")
			if (mname && mname.len() > 0)
			{
				local mkey = cls + ":" + mname
				if (mkey in wev.Configs) return mkey
			}
		}
		if (cls in wev.Configs) return cls
		return null
	}

	local function GetPlayerState(player)
	{
		local pid = player.GetEntityIndex()
		if (!(pid in wev.Players))
		{
			wev.Players[pid] <- {
				player = player
				activeKey = null
				vmEnt = null
				ctrlKey = null
				fCtrls = []
				rCtrls = []
				lastF = "0.000"
				lastR = "0.000"
				fireUntil = 0.0
				fireDur = 0.16
				reloadStart = -10.0
				reloadUntil = 0.0
				inReload = false
				shoveCd = 0.0
			}
		}
		local st = wev.Players[pid]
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
		ReleaseList(st.fCtrls, resetVal)
		ReleaseList(st.rCtrls, resetVal)
		st.fCtrls = []
		st.rCtrls = []
		st.vmEnt = null
		st.ctrlKey = null
		st.lastF = "0.000"
		st.lastR = "0.000"
	}

	local function EnsurePlayerCtrls(st, vm, key, cfg)
	{
		if (!vm || !vm.IsValid()) return false
		local needF = cfg.fireMaterials.len() > 0
		local needR = cfg.reloadMaterials.len() > 0
		if (st.vmEnt == vm && st.ctrlKey == key && (!needF || st.fCtrls.len() > 0) && (!needR || st.rCtrls.len() > 0))
		{
			local ok = true
			foreach (c in st.fCtrls)
			{
				if (!c || !c.IsValid()) { ok = false; break }
			}
			if (ok)
			{
				foreach (c in st.rCtrls)
				{
					if (!c || !c.IsValid()) { ok = false; break }
				}
			}
			if (ok) return true
		}

		ReleasePlayerCtrls(st, "0.000")
		st.vmEnt = vm
		st.ctrlKey = key
		foreach (mat in cfg.fireMaterials)
		{
			local cf = ::Hevko.SpawnControl(vm, { material = mat, varName = cfg.fireVar }, "0.000")
			if (cf) st.fCtrls.append(cf)
		}
		foreach (mat in cfg.reloadMaterials)
		{
			local cr = ::Hevko.SpawnControl(vm, { material = mat, varName = cfg.reloadVar }, "0.000")
			if (cr) st.rCtrls.append(cr)
		}
		return true
	}

	local function DefaultReloadCurve(rt, dur)
	{
		if (rt < 0.0 || dur <= 0.0) return 0.0
		local rise = (dur < 0.40) ? (dur * 0.25) : 0.16
		local fall = (dur < 0.60) ? (dur * 0.35) : 0.35
		if (rt < rise) return rt / rise
		if (rt > dur - fall) return (dur - rt) / fall
		return 1.0
	}

	local function OnReset(_params)
	{
		foreach (_, st in wev.Players)
		{
			ReleasePlayerCtrls(st, null)
		}
		wev.Players.clear()
		PrecacheAll()
	}

	local function OnFire(params)
	{
		if (!("userid" in params)) return
		local pl = GetPlayerFromUserID(params.userid)
		if (!pl || !pl.IsValid() || !pl.IsSurvivor()) return
		local wep = pl.GetActiveWeapon()
		local key = ResolveEventKey(wep)
		if (key == null) return
		local cfg = wev.Configs[key]
		local st = GetPlayerState(pl)
		local now = Time()
		local dur = cfg.fireDuration
		if (dur > 0.0 && now + dur > st.fireUntil)
		{
			st.fireUntil = now + dur
			st.fireDur = dur
		}
		if (cfg.onFire != null)
		{
			try { cfg.onFire(pl, wep, params) } catch (e) {}
		}
	}

	local function OnReload(params)
	{
		if (!("userid" in params)) return
		local pl = GetPlayerFromUserID(params.userid)
		if (!pl || !pl.IsValid() || !pl.IsSurvivor()) return
		local wep = pl.GetActiveWeapon()
		local key = ResolveEventKey(wep)
		if (key == null) return
		local cfg = wev.Configs[key]
		local st = GetPlayerState(pl)
		local now = Time()
		st.inReload = true
		st.reloadStart = now
		st.reloadUntil = now + cfg.reloadDuration
		if (cfg.onReload != null)
		{
			try { cfg.onReload(pl, wep, params) } catch (e) {}
		}
	}

	local function EventTick(dt, now)
	{
		local anyActive = false
		local p = null
		while ((p = Entities.FindByClassname(p, "player")) != null)
		{
			if (!p.IsValid() || !p.IsSurvivor() || IsPlayerABot(p)) continue
			local pid = p.GetEntityIndex()
			local wep = p.GetActiveWeapon()
			local key = ResolveEventKey(wep)

			if (key == null)
			{
				if (pid in wev.Players)
				{
					local oldSt = wev.Players[pid]
					oldSt.activeKey = null
					oldSt.inReload = false
					oldSt.fireUntil = 0.0
					oldSt.reloadUntil = 0.0
					if (oldSt.vmEnt != null) ReleasePlayerCtrls(oldSt, "0.000")
				}
				continue
			}

			local cfg = wev.Configs[key]
			local st = GetPlayerState(p)
			if (st.activeKey != key)
			{
				st.activeKey = key
				st.inReload = false
				st.fireUntil = 0.0
				st.reloadUntil = 0.0
			}

			local vm = NetProps.GetPropEntity(p, "m_hViewModel")
			if (!vm || !vm.IsValid()) continue
			EnsurePlayerCtrls(st, vm, key, cfg)

			local reloading = (NetProps.GetPropInt(wep, "m_bInReload") != 0)
			if (reloading && !st.inReload)
			{
				st.inReload = true
				st.reloadStart = now
				st.reloadUntil = now + cfg.reloadDuration
				if (cfg.onReload != null)
				{
					try { cfg.onReload(p, wep, null) } catch (e) {}
				}
			}
			else if (!reloading && st.inReload && now >= st.reloadStart + cfg.reloadCancelMinTime)
			{
				st.inReload = false
				if (now < st.reloadUntil - cfg.reloadCancelMargin)
				{
					st.reloadUntil = now
				}
			}

			if (cfg.shoveEnabled)
			{
				try
				{
					local btns = p.GetButtonMask()
					if (now >= st.shoveCd && ((btns & cfg.shoveButton) != 0))
					{
						st.shoveCd = now + cfg.shoveCooldown
						if (cfg.shoveDuration > 0.0)
						{
							st.fireUntil = now + cfg.shoveDuration
							st.fireDur = cfg.shoveDuration
						}
						if (cfg.onShove != null)
						{
							try { cfg.onShove(p, wep, now) } catch (e2) {}
						}
					}
				}
				catch (e) {}
			}

			local fVal = (now < st.fireUntil && st.fireDur > 0.0) ? ((st.fireUntil - now) / st.fireDur) : 0.0
			if (fVal < 0.0) fVal = 0.0
			if (fVal > 1.0) fVal = 1.0

			local rVal = 0.0
			if (now < st.reloadUntil)
			{
				local rt = now - st.reloadStart
				if (cfg.reloadCurve != null)
				{
					try { rVal = cfg.reloadCurve(rt, cfg.reloadDuration) } catch (e) { rVal = 0.0 }
				}
				else
				{
					rVal = DefaultReloadCurve(rt, cfg.reloadDuration)
				}
				if (cfg.reloadFireBoost != null)
				{
					local boost = 0.0
					try { boost = cfg.reloadFireBoost(rt, cfg.reloadDuration) } catch (e) { boost = 0.0 }
					if (boost > fVal) fVal = boost
				}
			}
			if (rVal < 0.0) rVal = 0.0
			if (rVal > 1.0) rVal = 1.0
			if (fVal < 0.0) fVal = 0.0
			if (fVal > 1.0) fVal = 1.0

			local fStr = format("%.3f", fVal)
			local rStr = format("%.3f", rVal)
			if (fStr != st.lastF)
			{
				st.lastF = fStr
				foreach (c in st.fCtrls) ::Hevko.SetControlValue(c, fStr)
			}
			if (rStr != st.lastR)
			{
				st.lastR = rStr
				foreach (c in st.rCtrls) ::Hevko.SetControlValue(c, rStr)
			}

			if (fVal > 0.001 || rVal > 0.001 || st.inReload)
			{
				anyActive = true
			}
		}

		local stale = []
		foreach (pid, st in wev.Players)
		{
			if (!st.player || !st.player.IsValid())
			{
				ReleasePlayerCtrls(st, null)
				stale.append(pid)
			}
		}
		foreach (pid in stale) wev.Players.rawdelete(pid)

		return anyActive
	}

	::Hevko.WeaponEvents <- wev

	::Hevko.RegisterWeaponEvents <- function(classname, spec)
	{
		local baseMats = ("materials" in spec) ? spec.materials : []
		local cfg = {
			author = ("author" in spec) ? spec.author : "Anokianx"
			fireMaterials = ("fireMaterials" in spec) ? spec.fireMaterials : baseMats
			reloadMaterials = ("reloadMaterials" in spec) ? spec.reloadMaterials : baseMats
			fireVar = ("fireVar" in spec) ? spec.fireVar : "$hevko_fire"
			reloadVar = ("reloadVar" in spec) ? spec.reloadVar : "$hevko_reload"
			fireDuration = ("fireDuration" in spec) ? spec.fireDuration.tofloat() : 0.16
			reloadDuration = ("reloadDuration" in spec) ? spec.reloadDuration.tofloat() : 2.20
			reloadCancelMinTime = ("reloadCancelMinTime" in spec) ? spec.reloadCancelMinTime.tofloat() : 0.35
			reloadCancelMargin = ("reloadCancelMargin" in spec) ? spec.reloadCancelMargin.tofloat() : 0.55
			shoveEnabled = ("shoveEnabled" in spec) ? spec.shoveEnabled : true
			shoveButton = ("shoveButton" in spec) ? spec.shoveButton : 2048
			shoveDuration = ("shoveDuration" in spec) ? spec.shoveDuration.tofloat() : 0.34
			shoveCooldown = ("shoveCooldown" in spec) ? spec.shoveCooldown.tofloat() : 0.58
			reloadCurve = ("reloadCurve" in spec) ? spec.reloadCurve : null
			reloadFireBoost = ("reloadFireBoost" in spec) ? spec.reloadFireBoost : null
			precacheSounds = ("precacheSounds" in spec) ? spec.precacheSounds : []
			onFire = ("onFire" in spec) ? spec.onFire : null
			onReload = ("onReload" in spec) ? spec.onReload : null
			onShove = ("onShove" in spec) ? spec.onShove : null
		}
		wev.Configs[classname] <- cfg
		PrecacheList(cfg.precacheSounds)
	}

	if (("RegisterEventHook" in ::Hevko) && ("RegisterTickHook" in ::Hevko))
	{
		::Hevko.RegisterEventHook("reset_runtime", "hevko_weapon_events", OnReset)
		::Hevko.RegisterEventHook("weapon_fire", "hevko_weapon_events", OnFire)
		::Hevko.RegisterEventHook("weapon_reload", "hevko_weapon_events", OnReload)
		::Hevko.RegisterTickHook("hevko_weapon_events", EventTick)
	}
	else
	{
		local function EnsureFallbackThink()
		{
			local ent = Entities.FindByName(null, "hevko_weapon_events_think")
			if (!ent || !ent.IsValid())
			{
				ent = SpawnEntityFromTable("info_target", { targetname = "hevko_weapon_events_think" })
			}
			if (!ent || !ent.IsValid()) return
			ent.ValidateScriptScope()
			local sc = ent.GetScriptScope()
			sc["HevkoWeaponEventsThink"] <- function()
			{
				local now = Time()
				local busy = false
				try { busy = EventTick(0.05, now) } catch (e) {}
				return busy ? 0.05 : 0.16
			}
			AddThinkToEnt(ent, "HevkoWeaponEventsThink")
		}

		::HevkoWeaponEventsFallback <- {
			function OnGameEvent_round_start(params)
			{
				OnReset(params)
				EnsureFallbackThink()
			}
			function OnGameEvent_map_transition(params) { OnReset(params) }
			function OnGameEvent_weapon_fire(params) { OnFire(params); EventTick(0.0, Time()) }
			function OnGameEvent_weapon_reload(params) { OnReload(params); EventTick(0.0, Time()) }
		}
		__CollectEventCallbacks(::HevkoWeaponEventsFallback, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener)
		EnsureFallbackThink()
	}
}
