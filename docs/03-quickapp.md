# 03 · Quick app

A quick app (快应用) is the other package type: an interactive app instead of a always-on face. `templates/app-hello/` is the minimum that builds.

## Layout on disk

```
app-hello/
├── package.json
└── src/
    ├── app.ux                       # app shell
    ├── manifest.json
    ├── assets/preview.png
    └── pages/
        └── Home/
            └── index.ux             # the page
```

## Manifest

```json
{
  "appCategory": ["other"],
  "config": { "debug": true, "designWidth": 466 },
  "deviceTypeList": ["watch-round"],
  "features": [
    { "name": "system.router" },
    { "name": "system.prompt" },
    { "name": "system.vibrator" }
  ],
  "icon": "/assets/preview.png",
  "minPlatformVersion": 1070,
  "name": "Hello",
  "package": "com.example.starter.hello",
  "router": {
    "entry": "pages/Home",
    "pages": {
      "pages/Home": { "component": "index" }
    }
  },
  "versionCode": 1,
  "versionName": "1.0.0"
}
```

## The page path trap

`router.pages` keys are **paths relative to `src/`**, not bare page names. Getting this wrong fails the build with:

```
[ERROR] 编译失败：请确认manifest.json中配置的文件路径存在：Home/index.ux. code: 4000
```

If your page lives at `src/pages/Home/index.ux`, the key is `"pages/Home"` — not `"Home"`. `router.entry` is the key of the first page, so `"entry": "pages/Home"`.

This is the mistake most first attempts make, because quick-app examples elsewhere (and older square-watch projects) show pages at `src/Home/index.ux`.

## A page

```html
<template>
  <stack class="wrap">
    <text class="title">Hello BlueOS</text>
  </stack>
</template>

<style>
  .wrap { width: 466px; height: 466px; background-color: #101018;
          flex-direction: column; justify-content: center; align-items: center; }
  .title { color: #ffffff; font-size: 34px; text-align: center; }
</style>

<script>
import prompt from '@system.prompt'
import vibrator from '@system.vibrator'

export default {
  onClick() {
    try { vibrator.vibrate({ mode: 'short' }) } catch (e) {}
    try { prompt.showToast({ message: '咔嚓', duration: 1500 }) } catch (e) {}
  }
}
</script>
```

`flex-direction: column` is explicit because the watch runtime defaults differ from what you would guess from web CSS.

## Layout rules

Same round-screen geometry as a watch face: the 466×466 box is a circle, keep content inside ~340 px of height. A quick app is allowed to scroll, but on a 466 px circle a scrolling list is almost never the right answer — prefer two short pages.

## Build

```bash
tools/build.sh app-hello
# templates/app-hello/dist/watch-round/debug/com.example.starter.hello.debug.1.0.0.rpk
```

Sideload the same way as a face ([05-sideload](05-sideload.md)) — OrbitV installs the `.rpk` and the watch puts it in the app list rather than the face list.
