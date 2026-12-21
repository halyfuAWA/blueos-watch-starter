# 05 · Sideloading an .rpk

There is no public app store for third-party BlueOS faces, so the file goes onto the watch from your phone.

## OrbitV (蓝河助手)

1. Install **OrbitV / 蓝河助手** on the phone that is paired with the watch.
2. Open **本地安装** (local install).
3. Pick the `.rpk` you built and send it to the watch.
4. Watch face: long-press the current face → the face picker → your new face should be listed.
5. Quick app: it appears in the watch's app list.

## Two things that look like bugs and are not

**The screen goes black right after installing a face.** That is the system applying / re-launching the face. Give it a moment and open the face picker — do not reinstall or roll back.

**OrbitV's 扩展程序 page is not for this.** That page installs OrbitV extension packages (`OrbitPkg`, which need an `orbitv.json` at the archive root). Dropping a watch `.rpk` there fails with:

```
扩展程序包根目录缺少 orbitv.json
```

Use 本地安装, not 扩展程序.

## Why you cannot just `adb push`

- the watch has no adb
- Bluetooth from a desktop Linux box usually has no usable adapter configured
- OrbitV talks to the watch over its own phone-side channel

In practice the phone is the only installer. Build in CI or on a laptop, send the `.rpk` to the phone (Telegram to yourself is fine), install from OrbitV.

## Verifying what you built

Before sideloading, check the package actually contains what you think:

```bash
python3 - <<'PY'
import zipfile, json
z = zipfile.ZipFile('templates/watchface-round/dist/watch-round/debug/com.example.starter.watchface.debug.1.0.0.rpk')
print(z.namelist())
print(json.dumps(json.loads(z.read('manifest.json'))['router'], ensure_ascii=False, indent=1)[:800])
PY
```

A face package normally contains `manifest.json`, `preview.vug`, `<package>.vru`, `META-INF/CERT`, `META-INF/build.txt`.

`preview.vug` is the snapshot the watch-face picker shows. If your face has a blank or wrong preview, the picker looks broken even though the face itself is fine — regenerate the preview image and rebuild.
