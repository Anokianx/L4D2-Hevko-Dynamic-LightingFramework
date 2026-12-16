# Hevko 2.0

[English](README.md) · [中文](README_CN.md) · **Español**

Sistema de iluminación dinámica para mods de armas de *Left 4 Dead 2*. **Anokianx** · `2.0.0` · [MIT](LICENSE)

Un fusil puede cambiar de color cuando su dueño pierde salud, iluminarse al recargar o reproducir un sonido distinto por cada baja de una racha. Hevko sigue al jugador y al arma y envía valores a tus materiales. Tú eliges las texturas, los colores y los efectos. Los scripts se incluyen en el VPK y los jugadores no necesitan otro complemento.

[Inicio rápido](#start) · [Archivos](#files) · [Materiales](#materials) · [Salud](#health) · [Clases](#keys) · [Acciones](#actions) · [Bajas](#kills) · [Ejemplo combinado](#combined) · [API](#api) · [Migración](#migration) · [Solución de problemas](#help)

**Novedades de 2.0:** cada mod registra sus materiales, eventos y estado privado en un módulo. Los mods de la misma versión comparten los eventos y un temporizador. Si dos módulos solicitan la misma arma, la conserva el primero que se registre correctamente. Para actualizar un VPK, consulta la [migración desde 1.x](#migration).

<a id="start"></a>
## Inicio rápido: un M16 que cambia de color

Empieza con un modelo de reemplazo que funcione y uno de los materiales que use. El ejemplo utiliza `weapon_rifle` y el nombre `studio_m16`. Elige un nombre único en minúsculas. El repositorio incluye scripts y plantillas VMT. El modelo, las texturas, los sonidos y las partículas los aporta tu mod.

**1. Prepara los scripts.** Selecciona **Code → Download ZIP** y extrae el repositorio. Elige uno de los métodos siguientes. Ambos crean una carpeta para la versión del sistema y un archivo `studio_m16/init.nut` para tu arma.

<details><summary>Generar los archivos con PowerShell</summary>

Abre PowerShell en la carpeta que contiene `scripts/` y `templates/`, cambia `$id` y ejecuta el bloque. Se crea una carpeta nueva sin modificar los originales.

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

<details><summary>Configuración manual y punto de entrada</summary>

1. Copia `core.nut`, `registry.nut`, `events/` y `providers/` desde `scripts/vscripts/hevko/` a `scripts/vscripts/hevko2/v2_0_0/` en tu mod.
2. Copia el [punto de entrada del repositorio](scripts/vscripts/director_base_addon.nut) allí como `bootstrap.nut` y sustituye `"hevko/" + file` por `"hevko2/v2_0_0/" + file`.
3. Copia [example_color.nut](scripts/vscripts/hevko/weapons/example_color.nut) a `scripts/vscripts/studio_m16/init.nut`, cambia `example.color` y `your_mod` por `studio_m16` e incluye la [licencia](LICENSE).
4. Añade este código a `scripts/vscripts/director_base_addon.nut` en tu mod:

```squirrel
IncludeScript("hevko2/v2_0_0/bootstrap", getroottable())
if ("Hevko2_0_0" in getroottable() && ::Hevko2_0_0.VERSION == "2.0.0" && ::Hevko2_0_0.API == 2)
    IncludeScript("studio_m16/init", getroottable())
```

</details>

**2. Vincula el material.** Abre `studio_m16/scripts/vscripts/studio_m16/init.nut`. Sustituye `models/weapons/v_models/studio_m16/weapon_glow` por la ruta de tu VMT sin `materials/` ni `.vmt`. Añade `MaterialModify` al VMT como se explica [más abajo](#materials).

**3. Empaqueta y verifica.** Integra los archivos en tu mod. Si ya existe `director_base_addon.nut`, añade el código generado al final. Coloca `scripts/`, `materials/` y los demás recursos en la raíz del VPK. Prueba en un servidor que cargue los scripts. Sin salud temporal, compara 80, 45 y 20 puntos: el ejemplo pasa de lavanda a ámbar y después a rojo.

<a id="files"></a>
## Estructura del repositorio y del VPK

| Código fuente | Función |
|---|---|
| [`director_base_addon.nut`](scripts/vscripts/director_base_addon.nut) | Carga el núcleo en un ámbito privado. |
| [`hevko/core.nut`](scripts/vscripts/hevko/core.nut) | Sigue a los jugadores, suaviza valores y controla materiales. |
| [`hevko/registry.nut`](scripts/vscripts/hevko/registry.nut) | Valida los módulos y asigna las armas. |
| [`hevko/providers/health.nut`](scripts/vscripts/hevko/providers/health.nut) | Tres niveles de salud efectiva. |
| [`hevko/providers/health_delta.nut`](scripts/vscripts/hevko/providers/health_delta.nut) | Cambio de estado por variación de salud. |
| [`hevko/events/weapon_events.nut`](scripts/vscripts/hevko/events/weapon_events.nut) | Disparo, recarga y empujón. |
| [`hevko/events/kill_events.nut`](scripts/vscripts/hevko/events/kill_events.nut) | Bajas, rachas, sonidos y partículas. |
| [`hevko/weapons/`](scripts/vscripts/hevko/weapons/) | Cinco ejemplos independientes. Ninguno se carga automáticamente. |

En el VPK, reserva la carpeta de versión para los archivos comunes. Guarda tu configuración en su propio directorio para evitar conflictos con los archivos de 1.x en `hevko/`.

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
## Materiales y plantillas VMT

Elige una plantilla para cada material y adapta las rutas de las texturas a tus VTF. Si conservas tu VMT, añade `MaterialModify` una sola vez al principio de `Proxies`, antes de los proxies que leen el valor.

```text
"Proxies"
{
    "MaterialModify" { "dummy" "0" }
}
```

- [hevko_simple_color.vmt](templates/hevko_simple_color.vmt) · `$selfillumtint` — Color RGB directo para un modelo autoiluminado.
- [hevko_scalar_vertexlit.vmt](templates/hevko_scalar_vertexlit.vmt) · `$hevko_t → $selfillumtint` — Color y pulso en un modelo iluminado.
- [hevko_scalar_unlit.vmt](templates/hevko_scalar_unlit.vmt) · `$hevko_t → $color` — Color y pulso en una capa sin iluminación.

Las plantillas escalares leen `$hevko_t`. Para una capa de acción o baja, copia la plantilla y cambia la variable exacta `$hevko_t` por `$hevko_fire`, `$hevko_reload` o `$hevko_kill`. Usa `0.0` como valor inicial y ajusta el color bajo. Declarar una variable sin utilizarla en los proxies no cambia el material.

<a id="health"></a>
## Salud y modos de iluminación

Cada ejemplo es un `init.nut` completo. Sustituye el identificador y las rutas de los recursos. Para aplicar varios efectos a la misma arma, usa el [ejemplo combinado](#combined).

### A. Color RGB directo

`health` suma la salud permanente y la temporal no negativa. Por debajo de 30 devuelve `0.0`, desde 30 hasta menos de 60 devuelve `0.5` y a partir de 60 devuelve `1.0`. Si el jugador está incapacitado o colgado de una cornisa, se usa el color bajo. El sistema interpola entre los tres colores RGB.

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

### B. Salida escalar para proxies personalizados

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

### C. Alternancia por cambios de salud

`health_delta` empieza en `0.0`. Compara la salud actual (entre 0 y 100) con la del último cambio, por jugador y arma. Con `step = 20`, pasar de 80 a 65 no cambia nada, bajar a 60 activa `1.0` y volver a 80 restaura `0.0`. Cada muestra alterna como máximo una vez. El estado se borra al reiniciar la ronda.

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

### Parámetros de `mod.RegisterWeapon(key, spec)`

| Campo | Valor predeterminado | Función |
|---|---|---|
| `provider` | `health` | Proveedor integrado o propio del módulo. |
| `mode` | `scalar` | Usa `color` para RGB. |
| `varName` | `$hevko_t` | Especifica la variable de color para RGB. |
| `materials` | `[]` | Materiales en primera persona. |
| `worldMaterials` | `materials` | Lista independiente para tercera persona. |
| `applyViewModel / applyWorldModel` | `true / true` | Activa cada vista por separado. |
| `thresholds` | `60 / 30` | Indica `highMin` y `midMin` juntos para salud. Para cambios, `step` vale 20 por defecto. |
| `lerpSpeed` | `7.5` | Un valor mayor acelera la transición. |
| `defaultValue` | `1.000 / highColor` | Valor de restauración en formato de texto. |

`materials` y `worldMaterials` admiten rutas o entradas como `{ material = "models/weapons/v_models/studio_m16/lens", varName = "$color" }`. Usa `/` en las rutas del script. Las listas de acciones y bajas usan solo rutas de texto.

<a id="keys"></a>
## Clases de armas habituales de L4D2

La clave es el nombre de clase del juego. Un modelo de reemplazo usa la clase del arma original, no la ruta del modelo ni el título de Workshop.

- **Fusiles** — `weapon_rifle`, `weapon_rifle_ak47`, `weapon_rifle_desert`, `weapon_rifle_sg552`, `weapon_rifle_m60`
- **Fusiles de precisión** — `weapon_sniper_awp`, `weapon_sniper_scout`, `weapon_sniper_military`, `weapon_hunting_rifle`
- **Subfusiles** — `weapon_smg`, `weapon_smg_silenced`, `weapon_smg_mp5`
- **Escopetas** — `weapon_pumpshotgun`, `weapon_shotgun_chrome`, `weapon_autoshotgun`, `weapon_shotgun_spas`
- **Pistolas** — `weapon_pistol`, `weapon_pistol_magnum`
- **Cuerpo a cuerpo** — `weapon_melee`, `weapon_melee:katana`, `weapon_melee:fireaxe`

`weapon_rifle` corresponde al M16 y `weapon_rifle_desert` al SCAR. `weapon_melee` abarca todas las armas cuerpo a cuerpo. Usa `weapon_melee:<nombre_del_script>` para seleccionar una. La clave genérica entra en conflicto con claves específicas de otros módulos.

<a id="actions"></a>
## Disparo, recarga y empujón

`mod.RegisterWeaponEvents(key, spec)` controla efectos en primera persona. El disparo genera un pulso decreciente. La recarga usa `weapon_reload` y `m_bInReload`. El empujón comprueba el botón y el tiempo de espera y utiliza el canal de disparo. Los tiempos se expresan en segundos.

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

| Campo | Valor predeterminado | Función |
|---|---|---|
| `fireMaterials / reloadMaterials` | `materials` | Listas independientes por canal. |
| `fireVar / reloadVar` | `$hevko_fire / $hevko_reload` | Salidas de 0 a 1. |
| `fireDuration / reloadDuration` | `0.16 / 2.20` | Ajusta la recarga a la animación. |
| `reloadCancelMinTime / reloadCancelMargin` | `0.35 / 0.55` | Primera comprobación de cancelación y margen final. |
| `shoveEnabled / shoveButton` | `true / 2048` | Botón de ataque secundario. |
| `shoveDuration / shoveCooldown` | `0.34 / 0.58` | Duración e intervalo entre pulsos. |
| `precacheSounds` | `[]` | Rutas WAV relativas a `sound/`. |

`onFire(player, weapon, params)` y `onReload(player, weapon, params)` reciben los datos del evento. En una recarga detectada por sondeo, `params` puede ser `null`. `onShove(player, weapon, now)` recibe el tiempo de juego. `reloadCurve(elapsed, duration)` sustituye la curva de subida, meseta y caída. `reloadFireBoost(elapsed, duration)` eleva la salida de disparo si devuelve un valor superior. Ambas curvas deben devolver un número de 0 a 1.

<a id="kills"></a>
## Bajas, rachas y partículas

`mod.RegisterKillEvents(key, spec)` cuenta las rachas por atacante y arma. Comprueba el arma activa y agrupa avisos de muerte duplicados. Para el mismo índice de víctima, descarta los avisos de prioridad igual o inferior durante 0,4 segundos. Sustituye las rutas de sonido y los nombres de partículas u omite los campos que no utilices.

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

| Campo | Valor predeterminado | Función |
|---|---|---|
| `streakWindow / maxStreak` | `5.0 / 5` | Intervalo entre bajas válidas y límite de la racha. |
| `streakOnCommon / streakOnCommonHeadshot` | `false / true` | Contar bajas comunes o disparos a la cabeza. |
| `streakOnSpecial / streakOnBoss` | `true / true` | Infectados especiales y jefes. Los jefes también tienen `isSpecial`. |
| `bossSetsMaxStreak` | `true` | Una baja válida de jefe completa la racha. |
| `notifyAllCommon / includeBots` | `false / false` | Notificar bajas comunes a `onKill`; aceptar atacantes controlados por el juego. |
| `streakSounds / streakVolume / streakPitchStep` | `[] / 0.90 / 0` | Se repite el último sonido. El cambio de tono requiere una lista de un solo sonido. |
| `soundCooldown / specialSoundCooldown` | `0.24 / 0.06` | Intervalos de sonidos de racha y especiales. |
| `commonSoundVolume / commonSoundCooldown` | `0.45 / 0.42` | Sonido de baja común. |
| `specialSoundVolume / bossSoundVolume` | `0.92 / 1.00` | Volúmenes de especiales y jefes. |
| `killMaterials / killVar / killDuration` | `[] / $hevko_kill / 0.65` | Pulso en primera persona para bajas válidas, especiales y jefes. |
| `headshotParticleCooldown / specialParticleCooldown` | `0.16 / 0.05` | Las partículas comunes comparten el intervalo de los disparos a la cabeza. |
| `particleStopTime / particleLifetime` | `1.60 / 2.40` | Detener la emisión y eliminar la entidad. |
| `bossParticleStopTime / bossParticleLifetime` | `2.20 / 3.20` | Tiempos de partículas de jefes. |
| `maxActiveParticles` | `12` | Límite de entidades de partículas activas. |

**Sonidos:** `commonSound`, `headshotSound`, `specialSound`, `bossSound` y `streakSounds` usan rutas relativas a `sound/`. `precacheSounds` añade rutas adicionales. `bossSound` tiene prioridad para los jefes. En disparos a la cabeza, una lista de rachas no vacía tiene prioridad sobre `headshotSound`.

**Partículas:** `commonParticle`, `headshotParticle`, `specialParticle` y `bossParticle` reciben nombres de sistemas, no rutas PCF. Ajusta la altura con `commonOffsetZ` (38), `headshotOffsetZ` (54), `specialOffsetZ` (42), `witchOffsetZ` (40) y `tankOffsetZ` (56).

**`onKill(player, weapon, info)`** recibe `targetType` (`common`, `special`, `witch`, `tank`), `streak`, `maxStreak`, `isHeadshot`, `isSpecial`, `isBoss`, `zombieType`, `pos`, `victim` y `now`. Comprueba que `pos` no sea `null` y que la víctima siga siendo válida.

<a id="combined"></a>
## Un arma con tres efectos

Agrupa los tres registros en una sola llamada a `Install`. El ejemplo usa materiales separados para salud, acciones y bajas. El material de acciones debe leer `$hevko_fire` y `$hevko_reload`. El contador pertenece al módulo y se reinicia cada ronda.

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
## API de módulos y proveedores personalizados

`::Hevko2_0_0.Install(spec, init)` devuelve `true` al registrar el módulo. Repetir `id`, `version` y versión del núcleo devuelve `true` sin volver a ejecutar `init`. Los requisitos incumplidos, las claves duplicadas o los errores de inicialización devuelven `false`. Limita `init` a declaraciones; los efectos externos no se pueden deshacer.

Usa `api = 2`. Los identificadores, las versiones y los nombres de proveedores y enlaces admiten de 1 a 96 letras minúsculas ASCII, dígitos, puntos, guiones o guiones bajos. Declara los requisitos en `requires` o consulta funciones opcionales con `mod.Has(name)`: `health`, `health_delta`, `weapon_events`, `kill_events`, `hooks`.

### Proveedor personalizado: salud continua

`mod.RegisterProvider(name, fn)` registra una función propia del módulo. Aquí la salud permanente controla un degradado continuo. Devuelve `value` entre 0 y 1, `tier` entre 0 y 2 y la medida original en `raw`. El material utiliza `value`. Devuelve `null` para omitir una actualización.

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

### Eventos, actualizaciones y estado

Los métodos de registro solo se pueden usar durante `init`. `mod.State` es la tabla privada del módulo y el valor de `this` en las funciones registradas. Todos los jugadores del módulo comparten la tabla. Separa los datos por jugador y bórralos en `reset_runtime`. Los nombres de proveedores y enlaces son locales al módulo. `health` y `health_delta` están reservados.

`mod.RegisterEventHook(event, id, function(params) { ... })` admite `player_say`, `weapon_fire`, `weapon_reload`, `player_death`, `infected_death`, `witch_killed`, `tank_killed` y `reset_runtime`. Estos eventos son globales. Filtra el jugador y el arma en tu función.

`mod.RegisterTickHook(id, function(dt, now) { ... })` recibe los segundos transcurridos y el tiempo de juego. Devuelve `true` durante una animación para solicitar el intervalo activo (0,04 s) y `false` para permitir el intervalo de reposo (0,08 s).

<a id="migration"></a>
## Migración desde 1.x

| 1.x | 2.0 |
|---|---|
| `::Hevko.RegisterWeapon` | `mod.RegisterWeapon` |
| `::Hevko.RegisterWeaponEvents` | `mod.RegisterWeaponEvents` |
| `::Hevko.RegisterKillEvents` | `mod.RegisterKillEvents` |
| `::Hevko.RegisterProvider` | `mod.RegisterProvider` |
| `::Hevko.RegisterEventHook` | `mod.RegisterEventHook` |
| `::Hevko.RegisterTickHook` | `mod.RegisterTickHook` |

1. Prepara los [archivos con versión](#start). Retira del mod el cargador y los archivos comunes de Hevko 1.x. Conserva el código de otros complementos.
2. Agrupa los registros del módulo en una llamada a `Install`. Conserva las clases, rutas y parámetros. Guarda el estado privado en `mod.State`.
3. Carga tu `init.nut` desde el punto de entrada. No añadas rutas al `registry.nut` compartido ni cargues archivos de eventos por separado. Revisa las llamadas a funciones internas de 1.x.

Mantén idénticos los archivos comunes de la misma versión en todos los VPK. `::Hevko2Registry1` coordina identificadores y armas entre versiones compatibles. Los efectos integrados de 2.0 ceden ante registros reconocidos de 1.x. Esto no resuelve conflictos entre modelos, materiales, funciones independientes o dos mods antiguos.

<a id="help"></a>
## Solución de problemas

Ejecuta este código en VScript después de cargar el punto de entrada. `Status()` devuelve una copia de `running`, `modules`, `owners`, `features` y `warnings`. Cada diagnóstico aparece una vez en la consola con el prefijo `[Hevko 2.0.0]`.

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

| Síntoma | Qué comprobar |
|---|---|
| Sin efecto en un servidor | Comprueba que el servidor cargue el script y los clientes tengan los materiales. Una instalación solo en el cliente no inicia los scripts del servidor. |
| `running: false` | El núcleo se cargó sin iniciar un módulo. Revisa la ruta de `init.nut` y el resultado de `Install`. |
| `already owned by` | Consulta `owners`. Agrupa los registros del arma o desactiva el reemplazo incompatible. |
| `legacy/…` | Busca un registro de 1.x para la misma arma. Cambiar solo el identificador no libera la clave. |
| Color fijo | Comprueba el material, la variable, el orden de los proxies y la máscara de autoiluminación. La salud temporal también cuenta. |
| Solo funciona en primera persona | Revisa `applyWorldModel` y las rutas del modelo externo. Los pulsos de acción y bajas se aplican en primera persona. |
| Sin respuesta al eliminar un objetivo | Revisa el arma activa, las reglas de racha, `notifyAllCommon`, los recursos y los tiempos de espera. |

<a id="license"></a>
## Licencia

Distribuido bajo la [licencia MIT](LICENSE). Conserva el aviso de derechos de autor y la licencia al distribuir copias del sistema.
