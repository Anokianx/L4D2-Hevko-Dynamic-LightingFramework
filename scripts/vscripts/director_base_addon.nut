local root = getroottable()
local name = "Hevko2_0_0"
try
{
	if (name in root)
	{
		local api = root[name]
		if (typeof api != "table" || api.VERSION != "2.0.0" || api.API != 2 || typeof api.Install != "function")
			throw "runtime namespace occupied"
	}
	else
	{
		if ("Hevko2Registry1" in root)
		{
			local bus = root.Hevko2Registry1
			if (typeof bus != "table" || bus.protocol != 1 || typeof bus.modules != "table" ||
				typeof bus.owners != "table" || typeof bus.busy != "bool") throw "incompatible ownership registry"
		}
		local scope = {}
		foreach (file in ["core", "providers/health", "providers/health_delta", "events/weapon_events", "events/kill_events", "registry"])
		{
			if (IncludeScript("hevko/" + file, scope) == false)
				throw "cannot load " + file
		}
		if (!("publicAPI" in scope) || scope.publicAPI.VERSION != "2.0.0")
			throw "incomplete runtime"
		root[name] <- scope.publicAPI
	}
}
catch (e)
{
	printl("[Hevko 2.0.0] bootstrap: " + e)
}
