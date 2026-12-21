# CarCastTVBoxEngine

GPL-3.0 TVBox configuration and runtime boundary for CarCast on Apple platforms.

The subscription parser classifies TVBox sources and resolves their addresses. The optional `CarCastTVBoxJavaScript` product runs supplied CatVod-style ES modules with Yingxia's QuickJS bridge. Callers can supply an HTTPS transport for CatVod requests and module imports. The runtime has no filesystem API. Run the local JavaScript fixtures with `swift test`. The optional `CarCastTVBoxPython` product is for trusted scripts and requires a staged Apple CPython runtime. See [Migration status](MIGRATION_STATUS.md). [Yingxia](https://github.com/jo32/tvbox-silicon)

## License

This component is licensed under GPL-3.0. The complete license text is in [LICENSE](LICENSE). Yingxia source and runtime attribution is recorded in [NOTICE.md](NOTICE.md).

## Apple Python dependencies

Run `Scripts/build-apple-python.sh ios` and `Scripts/build-apple-python.sh ios-simulator` in the pinned Yingxia checkout with a Python 3.14 host. From this package, run `bash Scripts/stage-ios-python.sh <Yingxia checkout>/build/ApplePython <new staging directory>`. DriveCast expects the staging directory at `.drivecast-private/tvbox-python`. This includes the requests client, XML/HTML parsers and their native iOS frameworks. The BeeWare archive input remains available for standard-library-only builds.

## Optional Apple JVM

Build JavaHost and package the Apple runtime in the pinned Yingxia checkout listed in the notices. Run its `Scripts/build-java-host.sh` followed by `Scripts/package-apple-runtime.sh ios-simulator` or `Scripts/package-apple-runtime.sh ios`. From the app checkout, run this package’s `Scripts/stage-ios-jvm.sh <Yingxia checkout> <ios-simulator or ios> .drivecast-private/tvbox-java`. DriveCast uses the staged static library and copies the Java runtime data into its app bundle.

`Scripts/build-dex-fixture.sh` compiles the app-owned CatVod source under `Tests/AppleJVM` with the Android SDK’s `d8`. The fixture exercises DEX loading without a third-party subscription or account.
