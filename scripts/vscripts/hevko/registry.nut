local H = this.H
local root = getroottable()
if (!("Hevko2Registry1" in root))
	root.Hevko2Registry1 <- { protocol = 1, modules = {}, owners = {}, busy = false }
local bus = root.Hevko2Registry1
local states = {}

local features = {
	health = "health" in H.Providers
	health_delta = "health_delta" in H.Providers
	weapon_events = "BuildWeaponEvents" in H
	kill_events = "BuildKillEvents" in H
	hooks = true
}
foreach (feature, available in features)
	if (!available) throw "incomplete runtime: " + feature

local function HasKey(t, key)
{
	return typeof t == "table" && (key in t || (key.find("weapon_melee:") == 0 && "weapon_melee" in t))
}

H.LegacyOwns <- function(key)
{
	if (!("Hevko" in root) || typeof root.Hevko != "table") return false
	local old = root.Hevko
	local found = "Weapons" in old && HasKey(old.Weapons, key)
	foreach (slot in ["WeaponEvents", "KillEvents"])
	{
		if (slot in old && typeof old[slot] == "table" && "Configs" in old[slot] && HasKey(old[slot].Configs, key))
			found = true
	}
	if (found) H.Warn("legacy/" + key, "v1 owns this key; v2 output suspended")
	return found
}

local function CheckName(s)
{
	if (typeof s != "string" || !s.len() || s.len() > 96) throw "invalid name"
	foreach (c in s)
		if (!(c >= 97 && c <= 122 || c >= 48 && c <= 57 || c == 95 || c == 45 || c == 46))
			throw "expected lowercase identifier: " + s
}

local function CheckCallback(fn)
{
	if (typeof fn != "function") throw "callback must be a function"
}

local function Stage(id, init)
{
	local keys = {}
	local providers = {}
	local weapons = {}
	local actions = {}
	local kills = {}
	local ticks = {}
	local events = {}
	local state = {}
	local open = true
	local function Put(t, key, value)
	{
		if (!open) throw "registration closed"
		if (key in t) throw "duplicate registration: " + key
		t[key] <- value
	}
	local function Claim(t, key, cfg)
	{
		if (typeof key != "string" || key.find("weapon_") != 0) throw "invalid weapon key"
		if (key.find("weapon_melee:") == 0) CheckName(key.slice(13))
		else CheckName(key)
		if (key in bus.owners) throw key + " already owned by " + bus.owners[key]
		if (key == "weapon_melee" || key.find("weapon_melee:") == 0)
		{
			foreach (other, owner in bus.owners)
				if ((other == "weapon_melee" || other.find("weapon_melee:") == 0) &&
					(key == "weapon_melee" || other == "weapon_melee"))
					throw "melee key overlaps " + owner
		}
		cfg.owner <- id
		cfg.key <- key
		Put(t, key, cfg)
		keys[key] <- true
	}
	local function Qualified(s)
	{
		CheckName(s)
		return id + "/" + s
	}
	local api = {
		State = state
		function Has(feature) { return feature in features && features[feature] }
		function RegisterProvider(name, fn)
		{
			CheckCallback(fn)
			if (name in H.Providers) throw "reserved provider: " + name
			Put(providers, Qualified(name), fn.bindenv(state))
		}
		function RegisterWeapon(key, spec) { Claim(weapons, key, H.BuildWeapon(spec)) }
		function RegisterWeaponEvents(key, spec) { Claim(actions, key, H.BuildWeaponEvents(spec)) }
		function RegisterKillEvents(key, spec) { Claim(kills, key, H.BuildKillEvents(spec)) }
		function RegisterTickHook(name, fn)
		{
			CheckCallback(fn)
			Put(ticks, Qualified(name), fn.bindenv(state))
		}
		function RegisterEventHook(event, name, fn)
		{
			CheckCallback(fn)
			CheckName(event)
			if (event != "reset_runtime" && !(event in H.Forwarded)) throw "unsupported event: " + event
			if (!(event in events)) events[event] <- {}
			Put(events[event], Qualified(name), fn.bindenv(state))
		}
	}
	try
	{
		local start = init.bindenv(state)
		if (start(api) == false) throw "module declined"
	}
	catch (e) { open = false; throw e }
	open = false
	foreach (key, cfg in weapons)
	{
		local name = Qualified(cfg.provider)
		if (name in providers) cfg.provider = name
		else if (!(cfg.provider in H.Providers)) throw "missing provider: " + cfg.provider
	}
	foreach (group in [actions, kills])
		foreach (_, cfg in group)
			foreach (name in ["onFire", "onReload", "onShove", "onKill", "reloadCurve", "reloadFireBoost"])
				if (name in cfg && cfg[name] != null)
				{
					CheckCallback(cfg[name])
					cfg[name] = cfg[name].bindenv(state)
				}

	if (!H.Runtime.booted) H.Boot()
	states[id] <- state
	foreach (key, _ in keys)
	{
		bus.owners[key] <- id
		H.LegacyOwns(key)
	}
	foreach (name, fn in providers) H.RegisterProvider(name, fn)
	foreach (key, cfg in weapons) H.Weapons[key] <- cfg
	foreach (key, cfg in actions)
	{
		H.WeaponEvents.Configs[key] <- cfg
		try { H.PrecacheWeapon(cfg) } catch (e) { H.Warn(id + "/precache/" + key, e) }
	}
	foreach (key, cfg in kills)
	{
		H.KillEvents.Configs[key] <- cfg
		try { H.PrecacheKill(cfg) } catch (e) { H.Warn(id + "/precache_kill/" + key, e) }
	}
	foreach (name, fn in ticks) H.RegisterTickHook(name, fn)
	foreach (event, callbacks in events)
		foreach (name, fn in callbacks) H.RegisterEventHook(event, name, fn)
}

local function Install(spec, init)
{
	local id = "invalid"
	local label = id
	if (bus.busy) { H.Warn("registration", "nested install rejected"); return false }
	bus.busy = true
	try
	{
		CheckName(spec.id)
		id = spec.id
		label = id
		CheckName(spec.version)
		local version = spec.version
		label += "@" + version
		if (spec.api != H.API) throw "requires API " + spec.api
		if ("requires" in spec)
		{
			if (typeof spec.requires != "array") throw "requires must be an array"
			foreach (name in spec.requires)
				if (!(name in features) || !features[name]) throw "missing capability: " + name
		}
		if (id in bus.modules)
		{
			local current = bus.modules[id]
			if (current.version != version || current.core != H.VERSION)
				throw "already loaded: " + current.version + " on " + current.core
		}
		else
		{
			CheckCallback(init)
			Stage(id, init)
			bus.modules[id] <- { version = version, core = H.VERSION }
		}
	}
	catch (e)
	{
		bus.busy = false
		H.Warn("install/" + label, e)
		return false
	}
	bus.busy = false
	return true
}

this.publicAPI <- {
	VERSION = H.VERSION
	API = H.API
	Install = Install
	function Status()
	{
		local modules = {}
		foreach (id, entry in bus.modules) modules[id] <- clone entry
		return { modules = modules, owners = clone bus.owners, warnings = clone H.Warnings,
			features = clone features, running = H.Runtime.booted }
	}
}
