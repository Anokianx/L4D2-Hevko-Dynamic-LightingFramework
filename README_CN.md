# Hevko 2.0

[English](README.md) · **中文** · [Español](README_ES.md)

适用于《求生之路 2》武器 MOD 的动态发光框架。**Anokianx** · `2.0.0` · [MIT](LICENSE)

一把步枪可以随持有者的血量变色，在换弹时亮起，也可以按连杀数播放不同的音效。Hevko 跟踪玩家和武器，把状态写入材质变量。贴图、配色和特效由作品自行定义。脚本随作品一起打包，玩家无需另装框架。

[快速接入](#start) · [文件说明](#files) · [材质](#materials) · [血量](#health) · [武器类名](#keys) · [动作](#actions) · [击杀](#kills) · [组合示例](#combined) · [接口](#api) · [迁移](#migration) · [排错](#help)

**2.0 的变化：** 每件作品在同一个模块中注册材质、事件和私有状态。同版本共用一组监听器和一个定时器。两个模块申请同一把武器时，先注册成功的模块保留控制权。已有作品请先看 [1.x 迁移](#migration)。

<a id="start"></a>
## 快速接入：让 M16 随血量变色

先准备好能正常显示的替换模型，找到模型实际使用的一个材质。这里以 M16（`weapon_rifle`）为例，作品目录名用 `studio_m16`，发布时换成自己的小写英文标识。仓库提供脚本和 VMT 模板，模型、贴图、音效和粒子由作品提供。

**1. 准备脚本。** 在 GitHub 选择 **Code → Download ZIP** 并解压。展开下方任一种接入方式，准备带版本目录的框架和独立的武器配置 `studio_m16/init.nut`。

<details><summary>用 PowerShell 自动生成</summary>

在包含 `scripts/` 和 `templates/` 的目录打开 PowerShell，修改 `$id` 后运行整段命令。它会新建作品目录，保留原文件。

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

<details><summary>手动接入与入口文件</summary>

1. 将 `scripts/vscripts/hevko/` 中的 `core.nut`、`registry.nut`、`events/`、`providers/` 复制到作品的 `scripts/vscripts/hevko2/v2_0_0/`。
2. 把[仓库入口](scripts/vscripts/director_base_addon.nut)复制到该目录，改名为 `bootstrap.nut`，将 `"hevko/" + file` 改为 `"hevko2/v2_0_0/" + file`。
3. 将 [example_color.nut](scripts/vscripts/hevko/weapons/example_color.nut) 复制为 `scripts/vscripts/studio_m16/init.nut`，把 `example.color` 和 `your_mod` 换成 `studio_m16`。一并保留[许可证](LICENSE)。
4. 在作品的 `scripts/vscripts/director_base_addon.nut` 中加入以下代码：

```squirrel
IncludeScript("hevko2/v2_0_0/bootstrap", getroottable())
if ("Hevko2_0_0" in getroottable() && ::Hevko2_0_0.VERSION == "2.0.0" && ::Hevko2_0_0.API == 2)
    IncludeScript("studio_m16/init", getroottable())
```

</details>

**2. 绑定材质。** 打开 `studio_m16/scripts/vscripts/studio_m16/init.nut`，把 `models/weapons/v_models/studio_m16/weapon_glow` 换成模型实际使用的 VMT 路径，去掉开头的 `materials/` 和末尾的 `.vmt`。按[材质说明](#materials)为这个 VMT 加入 `MaterialModify`。

**3. 打包并验证。** 将生成的文件合入作品。已有 `director_base_addon.nut` 时，把生成的入口代码追加到原入口。打包时让 `scripts/`、`materials/` 等直接位于 VPK 根目录。在加载了脚本的主机上测试。没有临时血量时，分别观察 80、45、20 点血量，默认示例会从淡紫过渡到橙黄，再变为红色。

<a id="files"></a>
## 仓库文件与 VPK 结构

| 仓库文件 | 用途 |
|---|---|
| [`director_base_addon.nut`](scripts/vscripts/director_base_addon.nut) | 在私有作用域中加载运行时。 |
| [`hevko/core.nut`](scripts/vscripts/hevko/core.nut) | 跟踪玩家、平滑数值、管理材质控制器。 |
| [`hevko/registry.nut`](scripts/vscripts/hevko/registry.nut) | 检查依赖并分配武器归属。 |
| [`hevko/providers/health.nut`](scripts/vscripts/hevko/providers/health.nut) | 三档有效血量。 |
| [`hevko/providers/health_delta.nut`](scripts/vscripts/hevko/providers/health_delta.nut) | 按血量变化翻转状态。 |
| [`hevko/events/weapon_events.nut`](scripts/vscripts/hevko/events/weapon_events.nut) | 开火、换弹、推击。 |
| [`hevko/events/kill_events.nut`](scripts/vscripts/hevko/events/kill_events.nut) | 击杀、连杀、音效与粒子。 |
| [`hevko/weapons/`](scripts/vscripts/hevko/weapons/) | 五份独立示例，默认均不加载。 |

VPK 中只有公共运行文件放入版本目录。作品配置使用独有路径，避免和旧版 `hevko/` 下的同名脚本互相覆盖。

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
## 材质与 VMT 模板

每个材质按用途选一份模板，将贴图路径换成作品的 VTF。保留现有 VMT 时，在 `Proxies` 内加入一次 `MaterialModify`，放在读取变量的其他代理之前。

```text
"Proxies"
{
    "MaterialModify" { "dummy" "0" }
}
```

- [hevko_simple_color.vmt](templates/hevko_simple_color.vmt) · `$selfillumtint` — 直接控制模型自发光颜色。
- [hevko_scalar_vertexlit.vmt](templates/hevko_scalar_vertexlit.vmt) · `$hevko_t → $selfillumtint` — 控制受光模型的发光颜色与脉冲。
- [hevko_scalar_unlit.vmt](templates/hevko_scalar_unlit.vmt) · `$hevko_t → $color` — 控制无光照叠加层的颜色与脉冲。

标量模板默认读取 `$hevko_t`。要做动作或击杀叠加层，可另存一份模板，将完整变量名 `$hevko_t` 改为 `$hevko_fire`、`$hevko_reload` 或 `$hevko_kill`，把初值设为 `0.0`，再调整低档颜色。只声明变量而没有代理读取它，画面不会变化。

<a id="health"></a>
## 血量检测与发光模式

下面每份示例都可独立用作 `init.nut`。请替换示例 ID 和资源路径。同一把武器要叠加多种效果时，见[组合示例](#combined)。

### A. 直接输出 RGB

`health` 将实血与非负临时血量相加。默认低于 30 输出 `0.0`，30 至不足 60 输出 `0.5`，60 及以上输出 `1.0`。倒地或挂边时使用低档颜色。框架在三组 RGB 之间平滑过渡。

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

### B. 输出标量供材质代理使用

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

### C. 按血量变化切换形态

`health_delta` 从 `0.0` 开始，按玩家和武器键分别记录上一次切换时的血量，有效血量限制在 0–100。设置 `step = 20` 时，从 80 降到 65 不变，继续降到 60 切换为 `1.0`，治疗回 80 又切回 `0.0`。一次采样即使跨过多个步长也只翻转一次，回合重置时清空状态。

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

### `mod.RegisterWeapon(key, spec)` 参数

| 字段 | 默认值 | 说明 |
|---|---|---|
| `provider` | `health` | 内置或模块私有状态源。 |
| `mode` | `scalar` | 输出 RGB 时使用 `color`。 |
| `varName` | `$hevko_t` | 颜色模式需指定颜色变量。 |
| `materials` | `[]` | 第一人称材质路径。 |
| `worldMaterials` | `materials` | 可单独指定第三人称材质。 |
| `applyViewModel / applyWorldModel` | `true / true` | 独立控制两种视角。 |
| `thresholds` | `60 / 30` | 血量分档要同时设置 `highMin`、`midMin`；变化检测用 `step`，默认 20。 |
| `lerpSpeed` | `7.5` | 数值越大，过渡越快。 |
| `defaultValue` | `1.000 / highColor` | 恢复默认状态时写入的字符串。 |

`materials` 和 `worldMaterials` 支持路径字符串，也可以用 `{ material = "models/weapons/v_models/studio_m16/lens", varName = "$color" }` 为单个材质指定变量。脚本内路径使用 `/`。动作与击杀的材质列表只填路径字符串。

<a id="keys"></a>
## 常见 L4D2 武器类名

武器键填写游戏内置类名。替换模型沿用原武器的类名，不能填模型路径或创意工坊标题。

- **步枪** — `weapon_rifle`, `weapon_rifle_ak47`, `weapon_rifle_desert`, `weapon_rifle_sg552`, `weapon_rifle_m60`
- **狙击枪** — `weapon_sniper_awp`, `weapon_sniper_scout`, `weapon_sniper_military`, `weapon_hunting_rifle`
- **冲锋枪** — `weapon_smg`, `weapon_smg_silenced`, `weapon_smg_mp5`
- **霰弹枪** — `weapon_pumpshotgun`, `weapon_shotgun_chrome`, `weapon_autoshotgun`, `weapon_shotgun_spas`
- **手枪** — `weapon_pistol`, `weapon_pistol_magnum`
- **近战** — `weapon_melee`, `weapon_melee:katana`, `weapon_melee:fireaxe`

`weapon_rifle` 对应 M16，`weapon_rifle_desert` 对应 SCAR。`weapon_melee` 覆盖全部近战脚本。只替换一种近战时，用 `weapon_melee:<脚本名>`。通用近战键与其他模块的专用近战键存在归属冲突。

<a id="actions"></a>
## 开火、换弹与推击

`mod.RegisterWeaponEvents(key, spec)` 控制第一人称动作效果。开火产生衰减脉冲，换弹结合 `weapon_reload` 和 `m_bInReload` 检测。推击按输入掩码与冷却判断，复用开火通道。时间单位均为秒。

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

| 字段 | 默认值 | 说明 |
|---|---|---|
| `fireMaterials / reloadMaterials` | `materials` | 可为两个通道分别指定材质。 |
| `fireVar / reloadVar` | `$hevko_fire / $hevko_reload` | 输出范围为 0 到 1。 |
| `fireDuration / reloadDuration` | `0.16 / 2.20` | 根据动画长度调整换弹效果。 |
| `reloadCancelMinTime / reloadCancelMargin` | `0.35 / 0.55` | 最早检测取消的时间与尾段容差。 |
| `shoveEnabled / shoveButton` | `true / 2048` | 默认检测副攻击键。 |
| `shoveDuration / shoveCooldown` | `0.34 / 0.58` | 脉冲长度与重复间隔。 |
| `precacheSounds` | `[]` | 相对 `sound/` 的 WAV 路径。 |

`onFire(player, weapon, params)` 和 `onReload(player, weapon, params)` 接收事件参数。通过轮询发现换弹时，`params` 可能为 `null`。`onShove(player, weapon, now)` 接收游戏时间。`reloadCurve(elapsed, duration)` 可替换默认的渐亮、保持、渐暗曲线。`reloadFireBoost(elapsed, duration)` 返回值高于当前开火值时提升开火通道。两个曲线函数都返回 0 到 1 之间的数值。

<a id="kills"></a>
## 击杀、连杀与粒子

`mod.RegisterKillEvents(key, spec)` 按攻击者和武器分别计算连杀。框架匹配当前武器，并合并重复死亡通知。同一受害者索引在 0.4 秒内重复上报时，忽略同级或更低优先级的通知。请替换示例音效路径与粒子系统名，未使用的字段可直接省略。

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

| 字段 | 默认值 | 说明 |
|---|---|---|
| `streakWindow / maxStreak` | `5.0 / 5` | 有效击杀之间允许的间隔和连杀上限。 |
| `streakOnCommon / streakOnCommonHeadshot` | `false / true` | 普通感染者击杀、爆头是否计入。 |
| `streakOnSpecial / streakOnBoss` | `true / true` | 特感与首领。首领也带有 `isSpecial` 标记。 |
| `bossSetsMaxStreak` | `true` | 计入连杀的首领击杀直接升至最高档。 |
| `notifyAllCommon / includeBots` | `false / false` | 普通击杀也触发回调；允许 AI 队友作为攻击者。 |
| `streakSounds / streakVolume / streakPitchStep` | `[] / 0.90 / 0` | 超过列表长度时沿用最后一条，单音效列表可按档升调。 |
| `soundCooldown / specialSoundCooldown` | `0.24 / 0.06` | 连杀与特感音效间隔。 |
| `commonSoundVolume / commonSoundCooldown` | `0.45 / 0.42` | 普通击杀音效。 |
| `specialSoundVolume / bossSoundVolume` | `0.92 / 1.00` | 特感与首领音量。 |
| `killMaterials / killVar / killDuration` | `[] / $hevko_kill / 0.65` | 计入连杀的击杀、特感及首领触发第一人称脉冲。 |
| `headshotParticleCooldown / specialParticleCooldown` | `0.16 / 0.05` | 普通击杀粒子共用爆头冷却。 |
| `particleStopTime / particleLifetime` | `1.60 / 2.40` | 停止发射与删除实体的时间。 |
| `bossParticleStopTime / bossParticleLifetime` | `2.20 / 3.20` | 首领粒子的停止与删除时间。 |
| `maxActiveParticles` | `12` | 活跃粒子实体上限。 |

**音效：** `commonSound`、`headshotSound`、`specialSound`、`bossSound` 和 `streakSounds` 填相对 `sound/` 的路径。额外预缓存用 `precacheSounds`。首领优先使用配置的 `bossSound`。爆头时若连杀列表非空，优先播放列表音效。

**粒子：** `commonParticle`、`headshotParticle`、`specialParticle`、`bossParticle` 填粒子系统名，不填 PCF 路径。高度偏移用 `commonOffsetZ`（38）、`headshotOffsetZ`（54）、`specialOffsetZ`（42）、`witchOffsetZ`（40）、`tankOffsetZ`（56）。

**`onKill(player, weapon, info)`** 中的 `info` 包含 `targetType`（`common`、`special`、`witch`、`tank`）、`streak`、`maxStreak`、`isHeadshot`、`isSpecial`、`isBoss`、`zombieType`、`pos`、`victim` 和 `now`。使用前检查 `pos` 是否为空、受害者实体是否仍有效。

<a id="combined"></a>
## 一把武器同时使用三类效果

把三类注册写进同一次 `Install`。下面的示例为血量、动作和击杀分别绑定材质。动作材质需要同时读取 `$hevko_fire` 和 `$hevko_reload`。击杀计数属于模块，随回合重置。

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
## 模块接口与自定义状态源

`::Hevko2_0_0.Install(spec, init)` 注册成功返回 `true`。同一运行版本重复加载相同 `id`、`version` 时，直接返回 `true`，不再执行 `init`。依赖缺失、键名冲突或初始化异常返回 `false`。建议在 `init` 中只做声明，脚本自行产生的外部副作用无法回滚。

使用 `api = 2`。模块 ID、版本号、状态源名和钩子 ID 长度为 1–96，可使用小写英文字母、数字、点、连字符和下划线。硬依赖写入 `requires`，可选能力用 `mod.Has(name)` 查询：`health`、`health_delta`、`weapon_events`、`kill_events`、`hooks`。

### 自定义状态源：连续血量

`mod.RegisterProvider(name, fn)` 注册模块私有的计算函数。这个示例用实血驱动连续渐变。返回 `value`（0–1）、`tier`（0–2）和原始读数 `raw`，材质计算读取 `value`。本次无需更新时返回 `null`。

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

### 事件钩子、定时更新与状态

注册方法仅在 `init` 执行期间可用。`mod.State` 是模块私有表，也是注册回调中的 `this`。同一模块的玩家共享这张表；按玩家记录的数据需要自行分开，并在 `reset_runtime` 时清理。状态源名和钩子 ID 按模块隔离，`health` 和 `health_delta` 为保留名称。

`mod.RegisterEventHook(event, id, function(params) { ... })` 支持 `player_say`、`weapon_fire`、`weapon_reload`、`player_death`、`infected_death`、`witch_killed`、`tank_killed`、`reset_runtime`。这类钩子接收全局事件，需要自行筛选玩家和武器。

`mod.RegisterTickHook(id, function(dt, now) { ... })` 接收距上次更新的秒数和当前游戏时间。动画进行时返回 `true` 请求活跃间隔（0.04 秒），其他时候返回 `false` 允许空闲扫描（0.08 秒）。

<a id="migration"></a>
## 从 1.x 迁移

| 1.x | 2.0 |
|---|---|
| `::Hevko.RegisterWeapon` | `mod.RegisterWeapon` |
| `::Hevko.RegisterWeaponEvents` | `mod.RegisterWeaponEvents` |
| `::Hevko.RegisterKillEvents` | `mod.RegisterKillEvents` |
| `::Hevko.RegisterProvider` | `mod.RegisterProvider` |
| `::Hevko.RegisterEventHook` | `mod.RegisterEventHook` |
| `::Hevko.RegisterTickHook` | `mod.RegisterTickHook` |

1. 按[快速接入](#start)准备带版本目录的运行文件。从正在迁移的作品中移除旧 Hevko 引导和共享的 1.x 文件，保留入口中其他脚本的代码。
2. 把同一模块的注册集中到一次 `Install` 中，沿用原有类名、材质路径和特效参数。私有状态放入 `mod.State`。
3. 从作品入口加载自己的 `init.nut`。无需向共享的 `registry.nut` 追加作品路径，也无需单独加载事件文件。旧脚本若直接调用了 1.x 内部函数，需逐项检查。

同一版本的公共文件在不同 VPK 中应保持一致。`::Hevko2Registry1` 在兼容的运行版本之间协调模块 ID 与武器归属。检测到 1.x 已注册相同武器时，2.0 内置效果会让位。模型或 VMT 同路径覆盖、第三方独立回调、两个旧版作品之间的冲突仍需分别处理。

<a id="help"></a>
## 常见问题与排查

入口加载后，可在 VScript 环境中执行下方代码。`Status()` 返回 `running`、`modules`、`owners`、`features`、`warnings` 的快照。控制台日志前缀为 `[Hevko 2.0.0]`，同一诊断键只打印一次。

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

| 现象 | 排查方法 |
|---|---|
| 单机有效，进服务器无效果 | 检查主机是否加载入口脚本、客户端是否装有匹配材质。只在客户端安装无法启动服务器脚本。 |
| `running: false` | 框架已加载，尚无模块成功启动。检查 `init.nut` 路径和 `Install` 结果。 |
| `already owned by` | 查看 `owners`，合并同一武器的注册，或停用冲突的替换包。 |
| `legacy/…` | 检查 1.x 是否已注册同一武器，仅改模块 ID 无法释放武器键。 |
| 颜色不变 | 核对模型实际材质、目标变量、代理顺序和自发光遮罩。临时血量也计入分档。 |
| 仅第一人称有效 | 检查 `applyWorldModel` 和第三人称 VMT 路径。动作与击杀脉冲作用于第一人称模型。 |
| 击杀反馈缺失 | 检查当前武器、连杀条件、`notifyAllCommon`、资源名和冷却时间。 |

<a id="license"></a>
## 许可证

采用 [MIT 许可证](LICENSE)。分发框架副本时，请保留原版权声明和许可文本。
