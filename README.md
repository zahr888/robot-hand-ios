# robot-hand-ios

A small iPhone shell app, "Robot Hand". It runs ARKit world tracking and shows a web page from your local network full screen, handing the page the phone's camera pose.

- Screen 1: a dark test room (floor grid, a 2 m square at the start point, a few cubes) drawn from the ARKit camera pose, with a readout of tracking state, position, distance from start, frame rate and a Mark button. Walk around with it to judge how stable and how true to scale ARKit is. Tape-measure two marks to check the scale.
- Screen 2: type an address (for example `http://192.168.1.20:5173/`) and press Open. A full-screen web view loads it while ARKit keeps running. Self-signed https certificates are accepted for private addresses only (10/8, 172.16/12, 192.168/16, `.local`).

## What the page gets

A script injected at document start sets `window.__arkitShell = {version}`. On every ARKit frame the app sets

```js
window.__arkit = { t, wallMs, p: [x, y, z], q: [x, y, z, w], state, reason, fps }
window.dispatchEvent(new CustomEvent('arkitpose'))
```

- `p` is in metres, world y up, gravity aligned; the start point is the origin and the start heading looks down -z.
- `q` is the camera as a three.js-style camera: it looks down -z with y up on the screen, in whatever orientation the phone is held (the display-oriented ARKit camera, not the raw sensor frame).
- `t` is ARKit's frame timestamp in seconds (device uptime); `wallMs` is the same instant on the `Date.now()` clock.
- `state` is `normal`, `limited` or `notAvailable`; `reason` is `initializing`, `excessiveMotion`, `insufficientFeatures`, `relocalizing` or empty.
- Calls are dropped, never queued, when the page is still busy with the previous one.

Camera pictures are not sent to the page yet; `Sources/CameraFrameUploader.swift` is the stub for that.

## How the build works

No Mac is needed. `.github/workflows/build.yml` runs on a GitHub macOS runner: it generates the Xcode project from `project.yml` with XcodeGen, builds the Release configuration for iOS with code signing switched off, zips `RobotHand.app` into `RobotHand-unsigned.ipa`, uploads it as a workflow artifact and attaches it to a GitHub Release tagged `build-<run number>`. The latest file is always at

`https://github.com/<owner>/robot-hand-ios/releases/latest/download/RobotHand-unsigned.ipa`

## Install on an iPhone from Windows

1. Install iTunes and iCloud from apple.com (the web versions, not the Microsoft Store ones), then [Sideloadly](https://sideloadly.io).
2. Download `RobotHand-unsigned.ipa` from the Releases page.
3. Connect the iPhone by USB and tap Trust on it.
4. Drag the IPA into Sideloadly, enter your own Apple ID, and press Start. Sideloadly signs the app with your free account.
5. On the iPhone turn on Settings > Privacy & Security > Developer Mode (it restarts the phone).
6. Open Settings > General > VPN & Device Management, tap your Apple ID under Developer App, and choose Trust.

A free Apple ID signs an app for 7 days. After that the app stops opening; sign it again with Sideloadly (the data is kept). At most 3 apps can be installed this way at once.

## Notes

- The first time the app reaches an address on your network, iOS asks for Local Network access. The first load often fails while that prompt is up: allow it, then press Retry.
- The page is served over plain http or self-signed https. A web view only offers `getUserMedia` on a secure context, and ARKit owns the camera while the app runs, so the page does not get its own camera.
- The floor grid is a guess (1.3 m under the start point). ARKit runs without plane detection here, so a floor that looks off is not a tracking error.

## Licence

MIT, see `LICENSE`.
