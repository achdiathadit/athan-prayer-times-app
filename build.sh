#!/bin/zsh
# ./build.sh            -> build/Athan + Prayer Times App.app
# ./build.sh --install  -> juga menyalin ke ~/Applications dan membukanya
# ./build.sh --dmg      -> juga membuat installer build/Athan-Prayer-Times-App-<versi>.dmg
set -e
cd "${0:A:h}"
VERSION="1.0.0"
APP="build/Athan + Prayer Times App.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/icon.iconset
if [[ ! -f build/icon.icns ]]; then
  swift make-icon.swift build/icon.iconset
  iconutil -c icns build/icon.iconset -o build/icon.icns
fi
cp build/icon.icns "$APP/Contents/Resources/"
# Universal: satu app untuk Apple Silicon dan Intel.
swiftc -O -parse-as-library -target arm64-apple-macosx15.0 Sources/*.swift -o build/athan-arm64 & ARM=$!
swiftc -O -parse-as-library -target x86_64-apple-macosx15.0 Sources/*.swift -o build/athan-x86_64 & INTEL=$!
wait $ARM; wait $INTEL
lipo -create build/athan-arm64 build/athan-x86_64 -output "$APP/Contents/MacOS/AthanPrayerTimes"
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.achdiathadit.athan-prayer-times</string>
<key>CFBundleName</key><string>Athan + Prayer Times App</string>
<key>CFBundleExecutable</key><string>AthanPrayerTimes</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"
if [[ "$1" == "--install" ]]; then
  pkill -x AthanPrayerTimes || true
  mkdir -p ~/Applications
  rm -rf ~/Applications/"Athan + Prayer Times App.app"
  cp -R "$APP" ~/Applications/
  open ~/Applications/"Athan + Prayer Times App.app"
fi
if [[ "$1" == "--dmg" ]]; then
  DMG="build/Athan-Prayer-Times-App-$VERSION.dmg"
  rm -rf build/dmg "$DMG"
  mkdir build/dmg
  cp -R "$APP" build/dmg/
  ln -s /Applications build/dmg/Applications
  hdiutil create -quiet -volname "Athan + Prayer Times App" -srcfolder build/dmg -format UDZO "$DMG"
  rm -rf build/dmg
  (cd build && shasum -a 256 "${DMG:t}" > "${DMG:t}.sha256")
  echo "Installer: $DMG"
fi
echo "Selesai: $APP"
