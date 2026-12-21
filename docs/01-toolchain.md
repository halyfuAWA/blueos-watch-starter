# 01 · Toolchain

BlueOS projects are packaged by a Node CLI called **`blueos-pack`** (the binary is also wired up as `jax`). It is MIT-licensed, but it is **not on npm** — the public npm registry has no `blueos-pack` package, and the registry its README mentions (`http://npm.vmic.xyz/`) is vivo-internal and unreachable from the outside.

The only public copy ships inside the macOS BlueOS Studio `.dmg`:

```
BlueOS Studio.app/Contents/Resources/app/extensions/blueos-debugger/node_modules/blueos-pack
```

So `tools/fetch-toolchain.sh` does this:

1. downloads the Studio dmg (~836 MB),
2. extracts only the `blueos-debugger/node_modules` subtree,
3. adds the **Linux** native binaries the macOS build lacks,
4. writes a `jax` wrapper.

Everything lands in `~/.blueos-toolchain` (override with `BLUEOS_TOOLCHAIN_HOME`).

## The dmg URL needs a browser UA and a referer

The CDN answers **HTTP 403** to a bare `curl`. Both of these have to be set:

```bash
curl -fL -A "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 \
(KHTML, like Gecko) Chrome/131.0 Safari/537.36" \
     -e "https://studio.blueos.com.cn/install" \
     -o blue-os-studio.dmg \
     "https://ide-extensionstatic.vivo.com.cn/ide-extension/blue-os-studio-m1-2.2.1.dmg"
```

`BLUEOS_STUDIO_VERSION` changes the version segment of the URL; 2.2.1 is what this repo was verified against.

## 7z exits with code 2 — that is fine

7-Zip refuses to recreate some macOS symlinks inside the app bundle and prints `ERROR: Dangerous link path was ignored`. It still extracts every real file, and `blueos-pack` itself is a real directory. The script tolerates the non-zero exit and then checks that `blueos-pack/` actually exists.

If `7z` is missing entirely, the script downloads a static `7zz` build from the [ip7z/7zip](https://github.com/ip7z/7zip) releases into `~/.blueos-toolchain/7zz/`.

## The Linux native-binary problem

The dmg ships macOS native packages only:

```
@esbuild/darwin-arm64
@rollup/rollup-darwin-arm64
```

On Linux, esbuild and rollup fail at first use. The fix is to install matching native packages **at the exact versions** the bundled ones declare and drop them into the same `node_modules`:

```bash
ESBUILD_VER=$(BP=/path/to/node_modules node -p "require(process.env.BP + '/esbuild/package.json').version")  # 0.21.5
ROLLUP_VER=$(BP=/path/to/node_modules node -p "require(process.env.BP + '/rollup/package.json').version")    # 4.63.1

npm i --ignore-scripts --no-audit --no-fund \
  "@esbuild/linux-x64@$ESBUILD_VER" "@rollup/rollup-linux-x64-gnu@$ROLLUP_VER"

cp -r node_modules/@esbuild/linux-x64        "$BP/@esbuild/"
cp -r node_modules/@rollup/rollup-linux-x64-gnu "$BP/@rollup/"
```

`--ignore-scripts` matters: you only want the files, not a post-install that tries to rebuild esbuild from source.

If you need ARM64 Linux, use `@esbuild/linux-arm64` and `@rollup/rollup-linux-arm64-gnu` instead.

## The jax wrapper

`bin/index.js` runs fine as a plain entry point, so the wrapper is one line:

```bash
#!/usr/bin/env bash
exec node "$HOME/.blueos-toolchain/bp/BlueOS Studio Installer/BlueOS Studio.app/Contents/Resources/app/extensions/blueos-debugger/node_modules/blueos-pack/bin/index.js" "$@"
```

Verify it:

```bash
export PATH="$HOME/.blueos-toolchain/bin:$PATH"
jax --help
```

```
Commands:
  build [options]    build the project
  release [options]  release the project
  watch [options]
  init-ndk
  init-native-app
```

Note the verbs: **`build`** produces the debug package (`dist/<device>/debug/<package>.debug.<version>.rpk`) and **`release`** the release one. There is no `jax debug`.

## One trap worth knowing early

`jax build` **can print a compile failure and still exit 0**. If a manifest path is wrong you get

```
[ERROR] 编译失败：请确认manifest.json中配置的文件路径存在：Home/index.ux. code: 4000
```

followed by an `UnhandledPromiseRejectionWarning`, and the shell exit status is still success. That is why `tools/build.sh` greps for `[ERROR]` and checks that a `.rpk` actually appeared instead of trusting the exit code.
