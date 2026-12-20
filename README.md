# CarCastTVBoxEngine

GPL-3.0 TVBox configuration and runtime boundary for CarCast on Apple platforms.

The subscription parser classifies TVBox sources and resolves their addresses. The optional `CarCastTVBoxJavaScript` product runs supplied CatVod-style ES modules with Yingxia's QuickJS bridge. Its module loader serves the supplied script and its host has no filesystem or network access. The standalone JavaScript product is exercised by local fixtures with `swift test`. [Yingxia](https://github.com/jo32/tvbox-silicon)

## License

This component is licensed under GPL-3.0. The complete license text is in [LICENSE](LICENSE). Yingxia source and runtime attribution is recorded in [NOTICE.md](NOTICE.md).
