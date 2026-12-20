# Migration status

The first migrated layer is complete.

- `TVBoxSubscriptionParser` accepts standard TVBox `sites`, `spider`, `lives`, relative addresses, `csp_*` entries and duplicate plugin identifiers with distinct source names.
- `TVBoxRuntimeKind` classifies CMS XML, CMS JSON, T4, JavaScript, Python and JAR sources.
- CarCast imports this package through `ThirdParty/CarCastTVBoxEngine` and uses it for standard TVBox configuration imports.
- `swift test` passes for the package, and CarCast's `TVBoxConfigTests` pass with the package linked.

The standalone `CarCastTVBoxJavaScript` product exercises Yingxia's QuickJS bridge using supplied ES modules. It supports CatVod-style home, search, detail and playback calls in memory. DriveCast currently pins the subscription parser and still needs the TVBox script host APIs, the Python and JAR hosts, and end-to-end playback verification.
