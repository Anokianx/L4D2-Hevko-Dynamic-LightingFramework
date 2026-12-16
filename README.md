# Hevko 2.0

**English** · [中文](README_CN.md) · [Español](README_ES.md)

A dynamic lighting framework for *Left 4 Dead 2* weapon mods. **Anokianx** · `2.0.0` · [MIT](LICENSE)

A rifle can change color as its owner loses health, flash on reload or play a different sound for each kill in a streak. Hevko tracks the player and weapon, then sends values to your materials. You choose the textures, colors and effects. Bundle the scripts with your VPK; players do not need a separate Hevko add-on.

[Quick start](#start) · [Files](#files) · [Materials](#materials) · [Health](#health) · [Weapon keys](#keys) · [Actions](#actions) · [Kills](#kills) · [Combined example](#combined) · [API](#api) · [Migration](#migration) · [Troubleshooting](#help)

**New in 2.0:** each mod registers its materials, events and private state together. Mods using the same runtime share a single listener set and timer. If two modules request the same weapon, the first successful registration keeps it. See [Migrating from 1.x](#migration) before updating an existing VPK.

<a id="start"></a>
## Quick start: an M16 that changes color

Start with a working weapon replacement and a material used by its model. The example uses `weapon_rifle` and the name `studio_m16`. Choose a unique lowercase name for your mod. This repository supplies scripts and VMT templates; models, textures, sounds and particle systems belong to your mod.

**1. Create the scripts.** Select **Code → Download ZIP** and extract the repository. Choose one of the two methods below. Both produce a versioned runtime and a separate `studio_m16/init.nut` for your weapon.

<details><summary>Generate the files with PowerShell</summary>

Open PowerShell in the folder containing `scripts/` and `templates/`, change `$id` and run this block. It creates a new folder and leaves the original files intact.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    $id = 'studio_m16'
    if ($id -cnotmatch '^[a-z][a-z0-9_]{0,63}$' -or $id -in 'hevko','hevko2' -or (Test-Path $id)) { throw 'Choose a new mod ID' }
    $src = 'scripts/vscripts'
    $dst = "$id/scripts/vscripts"
    $lib = "$dst/hevko2/v2_0_0"
    $boot = Get-Content "$src/director_base_addon.nut" -Raw
    $mod = Get-Content "$src/hevko/weapons/example_color.nut" -Raw
    New-Item -ItemType Directory -Path $lib, "$dst/$id" | Out-Null
    foreach ($file in 'core.nut','registry.nut','events','providers') {
        Copy-Item "$src/hevko/$file" $lib -Recurse
    }
    $boot.Replace('"hevko/" + file','"hevko2/v2_0_0/" + file') |
        Set-Content "$lib/bootstrap.nut" -Encoding Ascii -NoNewline
    $mod.Replace('example.color',$id).Replace('your_mod',$id) |
        Set-Content "$dst/$id/init.nut" -Encoding Ascii -NoNewline
    @(
        'IncludeScript("hevko2/v2_0_0/bootstrap", getroottable())'
        'if ("Hevko2_0_0" in getroottable() && ::Hevko2_0_0.VERSION == "2.0.0" && ::Hevko2_0_0.API == 2)'
        ('    IncludeScript("' + $id + '/init", getroottable())')
    ) | Set-Content "$dst/director_base_addon.nut" -Encoding Ascii
    Copy-Item LICENSE $id
}
```

</details>

<details><summary>Manual setup and entry point</summary>

1. Copy `core.nut`, `registry.nut`, `events/` and `providers/` from `scripts/vscripts/hevko/` to `scripts/vscripts/hevko2/v2_0_0/` in your mod.
2. Copy the [repository entry point](scripts/vscripts/director_base_addon.nut) there as `bootstrap.nut` and replace `"hevko/" + file` with `"hevko2/v2_0_0/" + file`.
3. Copy [example_color.nut](scripts/vscripts/hevko/weapons/example_color.nut) to `scripts/vscripts/studio_m16/init.nut`; replace `example.color` and `your_mod` with `studio_m16`. Include the [license](LICENSE).
4. Add the following to your mod’s `scripts/vscripts/director_base_addon.nut`:

```squirrel
IncludeScript("hevko2/v2_0_0/bootstrap", getroottable())
if ("Hevko2_0_0" in getroottable() && ::Hevko2_0_0.VERSION == "2.0.0" && ::Hevko2_0_0.API == 2)
    IncludeScript("studio_m16/init", getroottable())
```

</details>

**2. Connect the material.** Open `studio_m16/scripts/vscripts/studio_m16/init.nut`. Replace `models/weapons/v_models/studio_m16/weapon_glow` with the path to your VMT, omitting `materials/` and `.vmt`. Add `MaterialModify` to that VMT as shown [below](#materials).

**3. Package and check.** Merge the generated files into your mod. If it has a `director_base_addon.nut`, append the generated entry code to it. Package `scripts/`, `materials/` and the other assets at the VPK root. Test on a host that loads the scripts. With no temporary health, compare 80, 45 and 20 HP: the default example fades from lavender to amber to red.

<a id="files"></a>
## Repository and VPK layout

| Source | Purpose |
|---|---|
| [`director_base_addon.nut`](scripts/vscripts/director_base_addon.nut) | Loads the runtime in a private scope. |
| [`hevko/core.nut`](scripts/vscripts/hevko/core.nut) | Tracks players, smooths values and manages material controls. |
| [`hevko/registry.nut`](scripts/vscripts/hevko/registry.nut) | Validates modules and assigns weapon keys. |
| [`hevko/providers/health.nut`](scripts/vscripts/hevko/providers/health.nut) | Three health levels. |
| [`hevko/providers/health_delta.nut`](scripts/vscripts/hevko/providers/health_delta.nut) | Health change toggle. |
| [`hevko/events/weapon_events.nut`](scripts/vscripts/hevko/events/weapon_events.nut) | Fire, reload and shove. |
| [`hevko/events/kill_events.nut`](scripts/vscripts/hevko/events/kill_events.nut) | Kills, streaks, sounds and particles. |
| [`hevko/weapons/`](scripts/vscripts/hevko/weapons/) | Five independent examples. None loads automatically. |

In the VPK, only the shared runtime belongs in the version folder. Keep your configuration in its own directory. This avoids collisions with 1.x files under `hevko/`.

```text
scripts/vscripts/
├── director_base_addon.nut
├── studio_m16/init.nut
└── hevko2/v2_0_0/
    ├── bootstrap.nut
    ├── core.nut
    ├── registry.nut
    ├── providers/
    └── events/
```

<a id="materials"></a>
## Materials and VMT templates

Choose one template for each material. Change its texture paths to match your VTF files. To keep an existing VMT, insert `MaterialModify` once at the start of its `Proxies` block, before the proxies that read the value.

```text
"Proxies"
{
    "MaterialModify" { "dummy" "0" }
}
```

- [hevko_simple_color.vmt](templates/hevko_simple_color.vmt) · `$selfillumtint` — Direct RGB on a self-illuminated model.
- [hevko_scalar_vertexlit.vmt](templates/hevko_scalar_vertexlit.vmt) · `$hevko_t → $selfillumtint` — Color and pulse on a lit model.
- [hevko_scalar_unlit.vmt](templates/hevko_scalar_unlit.vmt) · `$hevko_t → $color` — Color and pulse on an unlit overlay.

The scalar templates read `$hevko_t`. For an action or kill overlay, use a separate copy and change the exact variable `$hevko_t` to `$hevko_fire`, `$hevko_reload` or `$hevko_kill`. Set the starting value to `0.0` and tune the low color. Declaring a variable alone does not change the rendered material.

<a id="health"></a>
## Health and lighting modes

Each example below is a complete `init.nut`. Replace the example ID and resource paths. For several effects on one weapon, use the [combined example](#combined).

### A. Direct RGB

`health` adds permanent and nonnegative temporary health. The default output is `0.0` below 30, `0.5` from 30 to below 60, and `1.0` at 60 or above. Incapacitation and hanging from a ledge select the low color. The framework interpolates between the three RGB values.

[example_color.nut](scripts/vscripts/hevko/weapons/example_color.nut)

```squirrel
::Hevko2_0_0.Install({
	id = "example.color"
	version = "1.0.0"
	api = 2
	requires = ["health"]
}, function(mod)
{
	mod.RegisterWeapon("weapon_rifle", {
		author = "Anokianx"
		provider = "health"
		mode = "color"
		varName = "$selfillumtint"
		lerpSpeed = 7.5
		highColor = [1.10, 1.05, 1.35]
		midColor = [1.40, 0.95, 0.62]
		lowColor = [1.80, 0.32, 0.48]
		thresholds = {
			highMin = 60.0
			midMin = 30.0
		}
		materials = [
			"models/weapons/v_models/your_mod/weapon_glow"
		]
	})
})
```

### B. Scalar output for custom proxies

[example_scalar.nut](scripts/vscripts/hevko/weapons/example_scalar.nut)

```squirrel
::Hevko2_0_0.Install({
	id = "example.scalar"
	version = "1.0.0"
	api = 2
	requires = ["health"]
}, function(mod)
{
	mod.RegisterWeapon("weapon_rifle_ak47", {
		author = "Anokianx"
		provider = "health"
		mode = "scalar"
		varName = "$hevko_t"
		defaultValue = "1.000"
		lerpSpeed = 7.5
		thresholds = {
			highMin = 60.0
			midMin = 30.0
		}
		materials = [
			"models/weapons/v_models/your_mod/glow_layer"
		]
	})
})
```

### C. Toggle on health changes

`health_delta` starts at `0.0`. It compares current health (clamped to 0–100) with the last switch point, per player and weapon key. At `step = 20`, 80 → 65 does nothing, 65 → 60 switches to `1.0`, and healing to 80 switches back. A large jump flips once per sample. A round reset clears the state.

[example_health_delta.nut](scripts/vscripts/hevko/weapons/example_health_delta.nut)

```squirrel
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
```

### `mod.RegisterWeapon(key, spec)`

| Field | Default | Behavior |
|---|---|---|
| `provider` | `health` | Built-in or module-local provider. |
| `mode` | `scalar` | Use `color` for RGB. |
| `varName` | `$hevko_t` | Set explicitly for color output. |
| `materials` | `[]` | Viewmodel paths. |
| `worldMaterials` | `materials` | Override for world models. |
| `applyViewModel / applyWorldModel` | `true / true` | Enable each output independently. |
| `thresholds` | `60 / 30` | Set both `highMin` and `midMin` for health; `step` defaults to 20 for delta. |
| `lerpSpeed` | `7.5` | Higher values transition faster. |
| `defaultValue` | `1.000 / highColor` | Reset value as a string. |

`materials` and `worldMaterials` accept paths or entries such as `{ material = "models/weapons/v_models/studio_m16/lens", varName = "$color" }`. Use `/` in script paths. Action and kill lists take plain path strings.

<a id="keys"></a>
## Common L4D2 weapon keys

The key is the game classname, not the model path or Workshop title. A replacement inherits the key of the original weapon.

- **Rifles** — `weapon_rifle`, `weapon_rifle_ak47`, `weapon_rifle_desert`, `weapon_rifle_sg552`, `weapon_rifle_m60`
- **Sniper rifles** — `weapon_sniper_awp`, `weapon_sniper_scout`, `weapon_sniper_military`, `weapon_hunting_rifle`
- **SMGs** — `weapon_smg`, `weapon_smg_silenced`, `weapon_smg_mp5`
- **Shotguns** — `weapon_pumpshotgun`, `weapon_shotgun_chrome`, `weapon_autoshotgun`, `weapon_shotgun_spas`
- **Pistols** — `weapon_pistol`, `weapon_pistol_magnum`
- **Melee** — `weapon_melee`, `weapon_melee:katana`, `weapon_melee:fireaxe`

`weapon_rifle` is the M16; `weapon_rifle_desert` is the SCAR. `weapon_melee` covers all melee scripts. Use `weapon_melee:<script_name>` to select one. A generic melee claim conflicts with specific melee keys from other modules.

<a id="actions"></a>
## Fire, reload and shove

`mod.RegisterWeaponEvents(key, spec)` drives first-person effects. Fire produces a fading pulse. Reload follows `weapon_reload` and `m_bInReload`. Shove checks the input mask and cooldown and uses the fire channel. All times are in seconds.

[example_events.nut](scripts/vscripts/hevko/weapons/example_events.nut)

```squirrel
::Hevko2_0_0.Install({
	id = "example.events"
	version = "1.0.0"
	api = 2
	requires = ["weapon_events"]
}, function(mod)
{
	mod.RegisterWeaponEvents("weapon_rifle_ak47", {
		author = "Anokianx"
		fireVar = "$hevko_fire"
		reloadVar = "$hevko_reload"
		fireDuration = 0.16
		reloadDuration = 2.38
		shoveEnabled = true
		shoveDuration = 0.34
		shoveCooldown = 0.58
		materials = [
			"models/weapons/v_models/your_mod/glow_layer"
		]
	})
})
```

| Field | Default | Behavior |
|---|---|---|
| `fireMaterials / reloadMaterials` | `materials` | Separate lists for the two channels. |
| `fireVar / reloadVar` | `$hevko_fire / $hevko_reload` | Outputs range from 0 to 1. |
| `fireDuration / reloadDuration` | `0.16 / 2.20` | Match the reload effect to your animation. |
| `reloadCancelMinTime / reloadCancelMargin` | `0.35 / 0.55` | Earliest cancellation check and end tolerance. |
| `shoveEnabled / shoveButton` | `true / 2048` | Secondary attack input. |
| `shoveDuration / shoveCooldown` | `0.34 / 0.58` | Pulse length and repeat interval. |
| `precacheSounds` | `[]` | WAV paths relative to `sound/`. |

`onFire(player, weapon, params)` and `onReload(player, weapon, params)` receive the event. `params` can be `null` for a reload detected by polling. `onShove(player, weapon, now)` receives the game time. `reloadCurve(elapsed, duration)` replaces the default rise, hold and fall. `reloadFireBoost(elapsed, duration)` raises the fire channel if its return value is higher. Return a number from 0 to 1 for either curve.

<a id="kills"></a>
## Kills, streaks and particles

`mod.RegisterKillEvents(key, spec)` tracks streaks per attacker and weapon. It checks the active weapon and merges overlapping death reports. For the same victim index, reports of equal or lower priority within 0.4 seconds are ignored. Replace sound paths and particle system names with your own, or omit unused fields.

[example_kill_events.nut](scripts/vscripts/hevko/weapons/example_kill_events.nut)

```squirrel
::Hevko2_0_0.Install({
	id = "example.kill_events"
	version = "1.0.0"
	api = 2
	requires = ["kill_events"]
}, function(mod)
{
	mod.RegisterKillEvents("weapon_rifle_ak47", {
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
})
```

| Field | Default | Behavior |
|---|---|---|
| `streakWindow / maxStreak` | `5.0 / 5` | Gap between qualifying kills and streak cap. |
| `streakOnCommon / streakOnCommonHeadshot` | `false / true` | Count ordinary kills or headshots. |
| `streakOnSpecial / streakOnBoss` | `true / true` | Special Infected and bosses. Bosses also set `isSpecial`. |
| `bossSetsMaxStreak` | `true` | A qualifying boss kill fills the streak. |
| `notifyAllCommon / includeBots` | `false / false` | Notify `onKill` for regular kills; accept bot attackers. |
| `streakSounds / streakVolume / streakPitchStep` | `[] / 0.90 / 0` | The last sound repeats. Pitch steps apply to a one-sound list. |
| `soundCooldown / specialSoundCooldown` | `0.24 / 0.06` | Streak and special sound intervals. |
| `commonSoundVolume / commonSoundCooldown` | `0.45 / 0.42` | Regular kill sound. |
| `specialSoundVolume / bossSoundVolume` | `0.92 / 1.00` | Special and boss volumes. |
| `killMaterials / killVar / killDuration` | `[] / $hevko_kill / 0.65` | Viewmodel pulse for qualifying kills, specials and bosses. |
| `headshotParticleCooldown / specialParticleCooldown` | `0.16 / 0.05` | Common particles share the headshot interval. |
| `particleStopTime / particleLifetime` | `1.60 / 2.40` | Stop emission, then remove the entity. |
| `bossParticleStopTime / bossParticleLifetime` | `2.20 / 3.20` | Boss particle timing. |
| `maxActiveParticles` | `12` | Limit on active particle entities. |

**Sounds:** `commonSound`, `headshotSound`, `specialSound`, `bossSound` and `streakSounds` use paths relative to `sound/`. `precacheSounds` adds extra paths. A configured `bossSound` takes priority. For headshots, a nonempty streak list takes precedence over `headshotSound`.

**Particles:** `commonParticle`, `headshotParticle`, `specialParticle` and `bossParticle` take system names, not PCF paths. Adjust height with `commonOffsetZ` (38), `headshotOffsetZ` (54), `specialOffsetZ` (42), `witchOffsetZ` (40) and `tankOffsetZ` (56).

**`onKill(player, weapon, info)`** receives `targetType` (`common`, `special`, `witch`, `tank`), `streak`, `maxStreak`, `isHeadshot`, `isSpecial`, `isBoss`, `zombieType`, `pos`, `victim` and `now`. Check `pos` for `null` and verify the victim is still valid before using it.

<a id="combined"></a>
## One weapon, three effects

Keep all three registrations inside one `Install`. This example uses separate materials for health, actions and kills. The action material must read both `$hevko_fire` and `$hevko_reload`. The counter belongs to the module and resets each round.

```squirrel
::Hevko2_0_0.Install({
    id = "studio.ak_glow"
    version = "1.0.0"
    api = 2
    requires = ["health", "weapon_events", "kill_events", "hooks"]
}, function(mod) {
    local key = "weapon_rifle_ak47"
    local path = "models/weapons/v_models/studio_ak/"
    mod.State.kills <- 0
    mod.RegisterWeapon(key, {
        provider = "health"
        materials = [path + "body"]
        worldMaterials = ["models/weapons/w_models/studio_ak/body"]
    })
    mod.RegisterWeaponEvents(key, {
        materials = [path + "action"]
        reloadCurve = function(elapsed, duration) {
            return duration > 0.0 ? elapsed / duration : 0.0
        }
    })
    mod.RegisterKillEvents(key, {
        killMaterials = [path + "streak"]
        notifyAllCommon = true
        onKill = function(player, weapon, info) { this.kills++ }
    })
    mod.RegisterEventHook("reset_runtime", "clear", function(params) {
        this.kills = 0
    })
})
```

<a id="api"></a>
## Module API and custom providers

`::Hevko2_0_0.Install(spec, init)` returns `true` after registration. Repeating the same `id`, `version` and runtime returns `true` without calling `init` again. Invalid dependencies, duplicate keys or initialization errors return `false`. Keep `init` declarative: external side effects cannot be rolled back.

Use `api = 2`. Module IDs, versions, provider names and hook IDs accept 1–96 lowercase ASCII letters, digits, dots, hyphens or underscores. Specify required features in `requires` or query `mod.Has(name)` for optional ones: `health`, `health_delta`, `weapon_events`, `kill_events`, `hooks`.

### Custom provider: continuous health

`mod.RegisterProvider(name, fn)` binds a calculation to the module. Here permanent HP drives a continuous gradient. Return `value` in 0–1, `tier` in 0–2 and the original measurement as `raw`. The renderer reads `value`. Return `null` to skip the update.

```squirrel
::Hevko2_0_0.Install({
    id = "studio.hp_gradient"
    version = "1.0.0"
    api = 2
}, function(mod) {
    mod.RegisterProvider("hp_ratio", function(player, cfg) {
        if (!player || !player.IsValid()) return null
        local hp = player.GetHealth().tofloat()
        local t = hp < 0 ? 0.0 : (hp > 100 ? 1.0 : hp / 100.0)
        return { value = t, tier = t >= 0.6 ? 2 : (t >= 0.3 ? 1 : 0), raw = hp }
    })
    mod.RegisterWeapon("weapon_rifle", {
        provider = "hp_ratio"
        materials = ["models/weapons/v_models/studio_m16/weapon_glow"]
    })
})
```

### Hooks and state

Registration methods are available only during `init`. `mod.State` is the module’s private table and the `this` of registered callbacks. It is shared by all players in the module. Keep player-specific data separately and clear it on `reset_runtime`. Provider names and hook IDs are scoped to each module. `health` and `health_delta` are reserved.

`mod.RegisterEventHook(event, id, function(params) { ... })` supports `player_say`, `weapon_fire`, `weapon_reload`, `player_death`, `infected_death`, `witch_killed`, `tank_killed` and `reset_runtime`. These hooks receive global events. Check the player and weapon in your callback.

`mod.RegisterTickHook(id, function(dt, now) { ... })` receives elapsed seconds and game time. Return `true` while animating to request the active interval (0.04 s); otherwise return `false` to allow idle polling (0.08 s).

<a id="migration"></a>
## Migrating from 1.x

| 1.x | 2.0 |
|---|---|
| `::Hevko.RegisterWeapon` | `mod.RegisterWeapon` |
| `::Hevko.RegisterWeaponEvents` | `mod.RegisterWeaponEvents` |
| `::Hevko.RegisterKillEvents` | `mod.RegisterKillEvents` |
| `::Hevko.RegisterProvider` | `mod.RegisterProvider` |
| `::Hevko.RegisterEventHook` | `mod.RegisterEventHook` |
| `::Hevko.RegisterTickHook` | `mod.RegisterTickHook` |

1. Start with the [versioned runtime](#start). Remove the old Hevko loader and shared 1.x files from the mod being migrated. Keep unrelated entry code.
2. Move registrations into a single `Install` per module. Keep the existing classnames, material paths and effect settings. Put private state in `mod.State`.
3. Load your own `init.nut` from the entry point. Do not append mod paths to the shared `registry.nut` or load event files individually. Check custom calls to internal 1.x helpers separately.

Keep the shared files identical across VPKs of the same version. `::Hevko2Registry1` coordinates module IDs and weapon keys across compatible runtimes. If a recognized 1.x registration owns a key, built-in 2.0 effects yield to it. This does not resolve conflicting model or VMT paths, unrelated callbacks or conflicts between two old mods.

<a id="help"></a>
## Troubleshooting

Run this in a VScript context after the entry point has loaded. `Status()` returns a snapshot of `running`, `modules`, `owners`, `features` and `warnings`. The console prints each diagnostic key once with the prefix `[Hevko 2.0.0]`.

```squirrel
if ("Hevko2_0_0" in getroottable()) {
    local s = ::Hevko2_0_0.Status()
    printl("running: " + s.running)
    foreach (id, entry in s.modules) printl(id + " @ " + entry.version)
    foreach (key, id in s.owners) printl(key + " -> " + id)
    foreach (key, msg in s.warnings) printl(key + ": " + msg)
} else {
    printl("Hevko 2.0.0 not loaded")
}
```

| Symptom | What to check |
|---|---|
| No output on a server | Check that the host loads the entry script and clients have the matching materials. A client-only install cannot start the server scripts. |
| `running: false` | The runtime loaded but no module started it. Check the `init.nut` path and `Install` result. |
| `already owned by` | Inspect `owners`. Merge registrations for one weapon or disable the competing replacement. |
| `legacy/…` | Check for a 1.x registration of the same key. Changing only the module ID will not free it. |
| Color stays fixed | Verify the actual model material, the target variable, proxy order and the self-illumination mask. Temporary HP counts. |
| Only first person works | Check `applyWorldModel` and the world model VMT paths. Action and kill pulses target the viewmodel. |
| Missing kill feedback | Check the active weapon, streak rules, `notifyAllCommon`, asset names and cooldowns. |

<a id="license"></a>
## License

Released under the [MIT License](LICENSE). Keep the copyright and license notice with copies of the framework.
