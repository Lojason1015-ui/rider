#!/bin/sh
# 用法：sh ios/build.sh [輸出資料夾]。macOS 用 Xcode SDK；Linux 用 theos（THEOS=路徑）。
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${1:-$HERE/build}
VER=$(sed -n 's/.*CFBundleShortVersionString<\/key><string>\([^<]*\).*/\1/p' "$HERE/Info.plist")
APP="$OUT/Payload/Rider.app"
rm -rf "$OUT"; mkdir -p "$APP"
if [ "$(uname)" = Darwin ]; then
  CC="xcrun -sdk iphoneos clang"; SDK=$(xcrun -sdk iphoneos --show-sdk-path); EXTRA=""
else
  : "${THEOS:?set THEOS}"
  CC="$THEOS/toolchain/linux/iphone/bin/clang"; SDK="$THEOS/sdks/iPhoneOS16.5.sdk"
  EXTRA="-B$THEOS/toolchain/linux/iphone/bin"
fi
$CC $EXTRA -target arm64-apple-ios15.0 -isysroot "$SDK" -fobjc-arc -Os -Wall -Werror \
  -framework Foundation -framework UIKit -framework Vision -framework PhotosUI -framework CoreLocation -framework CoreGraphics \
  "$HERE/main.m" "$HERE/RDCore.m" "$HERE/RDUber.m" "$HERE/uber/UPCore.m" "$HERE/uber/UPParse.m" "$HERE/uber/UPRoute.m" -o "$APP/Rider"
cp "$HERE/Info.plist" "$HERE"/Icon60@*.png "$APP/"
i=0; while [ $i -lt 40 ]; do cp "$HERE/../d$i.json" "$APP/"; i=$((i+1)); done
LDID=$(command -v ldid || echo "$THEOS/toolchain/linux/iphone/bin/ldid")
"$LDID" -S "$APP/Rider"
(cd "$OUT" && zip -qr9 "Rider-$VER.ipa" Payload)
# 越獄機備用：同一個 App 包成 deb（RootHide）
if command -v dpkg-deb >/dev/null; then
  D="$OUT/deb"; mkdir -p "$D/DEBIAN" "$D/Applications"
  cp -R "$APP" "$D/Applications/"
  printf 'Package: com.lojason.rider\nName: 查門牌\nVersion: %s\nArchitecture: iphoneos-arm64e\nDescription: 騎士查門牌 App（離線門牌、本機截圖辨識）\nMaintainer: Lojason\nAuthor: Lojason\nSection: Utilities\nDepends: uikittools\n' "$VER" > "$D/DEBIAN/control"
  printf '#!/bin/sh\nuicache -p /Applications/Rider.app\nexit 0\n' > "$D/DEBIAN/postinst"
  printf '#!/bin/sh\n[ "$1" = remove ] && uicache -u /Applications/Rider.app\nexit 0\n' > "$D/DEBIAN/prerm"
  chmod 755 "$D/DEBIAN/postinst" "$D/DEBIAN/prerm"
  dpkg-deb -Zxz --root-owner-group -b "$D" "$OUT/com.lojason.rider_${VER}_iphoneos-arm64e.deb" >/dev/null
fi
ls -l "$OUT"/*.ipa "$OUT"/*.deb 2>/dev/null || true
