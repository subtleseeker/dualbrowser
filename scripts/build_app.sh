#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

echo "==> Building DualBrowser (Release)..."
swift build -c release

APP_NAME="DualBrowser.app"
BUILD_DIR="$DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "==> Packaging $APP_NAME..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"

# Copy binary
cp "$DIR/.build/release/DualBrowser" "$MACOS/DualBrowser"
chmod +x "$MACOS/DualBrowser"

# Copy Info.plist & PkgInfo
cp "$DIR/Resources/Info.plist" "$CONTENTS/Info.plist"
echo -n "APPL????" > "$CONTENTS/PkgInfo"

# Ad-hoc sign
echo "==> Signing application..."
codesign --force --deep --sign - "$APP_BUNDLE"

# Register with macOS LaunchServices
echo "==> Registering with LaunchServices..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE"

echo "==> Build successful: $APP_BUNDLE"

if [[ "$1" == "--install" ]] || [[ "$2" == "--install" ]]; then
    TARGET_DIR="$HOME/Applications"
    mkdir -p "$TARGET_DIR"
    echo "==> Installing to $TARGET_DIR/$APP_NAME..."
    # If already running, quit it first
    pkill -x "DualBrowser" 2>/dev/null || true
    sleep 0.5
    rm -rf "$TARGET_DIR/$APP_NAME"
    cp -R "$APP_BUNDLE" "$TARGET_DIR/$APP_NAME"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$TARGET_DIR/$APP_NAME"
    echo "==> Successfully installed to $TARGET_DIR/$APP_NAME"

    if [[ "$1" == "--start" ]] || [[ "$2" == "--start" ]]; then
        echo "==> Starting DualBrowser..."
        open "$TARGET_DIR/$APP_NAME"
    fi
elif [[ "$1" == "--start" ]] || [[ "$2" == "--start" ]]; then
    echo "==> Starting DualBrowser..."
    open "$APP_BUNDLE"
fi
