# blueos-watch-starter

Build **vivo / iQOO BlueOS watch faces and quick apps** from a Linux or macOS terminal — no BlueOS Studio IDE, no GUI, no Windows.

BlueOS (蓝河) is vivo's watch OS. The official toolchain only ships inside the macOS BlueOS Studio `.dmg`, the docs are thin, and half of what you need to know is not written down anywhere. This repo is the starter kit I wish I'd had:

- a script that pulls the official packaging CLI (`blueos-pack`) out of the Studio dmg and makes it run on Linux
- two working templates — a round 466×466 **watch face** and a minimal **quick app** — that build to `.rpk` with one command
- notes on the things that cost me days: manifest shape, round-screen safe area, the health API, sideloading

The build path is verified end to end — both templates build to `.rpk` locally and in GitHub Actions, with `blueos-pack 1.0.12-beta.13` from BlueOS Studio 2.2.1. The manifest rules, health-API import path and round-screen numbers come from a face that has actually been sideloaded onto an iQOO Watch 5 (466×466 round); the two templates in this repo have not been installed on a watch yet. If something misbehaves on yours, that is a bug here — please open an issue.

## Quick start

```bash
git clone https://github.com/halyfuAWA/blueos-watch-starter
cd blueos-watch-starter

tools/fetch-toolchain.sh        # ~840 MB dmg download + extract, once
tools/build.sh                  # builds both templates
# → templates/watchface-round/dist/watch-round/debug/com.example.starter.watchface.debug.1.0.0.rpk
```

Then sideload the `.rpk` from your phone with **OrbitV (蓝河助手)** → 本地安装. See [docs/05-sideload.md](docs/05-sideload.md).

Requires Node 18+ and `7z` (the script downloads a static `7zz` if you have none).

## What's in the box

```
templates/
  watchface-round/   466×466 round watch face — time, date, steps, battery, AOD
  app-hello/         minimal quick app (pages/Home/index.ux)
tools/
  fetch-toolchain.sh get blueos-pack out of the BlueOS Studio dmg
  build.sh           build all (or named) templates to .rpk
docs/
  01-toolchain.md    how the toolchain is extracted and made to work on Linux
  02-watchface.md    watch face structure, manifest, lifecycle, round-screen layout
  03-quickapp.md     quick app structure
  04-apis.md         health, battery, events, network
  05-sideload.md     installing an .rpk on the watch
  06-pitfalls.md     the mistakes that eat your afternoon
```

## Read this before you write code

Three things that are not obvious and will bite you:

1. **A watch face manifest must contain only `router.watchfaces`** — no `entry`, no `pages`. Add them and the watch treats the package as an app: it never shows up in the watch-face list (you only see a preview flash right after install).
2. **The face directory must be named `watch<id>`** and match the key in `router.watchfaces` (`watch900000101` ↔ `id: 900000101`).
3. **On the round 466 screen the full 466×466 square is not usable.** Keep content inside ~340 px of height and ≤330 px wide — the bottom arc cuts off anything that follows the rectangular layout.

More in [docs/06-pitfalls.md](docs/06-pitfalls.md).

## License

MIT — see [LICENSE](LICENSE).

`blueos-pack` itself is vivo's, MIT-licensed, and is **not** included in this repo; `tools/fetch-toolchain.sh` downloads it from the official BlueOS Studio dmg at build time.
