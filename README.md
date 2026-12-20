# CarCastTVBoxEngine

GPL-3.0 TVBox configuration and runtime boundary for CarCast on Apple platforms.

The subscription parser classifies TVBox sources and resolves their addresses. The optional `CarCastTVBoxJavaScript` product runs supplied CatVod-style ES modules with Yingxia's QuickJS bridge. Callers can supply an HTTPS transport for CatVod requests and module imports. The runtime has no filesystem API. Run the local JavaScript fixtures with `swift test`. The optional `CarCastTVBoxPython` product is for trusted scripts and requires a staged Apple CPython runtime. See [Migration status](MIGRATION_STATUS.md). [Yingxia](https://github.com/jo32/tvbox-silicon)

## License

This component is licensed under GPL-3.0. The complete license text is in [LICENSE](LICENSE). Yingxia source and runtime attribution is recorded in [NOTICE.md](NOTICE.md).
