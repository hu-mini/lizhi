set -eu
out="$1/Lychee.app/Contents"
mkdir -p "$out/MacOS" "$out/Resources"
cp F.icns player.html "$out/Resources/"
cp Info.plist "$out/"
clang -fobjc-arc -mmacosx-version-min=13.0 -framework MediaPlayer -framework Cocoa -framework WebKit main.m -o "$out/MacOS/Lychee"
codesign -fs - "$out/.."
