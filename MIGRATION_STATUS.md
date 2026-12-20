# Migration status

The first migrated layer is complete.

- `TVBoxSubscriptionParser` accepts standard TVBox `sites`, `spider`, `lives`, relative addresses, `csp_*` entries and duplicate plugin identifiers with distinct source names.
- `TVBoxRuntimeKind` classifies CMS XML, CMS JSON, T4, JavaScript, Python and JAR sources.
- CarCast imports this package through `ThirdParty/CarCastTVBoxEngine` and uses it for standard TVBox configuration imports.
- `swift test` passes for the package, and CarCast's `TVBoxConfigTests` pass with the package linked.

The `CarCastTVBoxJavaScript` product runs supplied ES modules through Yingxia's QuickJS bridge. It handles CatVod factory exports, home recommendations, search, details and direct playback resolution. The DriveCast development branch calls the engine from its TVBox catalog and playback paths. An iOS Simulator test imported a fixture, searched it and played its local video through the regular player.

Catalog scripts that call CatVod's network host or import external modules still require those host APIs.

The Apple Python smoke test links BeeWare's pinned CPython framework and invokes a test spider on an Apple silicon iOS Simulator. Run `bash Scripts/smoke-ios-python.sh <archive> <simulator UDID>` with the upstream-pinned [BeeWare 3.14-b13 iOS archive](https://github.com/beeware/Python-Apple-support/releases/tag/3.14-b13). The Python and JAR runtime integrations remain open.
