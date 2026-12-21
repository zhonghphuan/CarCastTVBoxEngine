#!/bin/bash
set -euo pipefail

runtime="$1/${PLATFORM_NAME}"
app="${TARGET_BUILD_DIR}/${WRAPPER_NAME}"
if [ ! -d "$runtime" ]; then
    echo "TVBox Python runtime is not staged for ${PLATFORM_NAME}."
    exit 0
fi

mkdir -p "$app/python" "$app/Frameworks"
rsync -a --delete "$runtime/python/" "$app/python/"
if [ -d "$runtime/PythonHost/site-packages" ]; then
    mkdir -p "$app/PythonHost"
    rsync -a --delete "$runtime/PythonHost/" "$app/PythonHost/"
fi
shopt -s nullglob
for framework in "$runtime/Frameworks/"*.framework; do
    target="$app/Frameworks/$(basename "$framework")"
    mkdir -p "$target"
    rsync -a --delete "$framework/" "$target/"
    if [ "${CODE_SIGNING_ALLOWED:-YES}" != NO ]; then
        codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" --timestamp=none "$target"
    fi
done
