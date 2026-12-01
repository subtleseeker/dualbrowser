#!/bin/bash
# Enable or disable DualBrowser LaunchAgent for auto-start at login

PLIST="$HOME/Library/LaunchAgents/com.subtleseeker.DualBrowser.plist"
APP_PATH="$HOME/Applications/DualBrowser.app/Contents/MacOS/DualBrowser"

if [[ "$1" == "--disable" ]] || [[ "$1" == "disable" ]]; then
    if [ -f "$PLIST" ]; then
        launchctl unload "$PLIST" 2>/dev/null || true
        rm -f "$PLIST"
        echo "==> DualBrowser auto-launch at login has been DISABLED."
    else
        echo "==> Auto-launch was not enabled."
    fi
    exit 0
fi

mkdir -p "$HOME/Library/LaunchAgents"

cat <<EOF > "$PLIST"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.subtleseeker.DualBrowser</string>
    <key>ProgramArguments</key>
    <array>
        <string>$APP_PATH</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
</dict>
</plist>
EOF

launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST" 2>/dev/null || true

echo "==> DualBrowser auto-launch at login has been ENABLED."
echo "    Plist installed to: $PLIST"
