# 04 · APIs — health, battery, events, network

What actually works on a round 466 watch (iQOO Watch 5, BlueOS 2.x), with the quirks.

## Health / step count

```js
import health from '@blueos.health.health'
```

and in the manifest, both the feature and the permission:

```json
"features": [{ "name": "blueos.health.health" }],
"permissions": [{ "name": "watch.permission.READ_HEALTH_DATA" }]
```

**Import from `@blueos.health.health`, not `@service.health`.** The `@service.health` form found in older square-watch samples silently returns nothing on Watch 5 — the step field just renders `--`.

> Note: after building, the manifest inside the `.rpk` will show `service.health` even though you wrote `blueos.health.health` — the packer normalises it. That is the feature list, not the import path; the import path is what matters at runtime.

Today's totals:

```js
health.getTodayStatistic({
  dataType: health.DATA_TYPES.STEP_COUNT,
  statisticType: health.STATISTIC_TYPES.SUM,
  success: function (d) { this.steps = d.value },
  fail: function () {}
})
```

`DATA_TYPES` includes `HEART_RATE`, `SPO2`, `STRESS`, `STANDING`, `INTENSITY_SPORT`, `STEP_COUNT`, `DISTANCE`, `CALORIES`. Use `STATISTIC_TYPES.SUM` for counts and `MAX` for values like stress or heart rate.

Most recent samples:

```js
health.getRecentSamples({ dataTypes: [health.DATA_TYPES.HEART_RATE] })
```

Wrap the whole call in `try/catch`: on a firmware without the module the import resolves to `undefined` rather than throwing at import time.

## Battery

```js
import battery from '@system.battery'
const level = battery.getStatusSync().level   // 0..1
```

Multiply by 100 for display. `BATTERY_CHANGED` is also available as an event if you prefer push over polling.

## Events

```js
import event from '@system.event'

const id = event.subscribe({ eventName: 'usual.event.TIME_TICK', callback: () => {} })
event.unsubscribe({ id })
```

Event names seen working on the watch:

| event | when |
|---|---|
| `usual.event.TIME_TICK` | minute boundary |
| `usual.event.DATE_CHANGED` | midnight |
| `usual.event.TIME_FORMAT` | 12/24h setting changed |
| `usual.event.SCREEN_AOD` | entering always-on |
| `usual.event.SCREEN_ON` / `SCREEN_OFF` | display state |
| `usual.event.BATTERY_CHANGED` | battery level |

Unsubscribe in `onDestroy` — a face that leaves subscriptions behind keeps getting callbacks.

## Network

```js
import netFetch from '@blueos.network.fetch'
```

```json
"features": [{ "name": "blueos.network.fetch" }]
```

The response object has `res.status` and `res.data`; `res.data` is sometimes a string and sometimes an already-parsed object, so parse defensively:

```js
const payload = (typeof res.data === 'string') ? JSON.parse(res.data) : res.data
```

### Reachability — read this before designing a backend

The watch reaches the network **through the phone's Bluetooth bridge**. On the watch I tested:

- public internet is **not** reachable — requests to `baidu.com` / `github.com` fail with `generic error`
- the watch cannot join a Tailscale/overlay network
- it **can** reach hosts on the LAN the phone is currently connected to (a plain HTTP GET to a LAN address returns 200, roughly 1 s)

So a watch-side network feature is only useful against a service on the phone's local network. If you need cloud data, the phone-side companion has to proxy it; the watch cannot fetch it directly.

## Storage

```js
import storage from '@system.storage'
const v = storage.getSync({ key: 'settings.TIME_FORMAT', global: true })
```

`global: true` reads the system settings store — that is where the 24-hour preference lives (`1` = 24h). If the call throws, default to 24h and move on.
