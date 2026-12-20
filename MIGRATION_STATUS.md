# Migration status

The first migrated layer is complete.

- `TVBoxSubscriptionParser` accepts standard TVBox `sites`, `spider`, `lives`, relative addresses, `csp_*` entries and duplicate plugin identifiers with distinct source names.
- `TVBoxRuntimeKind` classifies CMS XML, CMS JSON, T4, JavaScript, Python and JAR sources.
- CarCast imports this package through `ThirdParty/CarCastTVBoxEngine` and uses it for standard TVBox configuration imports.
- `swift test` passes for the package, and CarCast's `TVBoxConfigTests` pass with the package linked.

The `CarCastTVBoxJavaScript` product runs supplied ES modules through Yingxia's QuickJS bridge. It handles CatVod factory exports, home recommendations, search, details and direct playback resolution. The DriveCast development branch calls the engine from its TVBox catalog and playback paths. An iOS Simulator test imported a fixture, searched it and played its local video through the regular player.

The JavaScript host supports HTTPS ES module imports and CatVod request options for text responses, JSON and form bodies, and base64 responses through a caller-supplied transport. The host limits runtime, request count and response bytes. The app uses an ephemeral session and limits request redirects to the same HTTPS origin.

The Apple Python smoke test links BeeWare's pinned CPython framework and invokes a test spider on an Apple silicon iOS Simulator. Run `bash Scripts/smoke-ios-python.sh <archive> <simulator UDID>` with the upstream-pinned iOS archive. [BeeWare 3.14-b13 iOS archive](https://github.com/beeware/Python-Apple-support/releases/tag/3.14-b13)

`CarCastTVBoxPython` exposes CatVod home, search, detail and direct playback calls for approved Python revisions. Stage the Python framework and standard library with `bash Scripts/stage-ios-python.sh <archive> <new staging directory>`. Python scripts run with the application's permissions, so the app approves the script contents before dispatching them. App-specific Python dependencies remain open.

For JAR sources, the subscription parser retains the declared per-site archive or the shared `spider` archive. It also retains an archive supplied as the source API. The iOS JVM smoke test loads an app-owned plain Java JAR and calls its home, search, detail and playback-address functions using Yingxia's OpenJDK Zero build. After building the simulator runtime in the pinned Yingxia checkout, run `bash Scripts/smoke-ios-jvm.sh <Yingxia checkout> <simulator UDID>`. The optional `CarCastTVBoxJar` product invokes Yingxia’s Android DEX host through a statically linked OpenJDK Zero runtime. DriveCast downloaded and approved an app-owned DEX fixture, browsed and searched it, loaded a single title on demand, and played its local HLS stream in the native player on an iOS Simulator. The same simulator build reimported the live Xiyun configuration and found an archive for all 118 JAR sources. Playback of third-party JAR sources and execution on a physical iPhone remain unverified.
