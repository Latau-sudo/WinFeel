#!/bin/bash
# WinFeel build script. Needs only Xcode Command Line Tools (no Xcode project).
#   ./build.sh             run engine tests, build universal build/WinFeel.app
#   ./build.sh test        run engine tests only
#   ./build.sh dist        build + dist/WinFeel-1.0.0.zip + dist/WinFeel-1.0.0.dmg
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-app}"
APP_NAME="WinFeel"
VERSION="1.0.0"
APP="build/${APP_NAME}.app"
SDK="$(xcrun --show-sdk-path)"
SWIFT_FLAGS=(-swift-version 5 -O -whole-module-optimization -parse-as-library -sdk "${SDK}")
FRAMEWORKS=(-framework AppKit -framework SwiftUI -framework Combine -framework IOKit
            -framework ServiceManagement -framework CoreGraphics -framework QuartzCore)

mkdir -p build

run_tests() {
    echo "==> Building engine tests"
    swiftc -swift-version 5 -O -parse-as-library -sdk "${SDK}" \
        -target "$(uname -m)-apple-macos14.0" \
        Sources/Models.swift Sources/WindowsModel.swift Sources/WheelModel.swift \
        Tests/EngineTests.swift -o build/EngineTests
    echo "==> Running engine tests"
    ./build/EngineTests
}

if [[ "${MODE}" == "test" ]]; then
    run_tests
    exit 0
fi

run_tests

if [[ ! -f Resources/AppIcon.icns ]]; then
    echo "==> Generating app icon"
    swift scripts/make_icon.swift build/AppIcon.iconset
    iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
fi

echo "==> Compiling WinFeel (arm64 + x86_64)"
for ARCH in arm64 x86_64; do
    mkdir -p "build/${ARCH}"
    echo "    $ARCH"
    swiftc "${SWIFT_FLAGS[@]}" -target "${ARCH}-apple-macos14.0" \
        "${FRAMEWORKS[@]}" Sources/*.swift -o "build/${ARCH}/${APP_NAME}"
done

echo "==> Assembling ${APP}"
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
lipo -create "build/arm64/${APP_NAME}" "build/x86_64/${APP_NAME}" \
    -output "${APP}/Contents/MacOS/${APP_NAME}"
cp Resources/Info.plist "${APP}/Contents/Info.plist"
cp Resources/AppIcon.icns "${APP}/Contents/Resources/AppIcon.icns"
for DOC in README.md LICENSE THIRD_PARTY_NOTICES.md; do
    if [[ -f "${DOC}" ]]; then cp "${DOC}" "${APP}/Contents/Resources/${DOC}"; fi
done
printf 'APPL????' > "${APP}/Contents/PkgInfo"
chmod +x "${APP}/Contents/MacOS/${APP_NAME}"

echo "==> Signing (ad-hoc)"
codesign --force --deep --sign - --timestamp=none "${APP}"
codesign --verify --deep --strict --verbose=2 "${APP}"
lipo -archs "${APP}/Contents/MacOS/${APP_NAME}"

if [[ "${MODE}" == "dist" ]]; then
    echo "==> Packaging dist/"
    mkdir -p dist
    rm -rf "dist/${APP_NAME}.app" "dist/WinFeel-${VERSION}.zip" "dist/WinFeel-${VERSION}.dmg"
    cp -R "${APP}" "dist/${APP_NAME}.app"
    ditto -c -k --sequesterRsrc --keepParent "dist/${APP_NAME}.app" "dist/WinFeel-${VERSION}.zip"

    rm -rf build/dmg
    mkdir -p build/dmg
    cp -R "dist/${APP_NAME}.app" "build/dmg/${APP_NAME}.app"
    ln -s /Applications build/dmg/Applications
    hdiutil create -volname "${APP_NAME} ${VERSION}" -srcfolder build/dmg \
        -ov -format UDZO "dist/WinFeel-${VERSION}.dmg" >/dev/null
    rm -rf build/dmg
    echo "==> Deliverables"
    ls -lh "dist/${APP_NAME}.app/Contents/MacOS/${APP_NAME}" "dist/WinFeel-${VERSION}.zip" "dist/WinFeel-${VERSION}.dmg"
fi

echo "Done: ${APP}"
