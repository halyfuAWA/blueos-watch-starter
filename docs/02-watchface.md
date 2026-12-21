# 02 · Watch face

A watch face is a BlueOS package whose manifest routes to `watchfaces` instead of pages. `templates/watchface-round/` is a working example: time, date, step count, battery, and a separate always-on-display layout.

## Layout on disk

```
watchface-round/
├── package.json                     # just {name, version, private}
└── src/
    ├── app.ux                       # the face package's app shell (onCreate/onDestroy)
    ├── manifest.json
    ├── assets/preview.png           # store icon
    └── watch900000101/              # directory name MUST be watch<id>
        ├── index.ux                 # the face itself
        └── assets/preview.png       # shown in the watch-face picker
```

`package.json` is minimal on purpose — the packaging tool reads `src/manifest.json`:

```json
{ "name": "blueos-watchface-starter", "version": "1.0.0", "private": true }
```

## The manifest is the part that goes wrong

The rule that cost the most time:

> **A watch face manifest contains `router.watchfaces` and nothing else under `router`.**

If you also add `router.entry` and `router.pages` (which is what every quick-app example does), the package is compiled and installed as an *application*. The watch then never lists it in the watch-face picker — all you see is one instant preview right after install, then nothing.

Working shape (`templates/watchface-round/src/manifest.json`):

```json
{
  "appCategory": ["other"],
  "config": { "debug": true, "designWidth": 466 },
  "deviceTypeList": ["watch-round"],
  "features": [
    { "name": "system.watchface" },
    { "name": "system.timer" },
    { "name": "system.event" },
    { "name": "system.screen" },
    { "name": "system.battery" },
    { "name": "system.storage" },
    { "name": "blueos.health.health" }
  ],
  "icon": "/assets/preview.png",
  "minPlatformVersion": 1070,
  "name": "Starter",
  "package": "com.example.starter.watchface",
  "permissions": [{ "name": "watch.permission.READ_HEALTH_DATA" }],
  "router": {
    "watchfaces": {
      "watch900000101": {
        "component": "index",
        "id": 900000101,
        "name": "Starter",
        "features": [ "...same list as above..." ],
        "params": {
          "aodHz": 1,
          "hpw": 0,
          "powerLevel": "1",
          "previewImage": ["assets/preview.png"]
        },
        "previewImage": ["assets/preview.png"]
      }
    }
  },
  "versionCode": 1,
  "versionName": "1.0.0"
}
```

Notes:

- `params.previewImage` is **relative to the face directory** (`watch900000101/`), while the top-level `icon` is rooted at `src/` — so the same picture is normally stored twice.
- Face ids live in the `900000xxx` range.
- `deviceTypeList` for a round 466 watch is `["watch-round"]`. Square watches use `["watch-square"]` with `designWidth: 432`; a square-face manifest from an older firmware may legitimately use `router.entry` + `router.pages` — do not mix the two styles.
- `blueos.health.health` in the source manifest is normalised to `service.health` by the packer; that is expected (see [04-apis](04-apis.md)).

## Lifecycle

The face component gets `onInit / onReady / onShow / onHide / onDestroy` plus screen events. A minimal, working tick + AOD skeleton:

```js
import event from '@system.event'
import battery from '@system.battery'

export default {
  data: { screenStatus: 'on', hh: '00', mm: '00', batteryText: '--', _subs: [] },

  onInit() {
    this.refreshTime()
    this.refreshBattery()
    this.sub('usual.event.TIME_TICK', () => this.refreshTime())
    this.sub('usual.event.BATTERY_CHANGED', () => this.refreshBattery())
    this.sub('usual.event.SCREEN_AOD', () => { this.screenStatus = 'aod' })
    this.sub('usual.event.SCREEN_ON', () => { this.screenStatus = 'on'; this.refreshAll() })
  },
  onShow() { this.refreshAll() },
  onDestroy() {
    try { (this._subs || []).forEach((id) => event.unsubscribe({ id })) } catch (e) {}
  },

  sub(name, cb) {
    try {
      var id = event.subscribe({ eventName: name, callback: cb })
      if (typeof id === 'number') this._subs.push(id)
    } catch (e) {}
  },
  // refreshTime / refreshBattery / refreshAll as in the template
}
```

Events seen working: `usual.event.TIME_TICK`, `DATE_CHANGED`, `TIME_FORMAT`, `SCREEN_AOD`, `SCREEN_ON`, `SCREEN_OFF`, `BATTERY_CHANGED`. Always wrap `subscribe` in try/catch — a missing feature declaration throws instead of returning null.

For a seconds hand, a `setTimeout` chain re-armed against `Date.getMilliseconds()` gives a steadier tick than firing on `TIME_TICK` alone. Stop the chain in `onHide` and when the screen goes AOD; a face that keeps ticking with the screen off drains the battery.

## Two layouts, one package: normal + AOD

BlueOS gives you the screen state as an event, so the usual pattern is two sibling `stack`s with `show="..."`:

```html
<stack class="wrap">
  <stack class="face" show="{{screenStatus !== 'aod'}}">
    <text class="time">{{hh}}:{{mm}}</text>
    <text class="date">{{month}}月{{day}}日 {{weekday}}</text>
    <text class="info">{{stepsText}} 步 · {{batteryText}} 电量</text>
  </stack>
  <stack class="face" show="{{screenStatus === 'aod'}}">
    <text class="aod-time">{{hh}}:{{mm}}</text>
  </stack>
</stack>
```

## Round-screen geometry (466×466)

The screen is a circle inscribed in a 466×466 design box, so the square corners are not yours:

- keep total content height within **~340 px**
- keep card widths **≤ 330 px**
- at `y = 40` only ~262 px is usable; at `y = 400`, ~324 px
- a rectangular face layout copied from a 432×514 square watch gets its bottom row cut by the lower arc

The template's numbers, for reference: time `66px` at `top: 150`, date `20px` at `top: 240`, info line `18px` at `top: 282`, all inside a 300 px wide centred column.

## Do not blink the colon

Rendering `{{hh}}{{blink ? ':' : ' '}}{{mm}}` produces screenshots and glances that read `17 14` — it looks broken, not lively. Write `{{hh}}:{{mm}}` and leave it.

## Preview before you package

Iterating on a watch face through the watch is slow. Open `preview/watch-466.html` in any browser — it is the 466×466 template with a circular mask, so layout problems (text clipping the arc, content drifting below the safe area) are visible before you build.

## What you cannot do from a watch face

- No arbitrary background process, no long-running work: the face is drawn on demand and killed when the screen goes off.
- Network fetches work from a face (the sandbox allows `fetch`), but only over the phone's Bluetooth bridge — see [04-apis](04-apis.md) for the reachability limits.
