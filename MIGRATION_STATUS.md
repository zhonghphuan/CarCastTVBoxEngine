# Migration status

The first migrated layer is complete.

- `TVBoxSubscriptionParser` accepts standard TVBox `sites`, `spider`, `lives`, relative addresses, `csp_*` entries and duplicate plugin identifiers with distinct source names.
- `TVBoxRuntimeKind` classifies CMS XML, CMS JSON, T4, JavaScript, Python and JAR sources.
- CarCast imports this package through `ThirdParty/CarCastTVBoxEngine` and uses it for standard TVBox configuration imports.
- `swift test` passes for the package, and CarCast's `TVBoxConfigTests` pass with the package linked.

The on-device JavaScript, Python and JAR hosts are the next migration layer. They are kept behind this package boundary so the GPL runtime can remain independently auditable and published.
