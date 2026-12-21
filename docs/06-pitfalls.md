# 06 · Pitfalls

Every item here cost real time. Grouped by where it bites.

## Packaging / manifest

| symptom | cause | fix |
|---|---|---|
| Face never appears in the watch-face picker; you only see one flash preview after install | manifest has `router.entry` + `router.pages` alongside `watchfaces` → packaged as an app | a face manifest has **only** `router.watchfaces` |
| `[ERROR] 编译失败：请确认manifest.json中配置的文件路径存在：Home/index.ux` | `router.pages` key missing the `pages/` prefix | key it `"pages/Home"`, entry `"pages/Home"` |
| `jax build` says success but there is no `.rpk` | blueos-pack prints `[ERROR] …` and still exits 0 | check output for `[ERROR]` and for the `.rpk` (that is what `tools/build.sh` does) |
| `jax debug` → `unknown command 'debug'` | the verbs are `build` and `release` | `jax build` |
| `npm install blueos-pack` → 404 | not on public npm; README's registry is vivo-internal | use `tools/fetch-toolchain.sh` |
| dmg download → 403 | CDN wants a browser UA **and** a referer | see [01-toolchain](01-toolchain.md) |
| 7z exits 2 while extracting the dmg | refuses to recreate macOS symlinks | ignore, check `blueos-pack/` exists |
| esbuild / rollup fail on Linux | dmg ships `darwin-arm64` native packages only | install `@esbuild/linux-x64` + `@rollup/rollup-linux-x64-gnu` at the exact bundled versions |

## Runtime / display

| symptom | cause | fix |
|---|---|---|
| Face content cut off at the bottom | laid out for a 432×514 square watch | round 466: content ≤ ~340 px tall, ≤ 330 px wide |
| Time reads `17 14` in a screenshot | blinking colon (`' '` on alternate ticks) | write `{{hh}}:{{mm}}`, no blinking |
| Steps show `--` on Watch 5 | `import health from '@service.health'` (old sample) | `import health from '@blueos.health.health'` |
| Data freezes on the first value | refreshed only in `onInit` | refresh in `onShow` and on the relevant event; for a polling source re-arm on a timer |
| Face keeps ticking with screen off | `setTimeout` chain not stopped on `onHide` / AOD | stop it in `onHide` and on `SCREEN_AOD`, restart in `onShow` |
| Fetch to a public URL fails with `generic error` | the watch goes out through the phone's Bluetooth bridge — no internet, no overlay | serve data from the phone's LAN; the watch cannot reach cloud hosts |
| `res.data` JSON parse throws | `res.data` may be an object or a string | `typeof res.data === 'string' ? JSON.parse(res.data) : res.data` |
| `storage.getSync(...)` throws | feature not declared / firmware differs | try/catch and default (e.g. 24h) |

## Sideloading

| symptom | cause | fix |
|---|---|---|
| OrbitV says `扩展程序包根目录缺少 orbitv.json` | you used the 扩展程序 page (OrbitPkg) | use 本地安装 |
| Screen black after install | system applying / restarting the face | wait, then open the face picker |
| Cannot install from the desktop | no adb on the watch, no usable BT on the desktop | install from the phone via OrbitV |

## When in doubt, ask the watch

The face picker, the app list, and `preview.vug` are the three places where a bad manifest shows up. If a package installs but "does nothing", unzip the `.rpk` and read the `manifest.json` inside it — the packer normalises things (for example `blueos.health.health` → `service.health`) and what is in the `.rpk` is what the watch actually reads.
