#!/bin/bash
# Reel Corner - build, install, start, and set up the function keys.
#   ./install.sh               install and start it now
#   ./install.sh --autostart   also start it at every login
# Safe to re-run: it merges with whatever key remapping you already have.
set -euo pipefail
cd "$(dirname "$0")"

AUTOSTART=0
for arg in "$@"; do
  case "$arg" in
    --autostart) AUTOSTART=1 ;;
    -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $arg (the only one is --autostart)" >&2; exit 1 ;;
  esac
done

APP_ID="com.reelcorner.app"
APP_DIR="/Applications/Reel Corner.app"
AGENT="$HOME/Library/LaunchAgents/$APP_ID.plist"
SUPPORT="$HOME/Library/Application Support/ReelCorner"

echo "==> Building"
./build.sh >/dev/null

echo "==> Stopping the running copy"
launchctl bootout "gui/$(id -u)/$APP_ID" 2>/dev/null || true
pkill -f "Reel Corner.app/Contents/MacOS/ReelCorner" 2>/dev/null || true

echo "==> Installing to $APP_DIR"
rm -rf "$APP_DIR"
cp -R "Reel Corner.app" "$APP_DIR"

echo "==> Function keys"
# fkeys.py writes its own login item there, autostart or not, and expects the folder.
mkdir -p "$HOME/Library/LaunchAgents"
python3 fkeys.py install || echo "    (skipped - see the message above)"

sleep 1
if [ "$AUTOSTART" = 1 ]; then
  echo "==> Autostart at login"
  cat > "$AGENT" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$APP_ID</string>
  <key>ProgramArguments</key>
  <array><string>$APP_DIR/Contents/MacOS/ReelCorner</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><false/>
  <!-- Without this, launchd starts the app as a throttled job ("light resource limits,
       throttling its CPU usage and I/O bandwidth"): it ran at priority 20, its WebKit
       page and GPU processes at 4, and reels froze for 10-75s. Interactive = an app. -->
  <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
PLIST
  launchctl bootstrap "gui/$(id -u)" "$AGENT"
else
  # Older versions of this script always added a login item. Re-installing without
  # --autostart takes it away, so the app only starts at login when you asked for it.
  if [ -f "$AGENT" ]; then
    rm -f "$AGENT"
    echo "==> Removed the login item an earlier install added (use --autostart to keep it)"
  fi
  open "$APP_DIR"
fi

echo
echo "Reel Corner is running. Look for the ▶ icon in your menu bar."
if [ "$AUTOSTART" = 1 ]; then
  echo "It starts at login. To stop that: rm \"$AGENT\""
else
  echo "It does not start at login. For that, re-run: ./install.sh --autostart"
fi
echo "Settings (keys, panel size): $SUPPORT/config.json  - edits apply within 2 seconds."
