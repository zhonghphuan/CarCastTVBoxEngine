#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: bash Scripts/stage-ios-python.sh <Yingxia build/ApplePython or BeeWare iOS 3.14-b13 archive> <new staging directory>" >&2
    exit 2
fi

archive="$1"
stage="$2"
if [ -d "$archive" ]; then
    for platform in iphoneos iphonesimulator; do
        runtime="$archive/$platform"
        test -f "$runtime/Frameworks/Python.framework/Python"
        test -d "$runtime/python/lib/python3.14/encodings"
        test -f "$runtime/PythonHost/site-packages/requests/__init__.py"
        test -f "$runtime/Frameworks/lxml.etree.framework/lxml.etree"
    done
    mkdir "$stage"
    for platform in iphoneos iphonesimulator; do
        runtime="$archive/$platform"
        destination="$stage/$platform"
        mkdir -p "$destination/PythonHost/site-packages"
        rsync -a "$runtime/Frameworks" "$runtime/python" "$destination/"
        rsync -a "$runtime/PythonHost/site-packages/" "$destination/PythonHost/site-packages/"
    done
    exit 0
fi

printf '%s  %s\n' ce1c68affa1cbd9c5611a0f4a013e412f14a760cf22c6bb58cfb4d893073bd45 "$archive" | shasum -a 256 -c -
workspace="$(mktemp -d "${TMPDIR:-/tmp}/carcast-python-stage.XXXXXX")"
trap '/usr/bin/python3 -c "import shutil, sys; shutil.rmtree(sys.argv[1])" "$workspace"' EXIT
tar -xzf "$archive" -C "$workspace"
sdk="$workspace/Python.xcframework"
output="$workspace/staged"

for platform in iphoneos iphonesimulator; do
    slice="$sdk/ios-arm64"
    if [ "$platform" = iphonesimulator ]; then slice="$sdk/ios-arm64_x86_64-simulator"; fi
    destination="$output/$platform"
    mkdir -p "$destination/Frameworks" "$destination/python/lib"
    rsync -a --exclude Headers "$slice/Python.framework/" "$destination/Frameworks/Python.framework/"
    rsync -a --exclude '__pycache__' --exclude 'test/' --exclude 'ensurepip/' --exclude 'config-*/' \
        "$sdk/lib/" "$destination/python/lib/"
    rsync -a --exclude '_test*' --exclude '*_test*' --exclude 'config-*/' --exclude 'libpython*.dylib' \
        "$slice/lib-arm64/" "$destination/python/lib/"

    while IFS= read -r library; do
        name="$(basename "$library")"
        module="${name%%.*}"
        relative="Frameworks/$module.framework/$module"
        framework="$destination/Frameworks/$module.framework"
        mkdir -p "$framework"
        cp "$sdk/build/iOS-dylib-Info-template.plist" "$framework/Info.plist"
        plutil -replace CFBundleExecutable -string "$module" "$framework/Info.plist"
        plutil -replace CFBundleIdentifier -string "com.drivecast.tvbox.python.${module//_/-}" "$framework/Info.plist"
        plutil -replace MinimumOSVersion -string 18.0 "$framework/Info.plist"
        mv "$library" "$destination/$relative"
        printf '%s\n' "$relative" > "${library%.so}.fwork"
        printf '%s\n' "${library#"$destination/"}" | sed 's/\.so$/.fwork/' > "$destination/$relative.origin"
    done < <(find "$destination/python/lib" -name '*.so' -type f)
done

mkdir "$stage"
rsync -a "$output/" "$stage/"
printf 'Staged CPython for iPhone and the Apple silicon simulator at %s\n' "$stage"
