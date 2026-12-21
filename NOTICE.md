# Notices

This package is derived from the TVBox compatibility work in [Yingxia](https://github.com/jo32/tvbox-silicon), commit `242ba05`.

Yingxia is Copyright (C) 2026 jo32 and Yingxia contributors and is licensed under GPL-3.0-only.

The files in `Vendor/QuickJS` match Yingxia commit [242ba05](https://github.com/jo32/tvbox-silicon/tree/242ba051e509c4fa51d5cb2a2d03df90e90460bf/Vendor/QuickJS). That directory contains the QuickJS-ng engine under the MIT license and Yingxia's C bridge under GPL-3.0-only. The engine license and upstream modifications are documented in [LICENSE](Vendor/QuickJS/LICENSE) and [UPSTREAM.md](Vendor/QuickJS/UPSTREAM.md).

`Sources/CarCastTVBoxPythonBridge/TVBoxPythonBridge.c` adapts Yingxia's GPL-3.0-only Apple CPython bridge. The Python framework and standard library are staged from BeeWare's verified iOS support archive. The staged Python library includes its own `LICENSE.txt`. [Yingxia ApplePython.c](https://github.com/jo32/tvbox-silicon/blob/242ba051e509c4fa51d5cb2a2d03df90e90460bf/Runtime/AppleRuntime/Native/ApplePython.c)

The optional Apple Java runtime uses Yingxia’s JavaHost, Apple JNI bindings and OpenJDK Zero builds. Staged runtime resources carry the upstream component notices in `TVBoxJavaLicenses`. [Yingxia Apple runtime source](https://github.com/jo32/tvbox-silicon/tree/242ba051e509c4fa51d5cb2a2d03df90e90460bf/Runtime/AppleRuntime)

The full Apple Python build stages the dependencies produced by [Yingxia's Python build](https://github.com/jo32/tvbox-silicon/blob/242ba051e509c4fa51d5cb2a2d03df90e90460bf/Scripts/build-apple-python.sh). Third-party Python distributions and their accompanying license files are in `PythonHost/site-packages` in the app bundle.
